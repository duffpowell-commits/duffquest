extends SceneTree
## WRR-QA-001 step 4: the QA build's touch-only scenario list. Boots qa_main.tscn (the QA build's entry), opens the
## QA tab and loads every listed scenario by a real touch; each must give its fixture's exact hash. No text-entry
## controls anywhere in the overlay. Run at 390x844 and 844x390 (xvfb, opengl3). partial QA, not full-day play.
const Scenario = preload("res://tools/after_work/qa/scenario.gd")
const Scenarios = preload("res://tools/after_work/qa/scenarios_list.gd")
const Helpers = preload("res://tools/after_work/qa/play_helpers.gd")
var fails := 0
func check(msg: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok: fails += 1
func _initialize() -> void: call_deferred("run")
func texty(n: Node) -> bool:
	if n is LineEdit or n is TextEdit or n is CodeEdit: return true
	for c in n.get_children():
		if texty(c): return true
	return false
func run() -> void:
	var tag := "%dx%d" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y]
	print("WRR-QA-001 picker %s: partial QA, not full-day play" % tag)
	var m: Node = load("res://tools/after_work/qa/qa_main.tscn").instantiate(); root.add_child(m)
	var until := Time.get_ticks_msec() + 20000
	while m.overlay == null and Time.get_ticks_msec() < until: await process_frame
	check("QA build entry boots the scene + overlay", m.overlay != null)
	if m.overlay == null: quit(1); return
	var h = Helpers.new(self, m.scene); var ov = m.overlay; await h.frames(3)
	check("no text entry or console in the overlay", not texty(ov))
	check("one button per listed scenario (%d)" % Scenarios.LIST.size(), ov.scenario_buttons.size() == Scenarios.LIST.size())
	for item in Scenarios.LIST:
		if not ov.sheet.visible: await h.tap(ov.tab)
		await h.frames(2)
		var b: Button = ov.scenario_buttons[item.id]
		var vs: Vector2 = root.get_visible_rect().size
		check("%s button visible on screen, >= 44 px tall" % item.label, b.is_visible_in_tree() and Rect2(Vector2.ZERO, vs).encloses(b.get_global_rect()) and b.size.y >= 44)
		await h.tap(b)
		var t := Time.get_ticks_msec() + 5000
		while ov.scenario_id != item.id and Time.get_ticks_msec() < t: await h.frames(1)
		var want: String = Scenario.read_fixture(Scenarios.path_of(item.id)).fixture.state_hash
		check("touch on \"%s\" loads it with the fixture's hash (%s)" % [item.label, ov.said.text], ov.scenario_id == item.id and Scenario.state_hash(m.scene.loop) == want)
	var btns: Array = ov.scenario_buttons.values() + [ov.report_button, ov.close_button]
	if not ov.sheet.visible: await h.tap(ov.tab)
	await h.frames(2)
	var spaced := true
	for i in btns.size():
		for j in range(i + 1, btns.size()):
			if btns[i].get_global_rect().grow(4).intersects(btns[j].get_global_rect().grow(4)): spaced = false
	check("sheet buttons keep >= 8 px between them", spaced)
	check("unknown id is refused", not await ov.pick("../../user_save"))
	Scenario.SaveGame.erase(Scenario.QA_SAVE)
	print("QA_PICKER %s %s (%d failed) partial QA, not full-day play" % [tag, "ALL PASS" if fails == 0 else "FAILED", fails])
	quit(1 if fails else 0)
