# WRR-MONTH-PREP-001: legacy calendar/event compatibility audit + testable criteria

Preparation for **WRR-MONTH-001** (30-day month-event template; design owned by Vig, board entry Dec 4 03:14 UTC).
This is **not** the design and **not** an implementation. No game code, save or WRR candidate file changes.

- Task: WRR-MONTH-PREP-001 | owner: Claude (builder) | branch `ccr-31a462f8-y20u94` | base `main` e91f1ee1
- Frozen review candidate **#254 `2c8c555` build1462 was not touched** (read with `git show` only). Protected grill/patty gate untouched.
- Files added: this doc + a read-only probe `tools/wrr_month/probe_legacy_daily.gd` (pure functions, writes nothing).
- Builder evidence only. Not an independent review.

## 1. What exists today (legacy DuffQuest daily life, on `main`)

| Piece | Where | What it does |
|---|---|---|
| Month + roller | `scripts/daily.gd` | `MONTH_LEN = 30`; `MONTHS` hard-coded NOVEMBER..APRIL; `roll()` seeds an RNG with `hash([seed, day, "daily"])`, 75% event chance, weekday/weekend pools, weights, `needs_beaten` gate, skips calendar `headline` days; `remember()` keeps a 5-day no-repeat list. |
| Handwritten month | `data/calendar.json` | Days 1-30 (November only): tag, card, fridge notes; headline days 10, 24, 28; `tag_from` hides a tag until its day. |
| Random events | `data/daily_events.json` | 14 events. Effects: `energy`, `happy`, `money` (on wake), `shift_pay` (multiplier), `shift_modes`, `inspector`, `walk`, `spawn`, `needs_beaten`. |
| Persistence | `scripts/main.gd` `daily_new_day()` (~l.6826), save key `daily` | Stores `{day, id, recent, falcor, thanks_day}`. Returns early if `daily.day == day_count`, so a reloaded morning does not roll again. |
| One-headline rule | `main.gd` `daily_headline()`, `curveball_new_day()`, `docs/daily_life.md` | Calendar headline > random event > `life.gd` money-event roll. On a headline day the Life roll is skipped (`main.gd` ~l.6187); the next day rolls fresh (`life.gd` `roll_event`, day-seeded), so the skipped event is dropped, not held over. Obligations already owed (`owed`, overdue `bills`) still resolve first that morning (~l.6167-6186). |
| Fridge UI | `scripts/fridge_calendar.gd` | 2D month grid + sticky notes. Not WRR art. |
| Mornings | `scripts/mornings.gd` | Partner mornings, **line-by-line approved by Duff**. Do not reuse or edit without his sign-off. |

WRR's own code (`tools/after_work/` on the review branches) has **no day index, run seed, calendar or event state**.
Its save is `user://full_day_preview.json` (one day). Its only contact point with the legacy layer:
`day.gd`: `shift_pay = round(Shift.compute_pay("full", state.stations.size(), "A", ...).total * Daily.shift_pay(""))`.

## 2. Measured (probe, 1000 seeds x 30 days, Godot 4.7.2, run twice in separate processes, identical output)

```
calendar headline days=[10, 24, 28] (random events skipped there)
determinism same-process 50 seeds: identical          cross-process digest seeds1-5 sha256=bf61d22ca5706d00
beaten=0: empty_rolls=9694 of 30000 = authored_headline 3000 + truly_quiet 6694 (22.3% of days)
          events_on_headline_days=0 repeats_within_5_days=0 longest_event_streak=13
          months_without_truly_quiet_day=1 (of 1000) months_all_quiet=0
          tone {positive 10773, negative 6429, neutral 3104}; never rolled: boss_tips
beaten=5: same quiet split; tone {positive 11489, negative 5993, neutral 2824}; every event rolls
day 10: shown as NOVEMBER 10, handwritten entry, headline=true
day 40: shown as DECEMBER 10, entry={} (nothing handwritten), random event on 764/1000 seeds
WRR pay with no event (day.gd formula, 8 legacy slots) = $72
trap: counting the 6 player stations instead gives $57
legacy events that would move the fixed pay: inspector->$90, boss_tips->$108, double_tips->$90, short_staffed->$108
```

Reproduce: `godot --headless --path . --script tools/wrr_month/probe_legacy_daily.gd -- 1000`.
"Truly quiet" = no authored headline and no random event (bills are outside the probe). The first version of this
doc counted the 3 authored headline days as quiet (32.3%); corrected after the Codex review on #255.
"Tone" is the probe's own sign of the effects (money + happy + energy/2 + pay change), not a design label.

## 3. Compatibility with the WRR-MONTH-001 requirements

