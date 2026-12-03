extends "res://tools/after_work/day.gd"
## WRR-QA-001 (partial QA, not full-day play). QA-only Day: the shipped Day.save()/Day.resume() code, unchanged.
## The one override is which path counts as safe: ONLY the QA scenario save. Every real save the preview or the
## main game uses (DAY_SAVE, TEST_DAY_SAVE, Evening SAVE/TEST_SAVE, the main duffquest save) is refused here.
const QA_SAVE := "user://qa/scenario_active.json"
func _safe(path: String) -> bool: return path == QA_SAVE
