extends CanvasLayer
## WRR-QA-001 QA overlay, QA build only: one "QA" tab on the left edge opens a sheet with the named scenario list
## (one button each) and "Report bug". No text entry, no console. partial QA, not full-day play.
const Report = preload("res://tools/after_work/qa/bug_report.gd")
const Scenarios = preload("res://tools/after_work/qa/scenarios_list.gd")
const Scenario = preload("res://tools/after_work/qa/scenario.gd")
const Loader = preload("res://tools/after_work/qa/scene_loader.gd")
var scenario_buttons := {}
const InputLog = preload("res://tools/after_work/qa/input_log.gd")
var scene: Node
var scenario_id := ""
var scenario_hash := ""
var log: Node
var tab: Button
var sheet: PanelContainer
var report_button: Button
var close_button: Button
var said: Label
func _init(s: Node) -> void: scene = s; layer = 50
func _ready() -> void:
	log = InputLog.new(); add_child(log); log.start()
	tab = _button("QA", func(): sheet.visible = not sheet.visible)
	tab.custom_minimum_size = Vector2(64, 56); add_child(tab)
	sheet = PanelContainer.new(); sheet.visible = false; add_child(sheet)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); sheet.add_child(v)
	said = Label.new(); said.text = "QA build. partial QA, not full-day play."; said.autowrap_mode = TextServer.AUTOWRAP_WORD; v.add_child(said)
	for item in Scenarios.LIST:
		var b := _button(item.label, pick.bind(item.id)); v.add_child(b); scenario_buttons[item.id] = b
	report_button = _button("Report bug", report); v.add_child(report_button)
	close_button = _button("Close", func(): sheet.hide()); v.add_child(close_button)
	get_viewport().size_changed.connect(layout); layout()
func _button(text: String, cb: Callable) -> Button:
	var b := Button.new(); b.text = text; b.custom_minimum_size = Vector2(220, 64); b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 22); b.pressed.connect(cb); return b
func layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	tab.position = Vector2(0, round(vs.y * .42)); tab.size = tab.custom_minimum_size
	sheet.custom_minimum_size = Vector2(minf(vs.x - 32, 360), 0)
	sheet.position = Vector2(16, round(vs.y * .2))
func report() -> Dictionary:
	sheet.hide(); await get_tree().process_frame # screenshot without the sheet
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw # never fires on the dummy renderer
	var r := Report.make(scene, log, scenario_id, scenario_hash)
	sheet.show(); said.text = ("Saved %s" % r.dir.get_file()) if r.ok else r.error
	return r
## Load a listed scenario into the running scene: close any station, reset the QA day, load, attach.
func pick(id: String) -> bool:
	var path := Scenarios.path_of(id)
	if path == "": said.text = "Unknown scenario"; return false
	scene.reset_preview()
	var r := Scenario.load_path(path)
	if not r.ok: said.text = r.error; return false
	await Loader.attach(scene, r.day)
	scenario_id = id; scenario_hash = r.hash; log.start(); sheet.hide()
	said.text = "Loaded %s" % id
	return true
