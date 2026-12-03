extends Node
## WRR-QA-001 QA build entry point (staged QA build only; the release presets never contain it). Boots the
## unchanged day_scene on the QA save, resumes the last QA day (or a fresh one) and adds the QA overlay.
## In a build without the "wrr_qa" feature it refuses: no scenario, no overlay. partial QA, not full-day play.
const QaDay = preload("res://tools/after_work/qa/qa_day.gd")
const Scenario = preload("res://tools/after_work/qa/scenario.gd")
const Loader = preload("res://tools/after_work/qa/scene_loader.gd")
const Overlay = preload("res://tools/after_work/qa/qa_overlay.gd")
var scene: Node
var overlay: CanvasLayer
func _ready() -> void:
	if not Scenario.allowed():
		print("QA_REFUSED: no wrr_qa feature in this build; no scenario, no overlay")
		var l := Label.new(); l.text = "QA scenarios are disabled in this build."; add_child(l); return
	print("QA_BUILD: wrr_qa on")
	scene = Loader.boot(); add_child(scene)
	while not scene.active: await get_tree().physics_frame
	var day = Scenario.reload_qa_save()
	await Loader.attach(scene, day if day else QaDay.new())
	overlay = Overlay.new(scene); add_child(overlay)
