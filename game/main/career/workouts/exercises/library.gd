## A volume is a physical answer. Shelf markers, E selection and the returned book
## all refer to the same BookVolume. Early returns and unrelated copies do not count.
extends "res://game/main/career/workouts/exercises/exercise.gd"

const Volume := preload("res://game/main/activities/furniture/books/book_volume.gd")
var volumes: Array[Dictionary] = []
var selected := -1
var _read := false
var _taken: Volume
var _marks: Array[MeshInstance3D] = []


func setup() -> void:
	entrance = Venue.world(layout.library.entrance)
	_choices()


func _choices() -> void:
	player.activity.furniture_index.assigned_books.clear()
	markers.clear()
	_marks.clear()
	volumes.clear()
	selected = -1
	for i in target.books.size():
		var mark: Dictionary = layout.library.shelves[(index%2)*3+i]
		var shelf := Venue.world(mark)
		var found := Venue.find_book(player.activity.furniture_index.spots,mark,layout)
		if found:
			player.activity.furniture_index.assigned_books.append(found.book)
		volumes.append(found)
		_marks.append(markers.pin(shelf + Vector3(-.14,.34,0),Markers.MINT,.095))
	destination = point(target.finish,1.1)


func stop() -> void:
	player.activity.furniture_index.assigned_books.clear()
	if active and player.activity.mode == Mode.FURNITURE and player.activity.furniture.reading.source == _taken:
		player.activity.furniture.release()
	active = false
	_taken = null


func _choice(spot: Dictionary) -> int:
	if spot.get("kind") != "read":
		return -1
	for i in volumes.size():
		if volumes[i].get("book") == spot.book:
			return i
	return -1


func tick(delta: float) -> void:
	var furniture := player.activity.furniture
	var reading: bool = player.activity.mode == Mode.FURNITURE and furniture.spot.get("kind") == "read"
	var at := player.global_position
	detail = I18n.t("career.workouts.question", [index+1])
	headline = I18n.t("career.workouts.prompt." + target.prompt)
	if active:
		metric = I18n.t("career.workouts.book." + target.books[selected].title)
		trace.track(delta,at)
		if reading and furniture.reading.source == _taken:
			_read = _read or (furniture.weight >= 1.0 and furniture.reading.held != null)
			if _read:
				instruction = I18n.t("career.workouts.submit")
			else:
				instruction = I18n.t("career.workouts.opening")
			if furniture.returning():
				instruction = I18n.t("career.workouts.returning")
			return
		active = false
		var marker: Vector3 = volumes[selected].marker
		var mark: Dictionary = layout.library.shelves[(index%2)*3+selected]
		if _read and _taken.available() and target.books[selected].shelfId == mark.id \
				and Venue.same_shelf(mark,marker,layout) \
				and horizontal(at,marker) <= target.radius + layout.library.reachPadding:
			record(trace.finish(at,Venue.volume_position(marker,layout)),mark.id)
			if index < targets.size():
				_choices()
		_taken = null
		return
	selected = _choice(furniture.spot if reading else player.activity.target)
	metric = ""
	destination = point(target.finish,1.1)
	var near := horizontal(at,destination) < 8.0
	instruction = campus_hint(I18n.t("career.workouts.ground_floor"))
	if near:
		instruction = I18n.t("career.workouts.inspect")
		if selected < 0 and player.activity.mode != Mode.GROUND:
			instruction = player.activity.hint()
		elif selected < 0 and player.activity.target.get("kind") == "read":
			instruction = I18n.t("career.workouts.unmarked")
	for i in _marks.size():
		_marks[i].visible = i != selected
	if selected < 0:
		return
	var book := target.books[selected]
	destination = point(book.shelf,1.14)
	metric = I18n.t("career.workouts.book." + book.title)
	if reading:
		if furniture.weight < .10 and not furniture.returning():
			active = true
			_read = false
			_taken = furniture.spot.book
			trace.begin(at)
		else:
			instruction = I18n.t("career.workouts.replace")
	else:
		instruction = I18n.t("career.workouts.read", [metric])
