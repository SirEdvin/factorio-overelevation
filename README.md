# Overelevation

A Factorio 2.1 mod about building **up**. The goal is to carry belts and pipes more than one level above ground, so a busy crossing can use the space over a factory instead of forcing another detour.

Imagine a belt feeding assemblers at ground level, a water pipe crossing above it, and a second belt carrying circuits over both. Each route should keep working when you change one of the others.

**Status:** Development build 0.1.3 for Factorio 2.1.25. Base and Space Age work without Transportation Galore. Make a backup before updating, especially if you built on Aquilo in an earlier version.

**On Aquilo:** Unheated elevated routes now freeze, including items inside a splitter and on a ramp. [Heated platforms](#heated-platforms-on-aquilo) carry heat along the line without a second ground route.

## Before changing startup settings or mods

1. Make a separate backup with the original mods and settings. Stop supply, empty both belt lanes and drain connected pipes. Dismantle routes that use a height or source you're about to remove, including mixed spans and pending ghosts. Do this **before** switching off integration or excluding a source, too.
2. Try the change on a copy. Shorter spacing applies to new and rebuilt spans. An intact longer run can still drain, but needs intermediate supports when rebuilt. Reopen the planner after changing settings. Surviving paid pieces of a broken, drained span stay in place; complete it with available material or mine the pieces.
3. If anything is missing or a broken route still holds cargo, return to the **pre-change save** with the original mods and settings. Factorio can delete prototypes and their contents before the mod sees the save. Overelevation stops loading if it detects cargo it would have to discard during cleanup. Re-enabling a provider does not recreate deleted items, fluid or research.

## Elevation research

`oe-levels` enables 1–3 levels above ground (default 3). Each force researches them in sequence. Start with automation, logistic and chemical science and keep all earlier packs at each step. Each unit takes 30 seconds in a standard lab.

| Level | Base: add | Space Age: add | Units |
| --- | --- | --- | ---: |
| 1 | Chemical | Chemical | 100 |
| 2 | Production | Space | 200 |
| 3 | Utility | Electromagnetic | 400 |

Base needs neither military science nor a rocket launch. Level 1 unlocks a universal support (two steel plates and two iron gears) and ramp (four of each). Higher levels use the same parts. Height never grants a transport recipe or supplies the transport itself. `oe-span-limit` sets maximum spacing between anchor centres (1–64 tiles, default 10). Before lowering limits or removing a provider, back up the save and drain and dismantle affected routes.

A piece needs the highest level it touches. If only level 1 is unlocked, a blueprint can still place a level 1 pipe and an ordinary belt, but skips **all** parts of a 1→2 splitter ramp. Nothing is paid, requested or reserved for that ramp. Research the level shown in the message, then paste again. Unlocking alone does not queue construction. Mods pasting by script must supply `by_player` or `raise_built=true` so the game sends build events.

### Heated platforms on Aquilo

Research **Heated platforms** after Elevated transport 1 and Cryogenic science pack. It costs **200** sets of automation, logistic, chemical, space and cryogenic science (30 seconds each). This unlocks two recipes, not a new height. Each recipe takes two seconds:

| Craft | Ordinary part | Heat pipes | Lithium plates |
| --- | --- | ---: | ---: |
| Heated support | 1 support | 1 | 1 |
| Heated ramp | 1 ramp | 3 | 1 |

Hold a belt, splitter or pipe, press **Ctrl+J**, and switch **Standard → Heated**. The preview substitutes the heated parts; you still supply the original transport items. For example, a straight run five tiles long between two new anchors takes two heated supports and five belts. Robots need the exact parts shown. Without the research a pasted heated assembly is skipped, including its transport pieces. Research it and paste again.

Connect a hot **heat pipe** to the tile immediately **west of a level 1 support**, **east of level 2**, or **north of level 3**. A ramp can also take heat beside its centre tile, on either side perpendicular to travel. These directions are fixed on the map, even after rotating a blueprint. For a stacked crossing, feed the lower pipe from the west and the upper belt from the east. A copper jacket glows orange as its buffer heats. A long or busy line can need another feed.

A complete span conducts in both directions between heated endpoints. Only a heated ramp takes heat between decks. An ordinary endpoint, missing part or independent crossing breaks the heating path. Standard supports accept local heat on their own side but do not distribute it: heat each ordinary transport tile locally. Heat comes from real heat pipes, not from the transport material or a shared footing. After losing supply, the line cools and freezes with cargo in place. Reheat to resume, and thaw a frozen pipe before inserting a junction.

### Copying routes

Select the entire crossing with **Ctrl+C**, including the supports, both ramp ends and any wired devices. Rotate or flip the copy before placing it. Priority sides and their circuit conditions follow the splitter. Pipes look for compatible contacts again at the destination, so allow for extra requests and for a different material at the midpoint. Existing paid tiles are not repriced. Finish construction before copying a configured splitter. A script creating a plan with `create_blueprint` alone skips the player capture event.

## Trying the placement prototype

Hold an ordinary belt, pipe or splitter and press **Ctrl+J**. On a flat deck, drag a belt or pipe from one anchor to another. Drag diagonally for a bend; rotate with **R** or **Shift+R** to change the first axis. Gold outlines mark anchors, teal marks the span, and red marks an obstruction. Click the end of the preview to confirm. A single tile makes a supported endpoint. Press **Q** to leave the tool.

**Ctrl+Shift+↑/↓** changes your starting height without placing anything. **Ctrl+↑/↓** previews a one-level incline from there. For example, from the initial level 1 press Ctrl+Shift+↓ to select ground, then Ctrl+↑ to preview a climb. Splitter bodies start above ground. Rotate with the normal rotation keys; **H** and **V** reflect the layout. After placement the planner stays at the destination height. Missing or out-of-reach parts appear as construction ghosts. Bring the missing items and repeat the same plan, or let construction robots finish it. A changed bill requires another confirmation.

Drag **from the sending support to the receiving support**, even if they touch. Joining two paid neighbours costs nothing. End a faster branch on a slower belt's support to side-load it. A span between supports isn't a junction. After draining, removing just the foot of an inline support reuses the belt above it if the original straight run is still in range. Corners and longer gaps stay disconnected.

### Using a splitter

Plan with a splitter on the deck you want to split. One body spans two parallel rows and needs one support. Switch back to a belt and drag each input **to** its half of the splitter and each output **from** that half, following the direction of travel. Neither contact charges another splitter or support.

Click the splitter body to set input and output priorities. Centre a switch for balanced operation. Choose a filter to send that item to the priority output. Attach red or green wires to the body, then open it to choose which settings follow circuit signals. For a condition, clear the second signal to use a number instead and press Enter to confirm the number.

### Take a filtered branch off a bus and bring it back

Select the splitter's **common deck** first, then use Ctrl+↑ or Ctrl+↓ to choose the other height. **Split** sends one output there. **Merge** takes one input from there and keeps both outputs on the common deck. H and V reflect the layout. With a modded splitter that has several matching belt speeds, choose the material from the list before placing. The planner remembers that choice until you leave with Q. A branch costs one splitter, one support, one ramp and three belts of the selected type.

Try this eastbound layout with the default span limit. The `branches` test uses a discovered splitter and belt supplied by the test mod, both running at fast-belt speed. In a normal game you can use the standard fast pair instead.

1. On level 2, place **Split** at column 0 with its foot on the bus row and its right output rising to level 3 on the row immediately south. Set the output to Right and filter iron plates.
2. Select level 2 again. At column 10 on the same row, select level 3 as the other height and switch to **Merge**. The right input descends from level 3. Give this input priority.
3. Drag the level 2 bus from the first body to the second, then drag the level 3 branch from column 3 to 7 on the southern row. The two ramps already cover columns 1–3 and 7–9 there. Only columns 4–6 need more branch belts.
4. Feed iron and copper to the two inputs and draw two output belts from the second splitter. Iron travels on the other deck; copper stays on the bus. Block one exit to see the merge favour iron, then reopen it to drain both streams.

With an empty hand, hover the body of a drained splitter ramp. **R** or **Shift+R** rotates the assembly around its support. **H** or **V** mirrors it, including left and right priorities. A blocked branch, a wire that would be stretched too far or cargo still in the assembly or its attached spans stops the edit.

### Two-level belt bridge

Research level 2. Bring 20 yellow belts and four ramps, plus a ground feeder and receiver. With the default spacing, pick a clear eastbound row and call the first ramp tile 0. Put the feeder at −1 and the receiver at 20, both facing east. In the planner select ground, face east, and place these inclines by their first tiles:

| Start tile | Change | Occupied tiles |
| ---: | --- | --- |
| 0 | Ground → 1 | 0–2 |
| 3 | 1 → 2 | 3–5 |
| 14 | 2 → 1 | 14–16 |
| 17 | 1 → ground | 17–19 |

Select level 2 with the starting-height controls, then drag from 5 to 14 and confirm. The two ends are already paid, leaving eight belts to install. Watch the two lanes climb: the items you see nearby follow the actual belt contents, including when a destination backs up.

To use all three heights at tile 9, call the belt row 0 and count positive rows south. Run iron north on the ground from row 3 to −3. Above it, place a northbound pipe ramp from 6 to 4, then another from −4 to −6 back to ground. The seven level 1 pipes between them join automatically. Attach ground pipes at 7 and −7. You can build the circuit bridge first or last.

#### What the extra height buys

The `crossing` fixture measured these routes in base and Space Age 2.1.25, with logistics and level 2 researched, the same yellow-belt feed and demand, and both lanes supplied. Bills exclude the common feeder and receiver. First arrival is measured from the first feed to the receiver in game ticks. All five sustained **15 items/s** (200 items in 800 ticks), including after recovery.

| Route | Bill for the crossing | Space needed | First arrival |
| --- | --- | --- | ---: |
| Ground | 20 belts | Clear row | 672 |
| Ground detour | 24 belts | Two rows of offset and a free crossing | 772 |
| Underground | 14 belts, one underground pair | Ends at 7 and 12 and a free tunnel | 672 |
| Level 1 | 20 belts, two ramps, one support at 10 | Clear first deck, so not through this water line | 672 |
| Level 2 | 20 belts, four ramps | Clear approach and exit; no foot at the crossing | 672 |

Use the underground pair if it fits. The extra deck buys a path when a tunnel or its ends are taken, not more speed. The reference rows had clear corridors; the two-deck run crossed both working lines.

At the cold restart, the bridge had accepted 376 circuits and delivered 208, with both lanes occupied. Blocking its receiver for 800 ticks stopped intake. Reopening released 58 items in 200 ticks, then 200 in the next 800. The bridge drained with **760 sent and 760 received**, versus 950 each on uninterrupted rows. Mining it returned the 20 belts and four ramps. The ground line delivered 1,226 iron plates, including 200 during the blockage and 24 in the first 96 ticks after removal. The pipe delivered 52,000 units of water while retaining 750 at 35 °C. The test withdrew and replaced 10 units per tick; that's the imposed demand, not a pipe throughput limit.

For removal, stop the feed and leave the outlet open. Drain connected pipes before mining them. A loaded section refuses removal; retry once it empties. Marking an empty section disconnects it immediately, even before the robot arrives. Cancel the mark to reconnect intact work. After removal, draw the same route again to replace missing pieces; demolition does not place replacement ghosts.

### Joining and separating pipes

With a pipe in hand, press **Ctrl+J** and point at a single tile. Each support looks north, east, south and west on its own level. The first compatible support or facing ramp in range joins automatically. Check the highlighted paths and **whole bill** before confirming: one support can add four spans. Another span, an incompatible connection or a demolition mark stops a search. To keep two runs apart, offset their supports, change height or leave more than the maximum spacing. Empty pipes can still join, so don't rely on what you intend to fill them with later.

For a water bridge, use the four inclines in the belt example with pipes instead of belts. With the default spacing the third ramp also requests the eight intervening pipes. You don't need a final drag. Connect ordinary ground pipes to the two outward-facing ends. Flow can reverse without turning the ramps.

Different compatible pipes meet halfway. Seven intervening tiles take four pipes from the west or north and three from the opposite end. To add a junction, drain the run and place a single support on an interior tile. Mining just the middle support of a straight run rejoins its two ends if they're in range. The edit reuses paid material and returns displaced pipes. A change of material can leave new ghosts even if you have the items: repeat the plan from an endpoint or let robots finish. To dismantle rather than rejoin, mark the support **and** the pipe above it together.

## Transport compatibility

Overelevation snapshots visible, player-placeable `transport-belt`, `pipe` and `splitter` entities during its `data-final-fixes.lua`. Add the source and its placing item by the end of `data-updates.lua` to guarantee discovery. A later final-fixes addition may be too late. Matching uses the item's `place_result`, not its name, a recipe or a splitter sound reference.

Completed routes and planner previews use the installed belt, splitter or pipe graphics. The towers and frames are original models. Ramps tilt or foreshorten the source's straight sections to follow the incline. The ZIP references the installed textures without copying them. Unsupported sheets or incomplete pipe picture sets fall back to generic hardware.

Pipe ends, bends, tees and crosses follow completed connections at that height. The preview shows the planned joins, but a missing tile leaves the built arm capped. Elevated pipes use solid straight sections rather than fluid windows. Belt treads animate independently of the load. Item icons follow the actual lane positions every tick near players, including when a lane backs up.

- `oe-auto-integrate-mods` defaults to on. Off keeps only the standard source names, including turbo with Space Age. Editing a standard source does not create a new tier.
- `oe-excluded-prototypes` takes exact **entity** names separated by commas. Spaces around names, duplicates and unknown names are harmless. Exclusions also apply to built-in transport.
- Authors can opt out before discovery, for example `data.raw.pipe["my-pipe"].oe_ignore = true`. Neither integration setting overrides that veto.

Hidden and internal helpers, underground and linked belts, lane splitters and pipes to ground are not sources. Look for `[Overelevation] Skipping` in `factorio-current.log` for missing or ambiguous payments, unsupported footprints or ports, and occupied generated names. Skipping a source leaves its ground version alone.

## Build and test

From the repository root, with Python 3.10+ and no third-party packages:

```sh
python3 tools/build.py
python3 tools/smoke.py --engine /path/to/factorio
```

The build writes `overelevation_<version>.zip` and prints its SHA-256. Only the files in [overelevation/](overelevation/) and the [MIT license](LICENSE) ship. For manual testing, put the ZIP in an isolated profile’s `mods` directory and enable Overelevation.

The smoke test needs the Factorio **2.1.25** Linux installation directory containing `bin/x64/factorio` and `data/` with Space Age content. Omit `--engine` to use `~/.local/share/factorio-engines/2.1.25/headless`. For base and Space Age it creates a seeded map, runs a private loopback server to a checkpoint, then loads that snapshot in a fresh test process. It checks the staged ZIP's SHA-256, active version and expansion set, phase markers, test completion and clean exits. Logs and saves stay in the printed temporary directory.

`python3 tools/smoke.py --fixture startup` (the default) checks 12 consecutive updates on each side of the reload. Run `python3 tools/smoke.py --fail` as a negative control: expect a nonzero exit with `Deliberate cold assertion`, not a pass. Test modules in `tests/` return a function of `(step, warm)`; return true to request the checkpoint or finish the cold test. Keep state needed across the boundary in `storage`.

For the occupancy probe use a **graphical** installation: `python3 tools/smoke.py --fixture occupancy --mode base --engine /path/to/base`. Repeat with `--mode space-age` and its full installation. At the cyan circle four tiles east of the character, hover the centre, press R once, then hold right-click to mine the middle member. Close the window after the ring turns green (the client has just over five minutes including startup). The combinators are test stand-ins for reservations and supports, not working elevated belts.

`python3 tools/smoke.py --fixture belts` compares a 20-tile ground control, a tunnel with exposed ramp links, and a distance-matched carrier with four transitions across two private decks. `OE_BELT` in the warm and reload logs records first arrivals, supply, receipts and retained cargo. The supply and receiving tiles are included in counts. `OE_CONTACT` checks that an inserter can steal from the exposed control but not the isolated route. These are feasibility tests, not player features.

`python3 tools/smoke.py --fixture splitters` places native splitters at matching coordinates on two carrier surfaces. It exercises both ramp sides, filtered splitting, signal-controlled input priorities under contention, and reopening an output after reload. The companion wires the splitters across surfaces; this does not verify a player-facing editor.

`python3 tools/smoke.py --fixture pipes` tests native per-deck connection categories and a deliberately disconnected joint. The fixture closes the joint, checks pumped delivery on a short line and refusal on an overextended line, reloads against a full sink, then disconnects and reconnects. `OE_FLUID` reports line, pump and sink quantities; the conservation tolerance is 0.001 fluid units.

`python3 tools/smoke.py --fixture robots` rotates a captured blueprint with two overlapping inert components. A steel plate stands in for the support and a belt pays for the carrier. Each robot network gets one part before reload and the other afterwards. The probe also cancels an unpaid copy, locks both parts while a separate belt holds cargo, drains it and verifies exact robot returns.

For `--fixture controls` use the same graphical setup as `occupancy`. Hold the supplied seven belts over the tower four tiles east of the character. Press Ctrl+K (the test selector, not the Ctrl+J planner), click, Ctrl+↑, click, Ctrl+↑, click, Ctrl+↓, R, H and Q. Close the client when the belt cursor returns and the green ring appears. The test checks all three overlapping selections, preview transforms, unchanged tower directions and stock, and restoration of normal hover.

`python3 tools/smoke.py --fixture heating` compares four ground belts against a detached lane and a circuit-gated copy. In Space Age the lab is associated with Aquilo. The gated lane must hold its item through reload and move it after adjacent heat pipes warm the real-world components. This experiment covers ordinary belt tiles, not splitter or ramp heating.

`python3 tools/smoke.py --fixture freezing` checks the ordinary splitter and its linked ramp. Both plates must stay in place without heat, survive reload and reach the receiver when local heat is supplied.

`--fixture platforms` withholds cryogenic packs from powered labs before completing the research. `--fixture heated-build` rotates a locked blueprint, retries after research, reloads during robot delivery, checks exact refunds and exercises hand repair and a flipped paste. `--fixture aquilo --mode space-age` checks a splitter climb beside an independent belt and over a separately heated water line. It disconnects heat, lets the route and another wet pipe cool naturally, reloads, restores heat and compares both lanes with ground. The energy comparison includes the feeder and all receiving buffers over 40 seconds; allow ten ticks for native heat update batches. Run `--fixture aquilo-view --mode space-age --engine /path/to/space-age` in a full client for normal-zoom Alt-off captures in `script-output`.

`--fixture cold-upgrade --previous /path/to/overelevation_0.1.2.zip` creates a populated Space Age checkpoint with the previous build. It checks a loaded belt lane, linked water boxes and deck cleanup after upgrading the isolated copy. The test never opens a player save. Regenerate copper jackets, glows and icons with `python3 art/heated.py` after packing the ordinary hardware.

`python3 tools/smoke.py --fixture catalogue` loads a provider with differently named items, checks source properties and ground recipes, and repeats with integration disabled, exclusions, both together and explicit re-enabling. Each preset uses an isolated profile and the same player ZIP.

`--fixture research` installs the mod into an existing vanilla save for the default height limit and starts fresh for the other two. It grants the vanilla prerequisites, then runs the elevation technologies in powered, accelerated labs. It withholds the newest pack before each unlock and checks force and recipe state after reload. `--fixture blueprint` pastes a mixed blueprint with a fully stocked robot network, checks the rejected assembly and the independent builds, then reloads, unlocks and pastes again.

`--fixture placement` uses a graphical installation like `occupancy`. With the supplied splitters, point six tiles west, press Ctrl+J then Ctrl+↑ and click twice. Check the missing research message. Press Q to cancel; the fixture grants level 2. Repeat Ctrl+J, Ctrl+↑ and click once to build. Close the client after the six parts appear. This checks hand crafting and placement, not flow.

`python3 tools/planning.py base` and `python3 tools/planning.py space-age` automate a two-player placement race. On Linux they need Xvfb, xwininfo, libX11 and libXtst. The `--engines` directory must contain `headless`, `base` and `space-age` installations of the pinned version. The runner starts a loopback-only server and two graphical clients in disposable profiles. It checks private previews, deck selection versus ramp input, a stale confirmation, an obstructed drag and cursor restoration on both clients.

`--fixture routing` calls the packaged construction functions with a test player after a cold load. It checks a surviving ghost, bends, spacing at 10 and 4 tiles, fallback feet, stale previews, four belt/pipe crossing pairs, stacked supports and three consecutive ramps in each direction. It also joins two pairs of ramps with eight flat tiles: the end tiles of the slopes are nine tiles apart, so a limit of 10 needs no extra support and a limit of 4 needs two. This tests placement, not player input or cargo transfer.

`--fixture fulfillment` supplies the 20 belts or four ramps first, reloads the unfinished factory, then supplies the other material. It checks both lanes, a blocked outlet, recovery and the final item balance. `--fixture removal` checks mining and robot orders, including a wet support above a loaded belt, cancellation, cold demolition and quality-specific refunds.

`--fixture directed` compares the paid bridge, a two-turn variant and a fast side feed with ground controls. It checks each lane through a stall and reload, removes intermediate supports, and joins two adjacent runs with items waiting. `--fixture caps` is a separate native end-stop experiment: a matching total alone does not establish lane preservation.

`--fixture junctions` compares paid splitters with equal-length ground rows. It tracks four different materials through balanced, priority and filtered cases, blocks one exit across a cold save and checks both wire colours after refusing loaded mining. For `--fixture editor`, use a graphical client as above. Click the wired splitter six tiles west, set input priority to Left and enable Set by circuit for the output. Press Escape, reopen the body and close the client after the settings reappear.

`--fixture branches` runs that bus in four orientations with the branch on either side, above or below the bus. It withholds the final body or belt, checks the filter and wired input priority, stops an exit across reload and accounts for both materials. It also checks refusal of an unset, wrong-speed or stale belt selection.

`--fixture branch-ui` uses the full client. Point four tiles west and press Ctrl+J then Ctrl+↑. Select Test belt and Merge, then click the original tile to confirm. Press Ctrl+↑ to check the retained choice, Q to cancel, then Ctrl+J and Ctrl+↑ to see an empty picker. Press Q twice. With an empty hand hover the body, press R once against the obstruction, then again after the fixture clears it. Hover the rotated body and press H. The test checks the original output after refusal, both wires and the mirrored filter priority.

`--fixture waterworks` checks four-way bills, unpaid branches, obstructions, restricted pipes, midpoint ties and repair costs using a test provider with 375-unit pipes. `--fixture pressure` compares a 20-tile water bridge with a ground row using identical pumps. It saves at a full sink, reopens demand, drains and reverses the system, and mines the crossing wet and then dry. The ledger counts the segment, pump, sink and delivered volume every tick. Tolerances are 0.001 fluid units and 0.001 °C; fluid identity must match exactly. Ground crude oil and level 1 petroleum gas must keep delivering through both edits.

`--fixture locality` repairs one pipe tile with one span, then with 256 additional spans. It repeats on a separately labelled diagnostic ZIP with counters appended to the controller. In both editions each repair triggered two build/removal events, 12 local lookups, one discarded span, seven installed pipes and eight links. The counters saw no work across 300 idle ticks at either size or after a cold restart. Saving immediately after placing two pipe anchors produced five additional requests once after reload. These are operation counts, not UPS estimates. The diagnostic hooks never ship.

`--fixture stamp` uses a full client. After `OE_READY`, use Ctrl+C to select the entire crossing left of the camera, including the combinator but not the roboport. The fixture uses the resulting clipboard blueprint twice per destination, rotates both copies and reflects one. Robots receive transport first at one site and structure first at the other. It checks both wire origins, the mirrored priority and condition, the filter, all branch directions and the mixed pipe segment including two new requests.

`--fixture configuration` reloads independent copies of one populated checkpoint unchanged, with four-tile spacing, with only level 1, with integration disabled and without the test provider. It checks ground logistics research, in-flight belt deliveries, stored water and rebuilding a drained mixed span after source removal. It does not certify removing a loaded provider.

`--fixture crossing` runs the measured layout above, including the opposite construction order, checkpoint and demolition. `--fixture showcase` uses a full client with the same layout and captures Alt-off stills and a four-second sequence in `script-output`. After the crossing is removed, point at the lower right edge of the stacked tower six tiles west of screen centre. Close after `OE_LOWER`. The companion supplies and drains the routes directly; it does not simulate inserter limits or player clicks to build the crossing.

Compare `tiers-` and `ground-` at the same tick for two opposite bends at each installed vanilla speed. `items-608` through `items-656` compare sparse circuits on a ground belt and a two-level crossing on consecutive ticks. `pipes.png` shows the same junctions at ground and level 1 above a continuous climb to level 2 and back. `--fixture waterworks` also checks the preview, unpaid hub, completed cross and the remaining picture as each arm is removed.

## Development

[OpenSpec configuration](openspec/config.yaml) describes how to evaluate a proposed route. [AGENTS.md](AGENTS.md) covers the development workflow and verification. Use `openspec list --json` from this checkout to see active changes.
