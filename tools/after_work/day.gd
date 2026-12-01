extends "res://tools/after_work/evening.gd"
## Full-day preview adapter. Existing Evening owns evening consequences/replay; Shift owns pay and grade.
const DAY_SAVE := "user://full_day_preview.json"
const TEST_DAY_SAVE := "user://full_day_preview_test.json"
const ORDER := ["ready","travel","prep","wash","grill","fryer","salad","pass","close","home"]
const DAY_ACTIONS := {
	"ready": {"title":"Get ready", "minutes":30,"quip":"Coffee, clean tee. The uniform of questionable decisions."},
	"travel": {"title":"Bus + wait for shift", "minutes":255,"quip":"The bus finally arrives. Clock-in is 11:45."},
	"prep": {"title":"Lineup and FIFO stock", "minutes":60,"quip":"Label, date, rotate. Chef calls this a personality."},
	"wash": {"title":"Wash, rinse, sanitize", "minutes":45,"quip":"Three sinks. One sponge with more seniority than me."},
	"grill": {"title":"Check cook temperatures", "minutes":60,"quip":"Dinner rush. The ticket printer has opinions."},
	"fryer": {"title":"Bread, fry, drain baskets", "minutes":60,"quip":"Fryer sings the song of my people."},
	"salad": {"title":"Finish cold orders", "minutes":45,"quip":"Salad. The garnish is not emotional support."},
	"pass": {"title":"Plate and send dinner tickets", "minutes":90,"quip":"Last tickets clear. Somehow the rail is still judgy."},
	"close": {"title":"Close shift / collect pay", "minutes":0,"quip":"Clock out. Grade A. My feet have filed a formal complaint."},
	"home": {"title":"Bus home", "minutes":15,"quip":"Home. The second shift is called being alive."},
}
## Dish-sink minigame: plates racked before the single wash reward. Never the reward itself.
const WASH_PLATES := 3
var wash_racked := 0
## Grill minigame: patties plated before the single grill reward. Never the reward itself.
const GRILL_PATTIES := 2
var grill_plated := 0
## Fryer minigame: baskets plated before the single fryer reward. Never the reward itself.
const FRYER_BASKETS := 2
var fryer_plated := 0
## Prep minigame: shelves lined up oldest-first before the single prep reward. Never the reward itself.
const PREP_SHELVES := 2
var prep_done := 0
## Salad minigame: cold orders built before the single salad reward. Never the reward itself.
const SALAD_BOWLS := 2
var salad_done := 0
## Pass minigame: tickets sent before the single pass reward. Never the reward itself.
const PASS_TICKETS := 2
var pass_done := 0
## True when the day was started by the web review shortcut (?station=); shown on the close card.
var shortcut := false
const STATION_BATCHES := {"prep":["quiz"],"wash":["prep"],"grill":["temp"],"fryer":["pickles","fryer"],"salad":["salad"],"pass":["sandwich","garnish"]}
func opening() -> Dictionary:
	var result := super.opening()
	result.cash = 8; result.energy = 58; result.relationship = 50; result.shift_pay = 0
	result["phase"] = "ready"; result["day_clock"] = 420; result["stations"] = []; result["grade"] = ""; result["paid"] = false
	result.last = "7 AM. Clock in later. Get ready first."
	return result
func action(id: String) -> Dictionary:
	if not DAY_ACTIONS.has(id): return super.action(id)
	var a: Dictionary = DAY_ACTIONS[id].duplicate(); a.cash = 0; a.energy = -Shift.ENERGY_COST.full if id == "close" else 0; a.relationship = -5 if id == "close" else 0
	return a
func reason(id: String) -> String:
	if state.finished: return "Day ended"
	if DAY_ACTIONS.has(id): return "" if state.phase == id else "Not available yet"
	if state.phase != "evening": return "Finish the shift first"
	return super.reason(id)
