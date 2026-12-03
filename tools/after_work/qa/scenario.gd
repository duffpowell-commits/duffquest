extends RefCounted
## WRR-QA-001 scenario fixtures. partial QA, not full-day play. QA builds and tests only; never shipped.
## A fixture is {schema_version, id, seed, state_hash, payload[, description]}. payload is a Day save (the same
## format Day.save() writes). Loading writes it to the QA save path with SaveGame.write, then the unchanged
## Day.resume() replays it (illegal histories are refused there). state_hash = sha256 of the canonical logical
## state after the load; a mismatch, bad schema or missing field is refused with a message and nothing is kept.
const QaDay = preload("res://tools/after_work/qa/qa_day.gd")
const SaveGame = preload("res://scripts/save_game.gd")
const SCHEMA_VERSION := 1
const QA_SAVE := QaDay.QA_SAVE
const TOP_KEYS := ["schema_version", "id", "seed", "state_hash", "payload", "description"]
const REQUIRED := ["schema_version", "id", "seed", "state_hash", "payload"]
## Exactly the keys Day.save() can write (saved_ms/version/saved_at are stamped at write time, never fixture data).
const PAYLOAD_KEYS := ["after_work_schema", "history", "finished", "fraction", "position", "wash_racked", "grill_plated",
	"fryer_plated", "prep_done", "salad_done", "pass_done", "shortcut", "marks", "open", "results"]

## QA scenarios run only in the editor/test binary or a build exported with the custom "wrr_qa" feature.
## A normal release template (feature "template" without "wrr_qa") refuses every scenario.
static func allowed() -> bool:
	return OS.has_feature("wrr_qa") or not OS.has_feature("template")

static func _int_like(v) -> bool:
	return (v is int) or (v is float and is_finite(v) and v == floorf(v))

## "" when the fixture is well formed, else the first problem, in words.
static func validate(fx) -> String:
	if not fx is Dictionary: return "fixture is not a JSON object"
	for k in REQUIRED:
		if not fx.has(k): return "missing field: %s" % k
	for k in fx:
		if not k in TOP_KEYS: return "unknown field: %s" % k
	if not _int_like(fx.schema_version): return "schema_version must be an integer"
	if int(fx.schema_version) != SCHEMA_VERSION: return "unsupported schema_version %s (this loader reads %d)" % [str(fx.schema_version), SCHEMA_VERSION]
	if not fx.id is String or not RegEx.create_from_string("^[a-z0-9_]{1,40}$").search(fx.id): return "id must be 1-40 chars of a-z, 0-9, _"
	if not _int_like(fx.seed) or float(fx.seed) < 0 or float(fx.seed) > 2147483647.0: return "seed must be an integer 0..2147483647"
	if not fx.state_hash is String or not RegEx.create_from_string("^[0-9a-f]{64}$").search(fx.state_hash): return "state_hash must be 64 lowercase hex chars"
	if fx.has("description") and not fx.description is String: return "description must be text"
	var p = fx.payload
	if not p is Dictionary: return "payload must be an object"
	for k in ["after_work_schema", "history", "finished"]:
		if not p.has(k): return "missing payload field: %s" % k
	for k in p:
		if not k in PAYLOAD_KEYS: return "unknown payload field: %s" % k
	if not _int_like(p.after_work_schema) or int(p.after_work_schema) != 2: return "payload.after_work_schema must be 2"
	if not p.history is Array: return "payload.history must be a list"
	for item in p.history:
		if not (item is String or _int_like(item)): return "payload.history holds only action ids or whole minutes"
	if not p.finished is bool: return "payload.finished must be true or false"
	return ""

## Canonical logical state: everything Day keeps between saves except Duff's exact pose and the clock fraction
## (a reload snaps Duff to the open station's spot, so neither is part of the scenario's identity).
static func canonical(day) -> Dictionary:
	return {"state": day.state, "history": day.history,
		"progress": {"wash": day.wash_racked, "grill": day.grill_plated, "fryer": day.fryer_plated, "prep": day.prep_done, "salad": day.salad_done, "pass": day.pass_done},
		"results": day.station_results, "marks": day.station_marks, "open": day.open_station, "shortcut": day.shortcut}

static func state_hash(day) -> String:
	return JSON.stringify(canonical(day), "", true).sha256_text()

static func read_fixture(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {"error": "fixture not found: %s" % path}
	var text := FileAccess.get_file_as_string(path)
	var j := JSON.new()
	if j.parse(text) != OK: return {"error": "fixture is not valid JSON (line %d: %s)" % [j.get_error_line(), j.get_error_message()]}
	return {"fixture": j.data}

static func _refuse(msg: String) -> Dictionary:
	SaveGame.erase(QA_SAVE) # never leave a half-loaded scenario behind
	return {"ok": false, "error": msg, "day": null, "hash": ""}

## Load a parsed fixture. Returns {ok, error, day (QaDay), hash}. Touches only QA_SAVE.
static func load_fixture(fx) -> Dictionary:
	if not allowed(): return {"ok": false, "error": "QA scenarios are disabled in this build", "day": null, "hash": ""}
	var problem := validate(fx)
	if problem != "": return _refuse("fixture rejected: " + problem)
	seed(int(fx.seed))
	DirAccess.make_dir_recursive_absolute(QA_SAVE.get_base_dir())
	if not SaveGame.write(fx.payload.duplicate(true), QA_SAVE): return _refuse("could not write the QA save")
	var day = QaDay.new()
	if not day.resume(QA_SAVE): return _refuse("fixture rejected: Day.resume refused the payload (illegal history or state)")
	var h := state_hash(day)
	if h != fx.state_hash: return _refuse("fixture rejected: state_hash mismatch (fixture %s..., loaded %s...)" % [fx.state_hash.left(12), h.left(12)])
	return {"ok": true, "error": "", "day": day, "hash": h}

static func load_path(path: String) -> Dictionary:
	if not allowed(): return {"ok": false, "error": "QA scenarios are disabled in this build", "day": null, "hash": ""}
	var r := read_fixture(path)
	if r.has("error"): return _refuse("fixture rejected: " + r.error)
	return load_fixture(r.fixture)

## Reload the QA save itself (not the fixture): what a cold app restart inside the scenario sees.
static func reload_qa_save():
	var day = QaDay.new()
	return day if day.resume(QA_SAVE) else null
