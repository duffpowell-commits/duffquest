extends RefCounted
## WRR-QA-001 step 4: the ONLY scenarios the QA build offers. A fixed, named list; no free text, no paths typed in.
const LIST := [
	{"id": "grill_mid", "label": "Mid-grill ticket"},
	{"id": "bedtime", "label": "Bedtime"},
	{"id": "next_morning", "label": "Next morning"},
]
static func path_of(id: String) -> String:
	for s in LIST:
		if s.id == id: return "res://tools/after_work/qa/fixtures/%s.json" % id
	return ""