| Requirement (board, Dec 4 03:14) | Legacy | Verdict |
|---|---|---|
| Immutable event ID | String `id` per event | **Reuse** the convention. |
| Month/day window | Only weekday/weekend pool; calendar days fixed to November | **Adapt**: add a window (month, day range). `MONTHS` starts at November, so a June event has no home yet. |
| Eligibility | `needs_beaten` = story bosses beaten (old DuffQuest) | **Do not inherit**. WRR needs its own conditions (flags, relationship, cash). |
| Headline priority, max one per day incl. bills | Calendar > random > Life money event; a displaced Life event is dropped, not deferred (already-owed bills still resolve) | **Reuse the priority**, re-ranked as authored > random twist > bill notice. **New**: a displaced bill notice must be kept and delivered on a later day; the legacy pattern alone would lose it. Measured: 0 random events on headline days. |
| Seeded positive/negative/quiet selection | Seeded; 22.3% truly quiet measured (no headline, no event), plus 10% authored-headline days that roll nothing; 1 month in 1000 has no truly quiet day | **Adapt**: legacy has no tone field (the probe had to infer it). Add an explicit `tone`. The quiet rate is a tunable. |
| No duplicate recent event, no reload reroll | 5-day no-repeat (0 repeats measured); pick stored in save, early return on reload | **Reuse the pattern.** Note: `hash()` of an Array is stable across processes on the same engine build (measured), not promised across engine versions. Store the pick in the save (as legacy does), don't re-derive it. |
| NPC / location | None | **New**. |
| Optional activity/shift, time/cash tradeoff | `shift_pay` multiplier, `shift_modes` | **Do not inherit `shift_pay`**: 4 of 14 events would move the fixed $72 to $90-$108 (measured). An extra shift must be separate, opt-in income; the $72 base stays. |
| Persistent consequence + callback | One-off special cases (`falcor`, `thanks_day`) | **New**: a general flag/consequence store, saved. |
| Four weekly pressure themes | None | **New** (weights per week; no forced order). |
| Three endings + all-three epilogue, gala reflects choices | Gala invite on fixed day 24 + $100k fund (old content) | **Do not inherit** old names, grading or pay rules. Endings need new tallies. |
| Continuation + fresh run | Past day 30 the date display cycles (day 40 shows DECEMBER 10) but `entry()` returns `{}`: no handwritten content, no authored headlines, random events only | **New**: month 2 needs its own authored days. Open (design says implementation TBD). |

## 4. Traps for whoever implements it

1. **Don't edit `scripts/daily.gd` or its data for WRR.** The shipped legacy game and its `test_daily` depend on them, and WRR's pay line calls `Daily.shift_pay("")`. Put WRR month logic in a new WRR-owned module.
2. **$72 = 8 legacy slots, not 6 stations.** `STATION_BATCHES` adds two slots for fryer and pass. Pay code that counts the six UI stations pays $57.
3. Don't pass a WRR event id into `Daily.shift_pay()`. Today it always gets `""`, which is why pay stays $72.
4. `mornings.gd` lines and any partner line need Duff's line-by-line approval. Month events with partner dialogue go to him one pitch at a time (repo hard rule).
5. Real names only through `data/cast.json` tokens. Seasonal events use fictional versions, original assets, no protected marks (board).

## 5. Testable acceptance criteria (for the later implementation; each one must be seen failing once first)

| # | Criterion | How to test (headless, pure functions + save round-trip) |
|---|---|---|
| M1 | Deterministic reload | Same run seed and day gives the same pick; save after the morning roll, reload, same id and effects applied once (cash/energy/relationship unchanged by the reload). |
| M2 | No duplicated penalty | A negative event's cost is charged exactly once across a save, a reload and a kill before the next save. |
| M3 | Quiet days exist | Count only **truly quiet** days (no authored headline, no random twist, no bill notice); authored headline days are their own bucket. Over 1000 seeds the truly-quiet rate is inside the band Vig sets (legacy reference 22.3%), no all-quiet month, and every month has at least one truly quiet day (legacy misses this on 1 month in 1000). |
| M4 | Positive and negative both occur | Every seed month has at least one positive and one negative event (explicit `tone`). |
| M5 | At most one headline per day, displaced bill kept | Authored + random twist + bill notice never exceed one per day across 1000 seeds. A bill notice displaced by a headline is stored (saved) and delivered on a later eligible day, exactly once; a reload between displacement and delivery keeps it. (New behaviour: legacy drops displaced Life events.) |
| M6 | No recent repeat, no reroll | Zero repeats inside the no-repeat window; reloading N times on the same morning never changes the pick. |
| M7 | Consequence persists | A relationship/vendor flag set on day d is still set on day d+k after save/reload and fires its callback. |
| M8 | All three endings reachable without grind | A scripted route reaches financial + relationship + fulfillment (all-three epilogue) with at most the optional-shift count Vig sets. |
| M9 | Fixed pay + six stations untouched | Shift pay is $72 on every day, event days included; extra shift pay is a separate line; the six stations and their grading are byte-for-byte the frozen behaviour. |
| M10 | Legacy untouched | `tools/test.sh` still prints `ALL PASS (0 failed)`; `daily.gd`, `calendar.json`, `daily_events.json`, `mornings.gd` unchanged. |
| M11 | Month 2 is authored | Day 10 vs day 40: day 40 has its own authored entry or headline rule, not `{}`; a continuing run keeps flags from month 1. |

## 6. Open questions for Vig (design owner), not Duff

1. Truly-quiet-day band and the positive/negative mix you want (legacy reference: 22.3% truly quiet plus 3 authored headline days a month, about 1.7 positive per negative). Should a month be guaranteed at least one truly quiet day?
2. Does optional extra-shift income go on top of the fixed $72, and is it capped per week?
3. Which month does WRR's day 1 fall in? The first template example is a June crowd date, but the legacy calendar only knows November-April.
4. At day 30: continue into month 2 with the same flags, or fresh run only, for the first build?

Nothing here needs Duff unless the answers change pay, saves or partner lines.