func choose(id: String) -> bool:
	if not reason(id).is_empty(): return false
	if not DAY_ACTIONS.has(id): return super.choose(id)
	var a := action(id)
	state.day_clock += int(a.minutes)
	if STATION_BATCHES.has(id):
		for station in STATION_BATCHES[id]: state.stations.append({"id":station,"score":.86})
	if id == "close":
		# Same Grade A fixture as the verified after-work loop. Existing Shift computes grade and wages.
		var total_score := 0.0
		for st in state.stations: total_score += st.score
		state.grade = Shift.grade_for(total_score / state.stations.size())
		state.shift_pay = int(round(Shift.compute_pay("full",state.stations.size(),state.grade,0,0.0,0).total * Daily.shift_pay("")))
		state.cash += state.shift_pay; state.energy = maxi(1,state.energy-Shift.ENERGY_COST.full); state.relationship -= 5; state.paid = true
	state.phase = "evening" if id == "home" else ORDER[ORDER.find(id)+1]
	state.last = a.quip; history.append(id)
	if id == "wash": wash_racked = 0
	if id == "grill": grill_plated = 0
	if id == "fryer": fryer_plated = 0
	if id == "prep": prep_done = 0
	if id == "salad": salad_done = 0
	if id == "pass": pass_done = 0
	return true
## Interim sink progress. Capped below the plate count: only choose("wash") completes the task.
func record_wash_progress(racked: int) -> bool:
	if state.finished or state.phase != "wash": return false
	wash_racked = clampi(racked,0,WASH_PLATES-1)
	return true
## Interim grill progress. Capped below the patty count: only choose("grill") completes the task.
func record_grill_progress(done: int) -> bool:
	if state.finished or state.phase != "grill": return false
	grill_plated = clampi(done,0,GRILL_PATTIES-1)
	return true
## Interim pass progress. Capped below the ticket count: only choose("pass") completes the task.
func record_pass_progress(done: int) -> bool:
	if state.finished or state.phase != "pass": return false
	pass_done = clampi(done,0,PASS_TICKETS-1)
	return true
## Interim salad progress. Capped below the bowl count: only choose("salad") completes the task.
func record_salad_progress(done: int) -> bool:
	if state.finished or state.phase != "salad": return false
	salad_done = clampi(done,0,SALAD_BOWLS-1)
	return true
## Interim prep progress. Capped below the shelf count: only choose("prep") completes the task.
func record_prep_progress(done: int) -> bool:
	if state.finished or state.phase != "prep": return false
	prep_done = clampi(done,0,PREP_SHELVES-1)
	return true
## Interim fryer progress. Capped below the basket count: only choose("fryer") completes the task.
func record_fryer_progress(done: int) -> bool:
	if state.finished or state.phase != "fryer": return false
	fryer_plated = clampi(done,0,FRYER_BASKETS-1)
	return true
func elapse(minutes: int) -> int:
	# Daytime is scheduled by completed shift actions; the original continuous clock is evening-only.
	return super.elapse(minutes) if state.phase == "evening" else 0
func finish() -> Dictionary:
	if state.phase != "evening": return state.duplicate(true)
	super.finish(); state.phase = "morning"; state.day_clock = 420
	return state.duplicate(true)
func _safe(path: String) -> bool: return path == DAY_SAVE or path == TEST_DAY_SAVE
func save(path: String = SAVE, position = null, fraction := 0.0) -> bool:
	if not _safe(path): return false
	var payload := {"after_work_schema": 2, "history": history.duplicate(), "finished": state.finished, "fraction": clampf(fraction, 0.0, .999999)}
	if position is Vector3: payload["position"] = [position.x, position.y, position.z]
	if state.phase == "wash" and wash_racked > 0: payload["wash_racked"] = wash_racked
	if state.phase == "grill" and grill_plated > 0: payload["grill_plated"] = grill_plated
	if state.phase == "fryer" and fryer_plated > 0: payload["fryer_plated"] = fryer_plated
	if state.phase == "prep" and prep_done > 0: payload["prep_done"] = prep_done
	if state.phase == "salad" and salad_done > 0: payload["salad_done"] = salad_done
	if state.phase == "pass" and pass_done > 0: payload["pass_done"] = pass_done
	if shortcut: payload["shortcut"] = true
	payload["saved_ms"] = int(Time.get_unix_time_from_system() * 1000.0)
	if not SaveGame.write(payload, path): return false
	_mirror_write(path, payload)
	return true
