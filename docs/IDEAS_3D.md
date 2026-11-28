# 3D remake ideas (Wash, Rinse, Regret)

Logged 2026-11-28 by Blitzo after a code-and-docs review of `spike_full3d/` on `main` (`e91f1ee`) plus the open 3D plan and preview PRs. This is a backlog, not authorization to start work, merge, or publish. Ranked by impact divided by effort. Each item cites files that already exist.

**Where the 3D work lives.** The playable remake seed is the standalone Godot 4.7.2 project in `spike_full3d/` (Compatibility renderer, Jolt, 960×540 landscape, stretch `expand`). Live porch slice: https://duffpowell-commits.github.io/duffquest/porch3d/ and `duffquest-porch3d.apk` on the `dev` release. On main: three porch fights, walk-home apartment, teach-by-doing, phone buttons, LITE perf guard, skillet in the left hand. Isolated (draft, not on main): kitchen visual previews (#229–#233), neighborhood blockout (#231), Survive Tuesday / Duffphone / Regret Engine plans (#232), approved title branding (#234), recovered full-day fixture preview (#236). The agreed quality gate before expanding is still the porch phone check in PR #228 (`spike_full3d/PORCH_POLISH.md`).

**Title note.** Player-facing copy on `main` still says "Fork Around and Find Out" (`data/cast.json`, `spike_full3d/project.godot`). The approved new title is Wash, Rinse, Regret (draft PR #234). Repo, package id, itch slug and save keys stay `duffquest` on purpose.

**Public-repo note.** Do not add real names, family photos, partner lines, or the family APK here. Partner and household lines still need Duff's OK, one pitch at a time. Use `data/cast.json` / `data/cast_public.json` tokens for any public-facing names.

---

## Quick wins

### 1. Measure porch FPS on a real phone before more zones land
- **Effort:** S
- **Problem it solves:** The bar is "60 fps on the owner's phone" (`spike_full3d/BUILDING.md`), and LITE already steps down glow, MSAA and 3D scale (`spike_full3d/porch_look.gd`, `LITE_BELOW` 50 for 3s). That gate has not been measured on a physical device. Meanwhile draft kitchens already report 206 draw calls and ~473k primitives in a software capture (`docs/renders/porch3d/kitchen-immersive/README.md` on #233), and the full-day kitchen preview averaged 34.66 ms/frame on llvmpipe (#236). Expanding now risks building content the phone cannot hold.
- **Concrete change:** Play the current `duffquest-porch3d.apk` and the `/porch3d/` web build through the fight and the walk home. Record build SHA, FPS (top-right readout in `porch_hud.gd`), whether LITE kicked in, hitches, and a couple of screenshots. Do not merge kitchen, neighborhood, or full-day previews until that note exists. Cloud or llvmpipe numbers do not count.
- **Files:** `spike_full3d/PORCH_POLISH.md` (PR #228), `spike_full3d/porch_look.gd`, `spike_full3d/porch_hud.gd`, `.github/workflows/build.yml`

### 2. Fix the skillet so it reads as a swung pan
- **Effort:** S
- **Problem it solves:** Duff's phone playtest already reported a poor skillet animation. The pan is a free primitive (`porch_art.gd` `skillet()`) parented to `LeftHand` with a static `SKILLET_GRIP` (`fight_core.gd`) while the body plays punch clips that were not authored for a pan. A "bonk" also plays under every landed punch, which can sell a mismatch. PR #228 already names this and asks for in-engine previews before shipping.
- **Concrete change:** Do the visual pass in #228: keep a clean no-prop fallback, preview idle / celebration / amused reaction on the approved body, and only keep the bonk when the pan actually connects. No new Meshy spend, no new moves. Show Duff the clips before they ship.
- **Files:** `spike_full3d/porch_art.gd`, `spike_full3d/fight_core.gd` (`SKILLET_GRIP`, bonk calls), `spike_full3d/rig_actor.gd`, `spike_full3d/PORCH_POLISH.md`

### 3. Put one title on every player-facing screen
- **Effort:** S
- **Problem it solves:** Bots, itch copy, the porch title card and `package/name="Fork Around 3D"` will drift while #234 is still a draft and `STATUS.md` / `HANDOFF_CHATGPT.md` still describe the Nov 26 name.
- **Concrete change:** Finish and merge the already-started branding PR (#234) once its save-compat checks are accepted, or explicitly hold the old title everywhere until that day. Do not rename the repo, package id, itch slug or save keys. Trademark screening notes for the previous title already live in `docs/FIND_OUT_ENGINE.md` on #232; treat clearance as Duff's call, not a bot's.
- **Files:** `data/cast.json`, `data/cast_public.json`, `spike_full3d/project.godot`, `spike_full3d/porch_hud.gd`, `spike_full3d/export_presets.cfg`, PR #234

### 4. Keep the browser touch backup, and regression-test the sideways shell
- **Effort:** S
- **Problem it solves:** `TouchScreenButton` misses taps in mobile browsers. `porch.gd` and `porch_hud.gd` already re-hit-test touches in `_input`. `web_shell.html` rotates the canvas 90° in a portrait window and remaps coordinates. That pair is easy to break and was a real gotcha (`spike_full3d/HANDOFF.md`).
- **Concrete change:** Add a smoke or Playwright check that a portrait-window tap on A / roll / pause still fires after the CSS rotate. Do not remove the `_input` backstop. Re-test after any HUD or shell edit, including iPhone Safari with rotation lock on (PR #217).
- **Files:** `spike_full3d/web_shell.html`, `spike_full3d/porch.gd`, `spike_full3d/porch_hud.gd`, `spike_full3d/smoke.gd`

### 5. Stop stacking preview branches; pick one integration path
- **Effort:** S (process)
- **Problem it solves:** There are currently eight open 3D-related PRs. Kitchen, neighborhood and the recovered full-day loop are isolated on purpose, but it is easy to treat them as "the game." The full-day preview (#236) is a fixed Grade A fixture that writes canonical `Shift` records; it is not the missing first-shift minigame, and its own README says so. Survive Tuesday (`docs/PLAYABLE_DAY.md` on #232) already warns not to stack unfinished previews onto production.
- **Concrete change:** Keep #229–#233, #231 and #236 as reference previews. After the porch phone gate, start the first playable day from current `main` in a new branch, grafting only the accepted kitchen look and the existing `Shift` / `Daily` / `Life` / `SaveGame` contracts. Do not merge visual previews just because desktop smoke is green.
- **Files:** `docs/PLAYABLE_DAY.md` (PR #232), `tools/after_work/full_day/README.md` (PR #236), `spike_full3d/kitchen_preview.gd` (PRs #229–#233), `spike_full3d/neighborhood/README.md` (PR #231)

### 6. Make the special meter obvious before fight three
- **Effort:** S
- **Problem it solves:** The Nov 26 first-timer scored the porch 5/10 and called R unexplained. Pass 1b added a Controls card and `foe_data.gd` `teach` lines, but Sir Sends-It-Back is still the first fight that forces R (`"Only R breaks his cloche…"`). Reviews were waived, so this may still be confusing.
- **Concrete change:** Pulse or caption the R ring the first time the meter fills, even in fight one or two. Keep `teach()` / `_learn()` and the static `learned` map so Retry does not re-lecture. One line, one ringed button, no new move.
- **Files:** `spike_full3d/foe_data.gd`, `spike_full3d/fight_core.gd` (`teach`, `_learn`, `learned`), `spike_full3d/porch_hud.gd` (R ring)

### 7. Rare three-eyed fox cameo on the walk home
- **Effort:** S
- **Problem it solves:** The studio rule is already written (`docs/MASCOT.md`): a rare cameo among the overworld animals, never a pal, never ruins a run. It is not in the 3D slice yet. Duff still OKs the fox art first.
- **Concrete change:** One peek on the yard or sidewalk after the porch is secured (trash-panda adjacent, as Duff asked). No follower, no combat buff, no mid-fight spawn. Use approved fox art only.
- **Files:** `docs/MASCOT.md`, `spike_full3d/porch_art.gd`, `spike_full3d/porch_zones.gd`, `spike_full3d/zone_apartment.gd`

### 8. Deepen home USE verbs without adding private details
- **Effort:** S
- **Problem it solves:** The apartment already feels lived-in (`zone_apartment.gd`: couch, fridge, crib peek, blinds, squeaky duck) and that is the right kind of charm. New personal facts, real names, or unapproved partner lines would violate the public-repo rules in `CLAUDE.md`.
- **Concrete change:** Add more fictional, silent interactions in the same pattern (radio, laundry basket, fridge drawings that are already in the set). Keep household characters on `zones.spots` as they are. Any new spoken line still goes through Duff, one pitch at a time, and through public tokens. Do not add new real names to models, docs or commits.
- **Files:** `spike_full3d/zone_apartment.gd` (`uses`, `spots`), `spike_full3d/porch.gd` `use()`

---

## Medium bets

### 9. A cheaper LITE path that the kitchen can actually use
- **Effort:** M
- **Problem it solves:** Full-quality look enables glow, MSAA 4X, ink-outline `next_pass` on every fighter surface, contact shadows and a shadow-blurred sun (`porch_look.gd`). LITE only drops glow, MSAA and resolution scale. A mid-range Android that just barely holds the porch will fall over in an enclosed kitchen with five rigs and denser lights.
- **Concrete change:** Extend LITE (or add a second step) to disable outline passes, shrink shadow distance/resolution, cap active OmniLights, and swap distant bodies to idle-only or lower-poly stand-ins. Reuse the same guard in the kitchen preview. 60 fps still has to be proven on the phone, not in the cloud. Keep the golden-hour color script in `porch_daylight.gd`.
- **Files:** `spike_full3d/porch_look.gd`, `spike_full3d/ink_outline.gdshader`, `spike_full3d/porch_daylight.gd`, `spike_full3d/kitchen_preview.gd` (PRs #229–#233)

### 10. Kitchen camera and HUD clearance before any station gameplay
- **Effort:** M
- **Problem it solves:** The immersive kitchen improved enclosure (#233) but its captures have no HUD. The full-day report already saw station signs overlapping the HUD and the pass/booths hiding the cook. The porch camera was built exactly to keep fighters left of the thumb buttons and above the stick (`porch_camera.gd` `SHIFT`, `RIGHT_EDGE`, `BOTTOM_EDGE`).
- **Concrete change:** Reuse those framing rules (plus a closer station camera when a grill is active, as `docs/PROJECT_ALIGNMENT.md` already wants). Move or scale station labels so they never sit under `porch_hud.gd` buttons. Prove it at 844×390 and a wide landscape, with the thumb cluster on.
- **Files:** `spike_full3d/porch_camera.gd`, `spike_full3d/porch_hud.gd`, `spike_full3d/kitchen_preview.gd`, `tools/after_work/full_day/README.md`

### 11. Ship a grill-only first shift, not five live stations
- **Effort:** M
- **Problem it solves:** The 2D game's full line (grill, fryer, sauté, cold, pass, plus shuffled shifts and autopilot in `scripts/waffle.gd` / `scripts/shift.gd`) is a lot to rebuild at once. The kitchen preview already places five stations. Survive Tuesday correctly limits the first day to a 3–5 minute grill slice (four slots, three burger variants) and leaves the other stations closed.
- **Concrete change:** Build one reusable station framework on the grill only. Decorative or "closed" signs on the rest. Score with the planned 60/25/15 accuracy/speed/waste weights, but pay and fatigue must go through existing `scripts/shift.gd` and `scripts/daily.gd` once, not a second economy. Recoverable mistakes, not a fail spiral.
- **Files:** `docs/PLAYABLE_DAY.md`, `scripts/shift.gd`, `scripts/waffle.gd`, `scripts/daily.gd`, `spike_full3d/kitchen_preview.gd`

### 12. Bring 2D combat payoff into the 3D KO and hit feedback
- **Effort:** M
- **Problem it solves:** The 2D game's signature juice is still ahead of the remake: `scripts/juice.gd` (hit-stop, shake, impact sparks), comic-panel knockouts (`scripts/knockout.gd`, `docs/knockout_cutscenes.md`), and laid-out barks (`scripts/barks.gd`). The porch already has hit-stop, shake, knockback, pops and win/KO cards (`porch_feel.gd`, `porch_hud.gd`), but the first-timer still reported missing hit feedback, and the 3D end screens are not the comic-panel beat players already love.
- **Concrete change:** Port a short KO panel sequence for the three porch foes (reuse style C stills where they exist; no new personal photos). Add a cheap spark or impact ring on a landed bonk. Add the long-queued shake on/off setting (QUEUE IDEAS, Nov 8) while you are in `porch_feel.gd`.
- **Files:** `spike_full3d/porch_feel.gd`, `spike_full3d/porch_hud.gd`, `scripts/juice.gd`, `scripts/knockout.gd`, `docs/knockout_cutscenes.md`

### 13. Wrap the existing Duffphone, don't invent a second one
- **Effort:** M
- **Problem it solves:** Duffphone 2.0 / Glitch (`docs/DUFFPHONE_2.md` on #232) is a strong daily-life idea, but the 2D game already has a phone (`scripts/main.gd` `open_phone()`, `scripts/hud.gd` `_draw_phone()`, Settings and Gear as apps). A greenfield phone will drift from cash, calendar and save state.
- **Concrete change:** First audit the 2D phone and present it as a landscape panel in the 3D HUD (Messages, Calendar, Banking only). Glitch stays offline, handcrafted, and later. No network, no real-device data, no second ledger. Honor the interruption / back / input-leak rules already written in that design doc.
- **Files:** `docs/DUFFPHONE_2.md`, `scripts/main.gd`, `scripts/hud.gd`, `scripts/minigames/settings.gd`, `spike_full3d/porch_hud.gd`

### 14. Keep the 2D sim as the authority; 3D is a view
- **Effort:** M
- **Problem it solves:** `scripts/daily.gd`, `scripts/life.gd`, `scripts/shift.gd`, `scripts/save_game.gd` and `scripts/town_life.gd` already run the month, rent, energy, rapport and doors. The neighborhood README (#231) says the visual scheduler must be read-only. The after-work and full-day previews invent local fixtures and adapters, which is fine for a prototype and dangerous if they become a second game.
- **Concrete change:** Any integrated day loop should call the existing systems and never write cash, pay or fatigue twice (the #236 reload rule is the right instinct). NPC placement reads the sim; it does not invent schedules. Keep the live 2D itch edition untouched until the 3D day actually covers it.
- **Files:** `scripts/daily.gd`, `scripts/life.gd`, `scripts/shift.gd`, `scripts/save_game.gd`, `scripts/town_life.gd`, `spike_full3d/neighborhood/README.md`, `tools/after_work/evening.gd`

### 15. One spatial language for interiors
- **Effort:** M
- **Problem it solves:** The apartment is a sitcom cutaway (`zone_apartment.gd`: back wall, open to the camera). The kitchen previews are moving toward an enclosed room with a ceiling, booths and a closer perspective. On a phone, mixing those two will feel like two different games and will fight the same HUD.
- **Concrete change:** Pick one rule and write it down: cutaway-for-readability at home and work, or enclosed rooms with a contextual station camera. If the kitchen stays immersive, give the apartment the same camera grammar (explore vs station) rather than a second art language.
- **Files:** `spike_full3d/zone_apartment.gd`, `spike_full3d/porch_camera.gd`, `spike_full3d/kitchen_preview.gd`, `docs/PROJECT_ALIGNMENT.md`

### 16. Diner-ticket UI at work, comic panels in fights
- **Effort:** M
- **Problem it solves:** The approved interface board (PR #232, `docs/art/wrr-concepts/interface-options.jpg`) already splits the three modes: diner tickets for cooking, graphic-novel panels for encounters, original Duffphone for daily life. The porch HUD still uses the 2D game's teal / plum / red button roles at 3× scale, which is correct, but the kitchen will need a ticket rail players can read at a glance (Rush already taught how painful an unclear ticket is).
- **Concrete change:** When the grill slice starts, draw orders as diner tickets (cream, charcoal, worn teal, amber) with large type and 44 px touch targets. Keep existing button roles. Do not distress the art behind text.
- **Files:** `docs/PROJECT_ALIGNMENT.md`, `docs/art/wrr-concepts/interface-options.jpg`, `spike_full3d/porch_hud.gd`

### 17. Reuse 2D barks and voice in 3D bubbles
- **Effort:** S–M
- **Problem it solves:** The 2D bark system already rate-limits, prioritizes telegraphs, and avoids overlapping damage numbers (`scripts/barks.gd`, `docs/voice.md`). The porch has speech bubbles, but they are local. A remake that drops the Palahniuk asides and combat chatter will feel less like the 2D game players already have.
- **Concrete change:** Feed the existing bark table (public-edition filtered) into the 3D bubbles. Keep the porch rule that other people's bubbles never sit on Duff (`spike_full3d/HANDOFF.md` pass 1b).
- **Files:** `scripts/barks.gd`, `docs/voice.md`, `spike_full3d/porch_hud.gd`, `data/cast_public.json`

---

## Bigger bets (later)

### 18. Authored skillet and kitchen clips, not props glued to punch cycles
- **Effort:** L
- **Problem it solves:** The same clip-reuse problem as idea 2, at shift scale. The approved performance plan already lists seven kitchen clips (ready, grill work, pan toss, plating, order-up, exasperated, shift-done) and five shared emotional states. New clips cost Meshy credit and need in-engine approval.
- **Concrete change:** After the skillet visual pass, budget the first kitchen batch, reuse existing 24-bone clips where they work (`tools/share_clips.gd`, `tools/bake_*.gd`), and show Duff each clip in-engine. Any single Meshy job over 50 credits still needs his yes. Check `sendback`, `camper`, `coupon` and `allergy` before buying new bodies (they are already in `spike_full3d/models/` and excluded from the porch web export).
- **Files:** `spike_full3d/rig_actor.gd`, `spike_full3d/tools/bake_*.gd`, `spike_full3d/tools/share_clips.gd`, `spike_full3d/export_presets.cfg`, `docs/PROJECT_ALIGNMENT.md`

---

## What to keep from the 2D game

These are already shipping in the root project and should be treated as the remake's baseline, not optional flavor:

- Daily pressure: rent, shifts, energy, the 30-day calendar (`scripts/daily.gd`, `scripts/life.gd`).
- Combat feel and comic KOs (`scripts/juice.gd`, `scripts/knockout.gd`).
- Teach-by-doing and big phone buttons (already started in the porch; keep the 44 px / role-color rules).
- Duffphone as the daily-life hub (`scripts/main.gd` `open_phone()`), not more world markers.
- Public vs family editions and tokenized names (`data/cast.json`, `data/cast_public.json`). Never ship the family APK publicly.
- Style C lettering, three button roles, and "no small explanatory text on play screens" (`CLAUDE.md`).
- Muscle-memory kitchen competence: the 2D shuffled shift and autopilot (`scripts/waffle.gd`) should inform the 3D grill, not be thrown away for a generic cooking sim.
- The EarthBound / working-class satire tone. Serious beats still get to breathe (`docs/FIND_OUT_ENGINE.md` on #232).

---

## Bugs and smells worth flagging now

- **Unscored porch after pass 1b.** First-timer 5/10 issues (Mike, void, HUD coverage, missing hit feedback, unexplained R) were addressed in code on PR #218, then reviews were waived. Until a phone playtest or a new first-timer run, do not treat the porch as "done."
- **Skillet presentation.** Owner-reported; see idea 2.
- **Kitchen cost and occlusion.** 206 draws / ~473k primitives in the immersive preview; station signs vs HUD and booths hiding the cook in the full-day captures; apron cloth may clip; steel reads brighter than the concept. Hair is still the un-tied original mesh.
- **Full-day preview is a fixture.** `#236` closes a shift at fixed scores and pay. Useful for day-loop plumbing, misleading if described as playable kitchen gameplay.
- **`learned` and `stay_lite` are static.** They correctly survive Retry in one process (`fight_core.gd`, `porch_look.gd`) and could leak if a future menu returns to the title in the same Godot run. Worth a smoke case when a title "New Game" is added.
- **Shutdown leaks.** Root and porch test runs already print ObjectDB / resource warnings. Not a player-facing bug yet; do not ignore them once more scenes load and unload (`porch_zones.gd`).
- **Existing model filenames** under `spike_full3d/models/` already include real first names. Do not add more. Future exports should prefer public-safe aliases.
- **Previous-title trademark screening** is documented on #232. It is a naming risk for anything still labeled "Fork Around and Find Out," not a legal conclusion. Duff decides.

## Suggested order

1. Phone FPS + skillet pass on the live porch (ideas 1–2, PR #228).
2. One player-facing title (idea 3) and the special-meter cue (idea 6).
3. Grill slice with inherited camera/HUD/LITE rules (ideas 9–11), still isolated.
4. Survive Tuesday integration on a fresh branch from `main`, with 2D sim as authority (ideas 5, 14).
5. Phone panel, tickets, KO panels, fox cameo, deeper home USEs (ideas 7–8, 12–13, 16–17).
6. Authored clips and later stations (idea 18) only after the day is fun on a phone.
