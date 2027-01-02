# Tasks

## 1. Prove feasibility in Factorio 2.1.25

Use isolated base and Space Age profiles throughout. Run the same assertions on any alternative described in the design. Stop before dependent work and report the failing layout if neither candidate passes. An API field, screenshot or startup marker alone cannot pass a flow test.

- [x] 1.1 Extend the external companion pattern in `tools/smoke.py` and `tests/` for deterministic, multi-tick fixtures and separate-process reload. Document the invocation and verify edition, ZIP hash, phase markers, clean exit and detection of a deliberately failed assertion.
- [x] 1.2 Probe ground, level 1 and level 2 occupancy together. Build in both orders, reject same-deck intersections between endpoints and select, rotate and remove just the middle member in the graphical client; verify intact neighbours and pass-through clearance.
- [x] 1.3 Probe native belt carriers and ramp links using lane-tagged items over the worked crossing. Compare latency, stored count, sustained rate, turns, mixed speeds, side-loading, blocked recovery and cold reload against equal-length controls. Check unintended contact with belts and inserters above and below.
- [x] 1.4 Probe native splitter ports on two decks with live circuits, priorities and filters. Prove independent split and merge, both inclined sides, moving cargo and blocked-output recovery without connecting to a different deck.
- [x] 1.5 Probe fluid isolation, per-tile capacity, category restrictions and pipeline reach with crossing networks. Verify no premature flow through an unpaid section, no incompatible join and conserved contents through disconnection, blocked demand and cold reload.
- [x] 1.6 Probe separate structural and carrier ghosts using actual bots in both build orders. Verify item bills, transformed blueprint placement, loaded removal or safe refusal, cancellation, reload and refunds with no orphan entities or duplicated items.
- [x] 1.7 Exercise the ordinary-item shortcut, preview, manual height input, cancel, rotation, flip and overlapping selection with real client input. Record accepted controls, tested height range and carrier choices with evidence before committing to the production design.

## 2. Source catalogue and progression

- [x] 2.1 Add startup settings, deterministic discovery, internal `oe-` variants and runtime mappings under `overelevation/`. Test base and turbo families, plus a fixture mod providing all three families with differently named items. Compare speeds, animation, volume, filters, health, resistances, heating, surface restrictions and unchanged ground recipes.
- [x] 2.2 Implement `oe_ignore`, `oe-auto-integrate-mods` and `oe-excluded-prototypes`. Verify the default, each veto, combined precedence, off/on, whitespace, duplicate and unknown names, hidden helpers, unsupported classes and ambiguous sources. Document the discovery deadline, diagnostics and an author opt-out example in the README.
- [x] 2.3 Generate the shared support and ramp recipes and sequential research. Test default three and non-default counts, existing and new forces, locked upper ports by hand and blueprint, and independent tier access. Check actual base chemical/production/utility progression without military or space packs and Space Age chemical/space/electromagnetic progression. Document the gates and settings.

## 3. Routing and construction

- [x] 3.1 Implement per-level reservations, shared 1x1 footings, corner anchors and chainable 1x3 inclines. Test the exact span boundary and one tile beyond at multiple tiers, three consecutive ramps, all same-height crossing pairs, blocked feet and intermediate clearance. Verify a rejected edit leaves paid work untouched.
- [x] 3.2 Implement the proven planner controls, per-player preview, manual anchors, automatic support placement and level targeting. Verify cancellation restores the cursor, obstructions never force a climb, a stale confirmation spends nothing and one player's height does not affect another. Document the gestures.
- [x] 3.3 Compute one bill for preview and fulfillment, including ramps, shared endpoints and reused stock. Exercise hand building, shortages and robot completion in either order across reload. Check no incomplete flow, exact inventory deltas and automatic activation of completed spans.
- [x] 3.4 Implement durable removal intent, component reuse and recovery. Test stale robot orders, conflicting revivals, loaded edits, drain and retry, refunds by material and quality, and bulk demolition across reload without ghost regeneration. Document recovery steps.

## 4. Working item routes

- [x] 4.1 Connect only drawn directed spans through corners, slopes and side-loads. Verify an unrelated support stays separate and only a valid original straight continuation reconnects after removal. Match both ground lanes and rate through the worked route, including a fast-to-slow junction, blockage and reload.
- [x] 4.2 Implement elevated splitters with native-equivalent controls. Compare two saturated inputs, balancing, filters, both priorities, circuit wiring and a blocked then reopened destination against a ground splitter before and after reload.
- [x] 4.3 Attach a single inclined splitter branch in both split and merge geometry. Test ascent, descent, mirroring, rotation, filtered flow and input contention, including a rejected obstructed rotation with unchanged wiring. Demonstrate and document a bus takeoff and return using an automatically discovered splitter.

