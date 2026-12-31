## Select the sky before the WorldEnvironment is attached. An external
## reference in academy.tscn would upload the full HDR even on tiny devices.
@tool
extends WorldEnvironment

const Index := preload("res://game/main/campus/region_index.gd")


func _init() -> void:
	environment = Index.environment()
