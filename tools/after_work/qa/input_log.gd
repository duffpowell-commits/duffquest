extends Node
## WRR-QA-001: bounded log of recent GAME inputs (touch press/release and touch drags only), stamped with the
## physics frame since start(). QA builds only. Nothing leaves the device; nothing is recorded while the app is in
## the background or after stop(). partial QA, not full-day play.
var limit := 256
var entries: Array = []
var frame := 0
var recording := false
func start() -> void: entries = []; frame = 0; recording = true
func stop() -> void: recording = false
func _physics_process(_delta: float) -> void:
	if recording: frame += 1
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT: recording = false
## Viewport-local coordinates (what the scene's own _input sees), so a replay pushes them back unscaled.
func _input(e: InputEvent) -> void:
	if not recording: return
	var row := {}
	if e is InputEventScreenTouch: row = {"f": frame, "t": "touch", "i": e.index, "p": e.pressed, "x": snappedf(e.position.x, .01), "y": snappedf(e.position.y, .01)}
	elif e is InputEventScreenDrag: row = {"f": frame, "t": "drag", "i": e.index, "x": snappedf(e.position.x, .01), "y": snappedf(e.position.y, .01)}
	else: return
	entries.append(row)
	if entries.size() > limit: entries.pop_front()