## 5. Working fluid routes

- [x] 5.1 Implement nearest compatible cardinal matching on placement and edit. Verify a four-way preview includes all material costs, shorter contacts win, and blocked, incompatible, wrong-height and out-of-range paths neither connect nor charge. Prove insufficient stock leaves inert ghosts.
- [x] 5.2 Assign mixed spans by midpoint with west/north ties. Check even and odd lengths in both build orders, restricted categories and per-material volume. Insert and remove a middle support; verify direct reconnection, exact reuse, surplus, deficit, over-limit disconnection and demolition suppression.
- [x] 5.3 Connect complete spans and ramps bidirectionally. Compare delivery with a matched ground network, test reversal, incompatible filled joins, full sink, cold recovery and wet removal. Reconcile fluid identity, temperature and totals with a documented precision tolerance. Document automatic joins and safe separation.

## 6. Blueprints, save state and presentation

- [x] 6.1 Round-trip a real blueprint of a mixed-material crossing with wired splitter ramp, rotated and flipped. Verify port directions, settings, material totals and automatic destination joins after reordered robot deliveries; paste again and check for duplicate connections or charges.
- [x] 6.2 Verify filtered event handling and bounded local repairs with instrumented fixtures. Compare idle and single-edit work on small and large unrelated networks; show no per-tick sweep of idle spans. Verify pending builds and active flows resume exactly once across cold load.
- [x] 6.3 Test populated copies with changed span and height limits, integration disabled and a provider removed. Verify unaffected networks and ground progression survive; document supported recovery, backup and rollback limits before users change settings.
- [x] 6.4 Produce original hardware, icons, previews and movement visuals, keeping editable sources outside the player package. Verify all orientations, visible cargo, stacked tower silhouettes and branch sides in the client without world text.
- [x] 6.5 Obtain visual review separately: show idle and moving crossings in both editions at normal zoom with Alt off, including a selected lower member and a flipped splitter ramp. Record approval or leave this check open.
  - Visuals approved on 2027-01-02 for the base and Space Age captures of `overelevation_0.1.2.zip` (SHA-256 `af13bbb5439b12ea223ac0e7e82f8f0cd9fa6f10a31a07c6619c90b5dbe71298`).

## Aquilo heated platforms

- [x] A.1 Prove independent heat feeds on stacked footings, heat loss and natural cooling, adjacent route isolation, native pipe heating and populated save migration on 2.1.25. Stop if heat leaks between routes, consumption is duplicated or ordinary planet progression changes.
- [x] A.2 Add Space Age Heated Platforms research, separate heated support and heated ramp recipes, and per-force access checks. Verify with real labs missing and then supplied with cryogenic packs, locked blueprint rejection, a second force, reload and absence in base.
- [x] A.3 Carry the hardware choice through planner previews, payment, robot delivery, blueprint transforms, repair and refunds. Check mixed ordinary and heated hardware, stacked members and stale bills. Document costs and heat-pipe placement.
- [x] A.4 Connect heated spans and ramps to external heat only through their own route. Preserve native freezing and consumption on ordinary and heated transport, including existing saves. Limit script work to active transfers and local topology changes.
- [x] A.5 Exercise the packaged Aquilo crossing through loss of heat, cooling, cold reload, resupply and removal. Verify both belt lanes, items inside a splitter and linked ramp, circuit settings, fluid totals and independent neighbours. Compare costs and sustained flow with a heated ground control.
- [x] A.6 Show the heated structures and their cold and hot states in the graphical client at normal zoom with Alt off. Obtain separate visual approval for the new hardware; the 0.1.2 review covers ordinary hardware only.

## 7. Packaged integration evidence

- [x] 7.1 Run `python3 tools/build.py`, `python3 tools/smoke.py` and the documented functional suite on the same verified package bytes in both editions. Reproduce the ZIP hash from a clean checkout and confirm no fixtures, saves or editable assets ship.
- [x] 7.2 Rebuild the README crossing in the packaged client. Measure ground, underground, one-deck and two-deck layouts at equal research and demand. Interrupt, restore and remove one route, cold-load with cargo in transit, and report counts, volume, rates and uninterrupted neighbouring delivery alongside the build instructions.
- [x] 7.3 Run `openspec validate --all --strict --no-interactive` and `git diff --check`. Include the tested ZIP hash, engine and mod matrix, functional and visual evidence, failures and untested cases in the implementation PR; do not mark deferred checks complete.
