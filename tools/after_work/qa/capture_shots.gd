extends SceneTree
## WRR-QA-001 step 3c: same-scene screenshots from fixtures, normal and high contrast, at the window size given on
## the command line (run once with --resolution 390x844 and once with 844x390). Writes PNGs to the folder given
## after "--". Never writes into the repo. partial QA, not full-day play.
##   xvfb-run -a godot --path <stage> --rendering-driver opengl3 --audio-driver Dummy --resolution 390x844
##     --fixed-fps 60 --script res://tools/after_work/qa/capture_shots.gd -- /abs/out
const Scenario = preload("res://tools/after_work/qa/scenario.gd")
const Loader = preload("res://tools/after_work/qa/scene_loader.gd")
const SCENES := ["grill_mid", "bedtime", "next_morning"]
const SETTLE := 45 # fixed frames after load before the capture
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else ""
	if out == "" or not out.is_absolute_path(): printerr("usage: -- /abs/out"); quit(2); return
	DirAccess.make_dir_recursive_absolute(out)
	var size := DisplayServer.window_get_size(); var tag := "%dx%d" % [size.x, size.y]; var n := 0
	for id in SCENES:
		for contrast in ["normal", "high"]:
			var s = Loader.boot(); root.add_child(s)
			while not s.active: await physics_frame
			var r := Scenario.load_path("res://tools/after_work/qa/fixtures/%s.json" % id)
			if not r.ok: printerr(r.error); quit(1); return
			await Loader.attach(s, r.day)
			s.high_contrast = contrast == "high"; s.apply_accessibility()
			for i in SETTLE: await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			var name := "%s-%s-%s.png" % [id, contrast, tag]
			if img and img.save_png(out.path_join(name)) == OK: n += 1; print("SHOT ", name, " ", img.get_size())
			s.queue_free(); await process_frame; await process_frame
	Scenario.SaveGame.erase(Scenario.QA_SAVE)
	print("SHOTS %d saved to %s (partial QA, not full-day play)" % [n, out])
	quit(0 if n == SCENES.size() * 2 else 1)
