extends Control

const Serializers = preload("res://lib/utils/serializers.gd")

static var _display_scale := 0.0

## the desktop's display scale (200% gives 2). Wayland reports it. Under X11 Godot always says 1, there the desktop's
## Xft.dpi tells it (GNOME and KDE set it for X apps, 192 at 200%). On Windows Godot also says 1 (the app is DPI aware,
## so Windows does not stretch it either); the monitor's DPI tells it there (96 at 100%, 144 at 150%).
static func display_scale() -> float:
	if _display_scale > 0.0:
		return _display_scale
	_display_scale = DisplayServer.screen_get_scale()
	if _display_scale == 1.0 and DisplayServer.get_name() == "Windows":
		var dpi := DisplayServer.screen_get_dpi()
		if dpi > 96:
			_display_scale = snappedf(dpi / 96.0, 0.25)
	if _display_scale == 1.0 and DisplayServer.get_name() == "X11":
		var out := []
		if OS.execute("xrdb", ["-query"], out) == 0 and not out.is_empty():
			for line in String(out[0]).split("\n"):
				if line.begins_with("Xft.dpi:"):
					var dpi := line.get_slice(":", 1).strip_edges().to_float()
					if dpi > 96.0:
						_display_scale = snappedf(dpi / 96.0, 0.25)
	return _display_scale

func _ready() -> void:
	get_window().title = preload("res://lib/instance.gd").name_with(" #")
	if not Engine.is_embedded_in_editor():
		get_window().borderless = false

	var scale = display_scale()
	DisplayServer.window_set_min_size(Vector2i(540,360) * scale, 0)

## Godot 4.7.2 can hang for good when it closes on Wayland: WaylandThread::destroy reads the last reply itself and the
## event thread stays in poll(), joined by the main thread (1 close in 10 with a busy CPU). The window is gone by then and
## everything is saved, but the process would stay. A small watcher ends it if it is still here after a few seconds.
func _exit_tree() -> void:
	if DisplayServer.get_name() == "Wayland":
		OS.create_process("/bin/sh", ["-c", "exec 9>&-; sleep 5; kill -9 %d 2>/dev/null" % OS.get_process_id()])

## sizes are stored in logical pixels so they survive a change of display scale
func save_settings(settings: Dictionary):
	var scale = display_scale()

	var window_settings = settings.get("window", {})
	window_settings["size"] = Serializers.Vec2Serializer.to_json(Vector2(get_window().size) / scale)
	settings["window"] = window_settings

func load_settings(settings: Dictionary):
	var scale = display_scale()
	var window_prefs = settings.get("window", {})

	var default_size = Vector2i(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height")
	)
	var size = default_size
	var saved = window_prefs.get("size", {})
	if saved is Dictionary:
		size = Serializers.Vec2Serializer.from_json(saved, default_size)

	var win: Window = get_window()
	# never larger than the screen's free area: a size saved before the display scale was known (Windows, v0.1.9-w1
	# stored physical pixels as logical) or 1280x720 at 150% on a 1080p screen covered the whole screen like fullscreen
	var usable := Vector2(DisplayServer.screen_get_usable_rect(win.current_screen).size) * 0.9
	var want: Vector2 = Vector2(size) * scale
	if usable.x > 0.0 and usable.y > 0.0 and (want.x > usable.x or want.y > usable.y):
		want *= minf(usable.x / want.x, usable.y / want.y)
	win.size = Vector2i(want)
	win.content_scale_factor = scale
	win.move_to_center()
