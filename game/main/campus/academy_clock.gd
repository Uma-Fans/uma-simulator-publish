## Local time of day is independent of career turns, races and timed drills.
extends Node

signal time_changed(minute: int, fast: bool)

const Book := preload("res://game/main/career/book.gd")
const ClassroomClocks := preload("res://game/main/campus/classroom_clocks.gd")
const MINUTES_PER_DAY := 24 * 60
const FAST_RATE := 60.0

@onready var book: Book = $"../Career"
var minutes := 14.0 * 60.0
var fast := false
# Elapsed campus time is monotonic through midnight. Setting the display time
# for a capture must never synthesize hours of weather or skip a forecast.
var elapsed_minutes := 0.0
var _clocks := ClassroomClocks.new()


func _ready() -> void:
	_clocks.install($"../Campus".get_child(0))
	_clocks.update(minutes)
	time_changed.emit(floori(minutes), fast)


func advancing() -> bool:
	return book.state in [Book.State.CAMPUS, Book.State.WORKOUT] and not book.guide.help_open


func _physics_process(delta: float) -> void:
	if not advancing():
		return
	# T is already the venue shortcut during a workout. Only advance the
	# sky and clocks faster here, never physics, NPCs or the practice timer.
	var hurry := book.state == Book.State.CAMPUS and Input.is_physical_key_pressed(KEY_T) \
			and not get_viewport().gui_get_focus_owner() is LineEdit
	var rate := FAST_RATE if hurry else 1.0
	elapsed_minutes += delta * rate
	set_time(minutes + delta * rate, hurry)


func set_time(value: float, hurry := false) -> void:
	var previous := floori(minutes)
	minutes = fposmod(value, MINUTES_PER_DAY)
	_clocks.update(minutes)
	if previous != floori(minutes) or fast != hurry:
		fast = hurry
		time_changed.emit(floori(minutes), fast)
