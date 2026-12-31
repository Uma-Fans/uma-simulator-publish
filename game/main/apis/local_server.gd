extends Node

const Transport := preload("res://game/main/apis/transport.gd")
const Login := preload("res://game/main/apis/account/SignInMessage.gd")

var child_pid := -1
var signal_path := ""
var last_error := ""
var _key := ""
var _url := ""


static func stage_directory() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://backend/target/stage")
	var executable := OS.get_executable_path().get_base_dir()
	if OS.get_name() == "macOS":
		return executable.get_base_dir().path_join("Resources/tracen")
	return executable.path_join("tracen")


static func java_command(stage: String) -> String:
	var java := "java.exe" if OS.get_name() == "Windows" else "java"
	var bundled := stage.path_join("runtime/bin").path_join(java)
	if FileAccess.file_exists(bundled) or not OS.has_feature("editor"):
		return bundled
	var home := OS.get_environment("JAVA_HOME")
	if not home.is_empty() and FileAccess.file_exists(home.path_join("bin").path_join(java)):
		return home.path_join("bin").path_join(java)
	if OS.get_name() == "macOS":
		for prefix in ["/opt/homebrew", "/usr/local"]:
			var brew: String = prefix + "/opt/openjdk@21/bin/java"
			if FileAccess.file_exists(brew):
				return brew
	return java


func sign_in(client: Transport, directory := "user://career") -> Variant:
	last_error = ""
	if child_pid <= 0 or not OS.is_process_running(child_pid):
		if not await _launch(ProjectSettings.globalize_path(directory)):
			return null
	client.select_server(_url)
	if not await client.compatible(true):
		last_error = client.last_error
		client.select_server("")
		return null
	var result := await Login.new("local", _key, false).send(client)
	if result == null or not result.local or result.protocol != Transport.PROTOCOL:
		last_error = client.last_error if not client.last_error.is_empty() else "Incompatible local backend."
		client.select_server("")
		return null
	client.use_session(result)
	return result


func _launch(directory: String) -> bool:
	var stage := stage_directory()
	if not DirAccess.dir_exists_absolute(stage.path_join("lib")):
		last_error = "Build the local service with sbt stage in backend/."
		return false
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		last_error = "Cannot open the local save directory."
		return false
	var instance := Transport.random_id()
	signal_path = directory.path_join("launch-" + instance + ".json")
	var args := PackedStringArray(["-Xms32m", "-Xmx384m", "-XX:ActiveProcessorCount=4", "-cp",
			stage.path_join("lib/*"), "services.system.Server", "--local", "--dir64",
			Marshalls.utf8_to_base64(directory), "--instance", instance, "--parent", str(OS.get_process_id())])
	child_pid = OS.create_process(java_command(stage), args, false)
	var end := Time.get_ticks_msec() + 25000
	while child_pid > 0 and Time.get_ticks_msec() < end:
		var running := OS.is_process_running(child_pid)
		if FileAccess.file_exists(signal_path):
			var info: Variant = JSON.parse_string(FileAccess.get_file_as_string(signal_path))
			DirAccess.remove_absolute(signal_path)
			if info is Dictionary and int(info.get("pid", -1)) == child_pid:
				if info.get("incompatible") is String:
					last_error = info.incompatible
					child_pid = -1
					return false
				_key = info.key
				_url = "http://127.0.0.1:" + str(int(info.port))
				return true
			break
		if not running:
			break
		await get_tree().create_timer(0.06).timeout
	last_error = "Local startup failed. Check Java 21 and close any other local game."
	stop()
	return false


func stop() -> void:
	if child_pid > 0 and OS.is_process_running(child_pid) and not signal_path.is_empty():
		var file := FileAccess.open(signal_path + ".stop", FileAccess.WRITE)
		if file:
			file.close()
	child_pid = -1
	_key = ""
	_url = ""


func _exit_tree() -> void:
	stop()
