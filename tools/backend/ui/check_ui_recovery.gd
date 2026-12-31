## The service really commits both operations. Only the test client loses replies.
extends "res://tools/backend/ui/check_ui.gd"

const Client := preload("res://game/main/apis/transport.gd")


class InterruptedClient extends Client:
	var withhold := ""
	var disconnect_once := false
	var purchases := 0

	func _request(url: String, headers: PackedStringArray, payload: String, method := HTTPClient.METHOD_POST) -> Array:
		if disconnect_once:
			disconnect_once = false
			return [HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray()]
		var reply := await super._request(url, headers, payload, method)
		if url.get_file() == Book.Season.Learn.ROUTE and not reply.is_empty() and reply[1] == 200:
			purchases += 1
		if url.get_file() == withhold and not reply.is_empty() and reply[1] == 200:
			return [HTTPRequest.RESULT_NO_RESPONSE, 0, PackedStringArray(), PackedByteArray()]
		return reply


func _run() -> void:
	var game := (load("res://game/main/academy.tscn") as PackedScene).instantiate()
	book = game.get_node("Career")
	var season := book.season
	var client := InterruptedClient.new()
	season.client.free()
	season.client = client
	season.save_root = "user://ui-recovery-" + Client.random_id()
	root.add_child(game)
	if _visual:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	await _ticks(3)
	_tap(KEY_B)
	await book.perform(season.connect_local, Page.SAVES)
	_check(season.available != null, "Open temporary local careers")
	if season.available:
		await _create(client)
	if season.snapshot:
		await _buy(client)
	await _finish()


func _create(client: InterruptedClient) -> void:
	var season := book.season
	book.choose(106701)
	client.withhold = Book.Season.Start.ROUTE
	await book.perform(season.start.bind(book.profile_id), Page.TODAY)
	client.withhold = ""
	_check(not season.snapshot and not _body(), "Missing creation reply opens recovery")
	await _capture("interrupted-start")
	_press(I18n.t("career.refresh_careers"))
	await _page(Page.SAVES, "refreshed-saves")
	_check(season.slots.size() == 1, "One career after refreshing")
	_press(I18n.t("career.pages.open"))
	await _page(Page.TODAY, "recovered-career")


func _buy(client: InterruptedClient) -> void:
	var season := book.season
	var balance := int(season.snapshot.me.record.points)
	var revision := season.snapshot.view.revision
	var turn := season.snapshot.view.turn
	_press(I18n.t("career.skills"))
	var menu: Book.Skills = _body().get_child(0)
	var offer: Offer = menu._choices.filter(func(o: Offer) -> bool:
		return not o.learned and not o.exclusive and o.cost > 0 and o.cost <= balance)[0]
	var id := int(offer.skillId)
	menu._rows[id].action.pressed.emit()
	# The purchase is saved, but the menu never receives the updated balance.
	client.withhold = Book.Season.Resume.ROUTE
	_press(I18n.t("career.pages.learn"))
	while book.state == Book.State.WAITING:
		await process_frame
	client.withhold = ""
	_check(not _body() and _unconfirmed(), "Unconfirmed purchase")
	await _capture("interrupted-purchase")
	client.disconnect_once = true
	_press(I18n.t("career.reload"))
	await _page(Page.SKILLS, "recovered-skills")
	_check(not client.disconnect_once and client.purchases == 1 and season.snapshot.view.revision == revision + 1 and
			turn == season.snapshot.view.turn and int(season.snapshot.me.record.points) == balance - int(offer.cost),
			"Reconnect once and recover the purchase without repeating it")
	_check(_body() and _body().get_child(0)._rows[id].action == null, "Skill is learned")