## Web builds: user:// lives in IndexedDB and is flushed asynchronously, so a reload right after a save
## lost it (seen in Chromium: reload 50 ms after a save restored the earlier state). Each save is also
## mirrored to localStorage, which writes synchronously, and resume() takes whichever copy is newer.
const WEB_MIRROR := "wrr_full_day:"
static func _web() -> bool: return OS.has_feature("web")
func _mirror_write(path: String, payload: Dictionary) -> void:
	if not _web(): return
	JavaScriptBridge.eval("try{localStorage.setItem(%s,%s)}catch(e){}" % [JSON.stringify(WEB_MIRROR + path), JSON.stringify(JSON.stringify(payload))], true)
## Reset leaves a dated "cleared" marker rather than nothing: the IndexedDB delete is async too, so an
## instant reload could otherwise bring the old day back from the file.
func _mirror_clear(path: String) -> void:
	if not _web(): return
	var marker := JSON.stringify({"cleared": true, "saved_ms": int(Time.get_unix_time_from_system() * 1000.0)})
	JavaScriptBridge.eval("try{localStorage.setItem(%s,%s)}catch(e){}" % [JSON.stringify(WEB_MIRROR + path), JSON.stringify(marker)], true)
## If the localStorage copy is newer than the file (the IndexedDB flush didn't finish), put it back first.
func _mirror_restore(path: String) -> void:
	if not _web(): return
	var raw = JavaScriptBridge.eval("(function(){try{return localStorage.getItem(%s)||''}catch(e){return ''}})()" % JSON.stringify(WEB_MIRROR + path), true)
	if not raw is String or raw == "": return
	var mirrored = JSON.parse_string(raw)
	if not mirrored is Dictionary: return
	var file := SaveGame.read(path)
	if mirrored.get("cleared", false) == true:
		# A reset newer than the file wins: drop the stale file so the day starts fresh.
		if not file.is_empty() and float(mirrored.get("saved_ms", 0)) > float(file.get("saved_ms", 0)): SaveGame.erase(path)
		return
	if file.is_empty() or float(mirrored.get("saved_ms", 0)) > float(file.get("saved_ms", 0)):
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f: f.store_string(raw); f.close()
func resume(path: String = SAVE) -> bool:
	if _safe(path): _mirror_restore(path)
	var prior := wash_racked; var prior_grill := grill_plated; var prior_fryer := fryer_plated; var prior_prep := prep_done; var prior_salad := salad_done; var prior_pass := pass_done
	# A rejected save restores the live run, including its interim station progress.
	if not super.resume(path): wash_racked = prior; grill_plated = prior_grill; fryer_plated = prior_fryer; prep_done = prior_prep; salad_done = prior_salad; pass_done = prior_pass; return false
	wash_racked = 0; grill_plated = 0; fryer_plated = 0; prep_done = 0; salad_done = 0; pass_done = 0
	shortcut = SaveGame.read(path).get("shortcut", false) == true
	if state.phase == "pass":
		var sent = SaveGame.read(path).get("pass_done", 0)
		if (sent is int or sent is float) and is_finite(float(sent)): pass_done = clampi(int(sent),0,PASS_TICKETS-1)
	if state.phase == "salad":
		var bowls = SaveGame.read(path).get("salad_done", 0)
		if (bowls is int or bowls is float) and is_finite(float(bowls)): salad_done = clampi(int(bowls),0,SALAD_BOWLS-1)
	if state.phase == "prep":
		var shelves = SaveGame.read(path).get("prep_done", 0)
		if (shelves is int or shelves is float) and is_finite(float(shelves)): prep_done = clampi(int(shelves),0,PREP_SHELVES-1)
	if state.phase == "wash":
		var racked = SaveGame.read(path).get("wash_racked", 0)
		if (racked is int or racked is float) and is_finite(float(racked)): wash_racked = clampi(int(racked),0,WASH_PLATES-1)
	if state.phase == "grill":
		var done = SaveGame.read(path).get("grill_plated", 0)
		if (done is int or done is float) and is_finite(float(done)): grill_plated = clampi(int(done),0,GRILL_PATTIES-1)
	if state.phase == "fryer":
		var up = SaveGame.read(path).get("fryer_plated", 0)
		if (up is int or up is float) and is_finite(float(up)): fryer_plated = clampi(int(up),0,FRYER_BASKETS-1)
	return true
func reset(path: String = SAVE) -> void:
	super.reset(path)
	if _safe(path): _mirror_clear(path)
	if _safe(path): wash_racked = 0; grill_plated = 0; fryer_plated = 0; prep_done = 0; salad_done = 0; pass_done = 0; shortcut = false
