# Design

## Context

`overelevation/info.json` targets Factorio 2.1 with only `base` required. `tools/build.py` packages the mod directory and license. `tools/smoke.py` and `tests/startup.lua` check activation on isolated maps in 2.1.25, not placement or transport. There is no existing route state to migrate.

The 2.1 source of Elevated Pipes 1.5.0 (Quezler/glutenfree, `bc1ea1a`, `mods_2.1/029_elevated-pipes/prototypes/entity.lua` and `control.lua`) uses underground fluid connections for spans and draws between fluid neighbours. Keep the idea of engine-owned flow, not its automatic ground ports or surface-wide redraw. The local 2.1.25 API documents a rail-specific planner, not a generic planner for belts. All simulation and input choices below are candidates until exercised.

## Goals / Non-Goals

Keep three things separate: where a player intends to build, which materials are installed, and which complete connections currently carry cargo. A planner preview owns none of the last two. Avoid new inventories of craftable elevation variants, a second copy of cargo in Lua, and global scans of idle infrastructure. Do not change ground prototype connectivity to make crossings work.

## Decisions

### Treat height and speed as independent axes

Snapshot eligible player-placeable sources at our `data-final-fixes` pass, before emitting any `oe-` variants. Index actual placing items, not recipe or item name guesses. Use the supported base/Space Age source identities when automatic integration is off; a third-party edit to an existing base belt does not create a new tier. Check exclusions first. Sort by type and source name, select only unambiguous placement mappings, diagnose unsupported geometry, missing items and ID conflicts without overwriting a source. Document the cutoff for late authors: set `oe_ignore` before this pass; later final-fixes additions cannot be assumed visible.

Generate only needed internal roles per source and height, retaining physical restrictions and relevant properties without copying ground upgrade or underground links blindly. Publish the mapping as `mod-data` for runtime filters. Do not infer functional belt compatibility from a splitter sound reference. Register the two structural recipes with first elevation research, not a recipe per material. Chain force technologies using `elevation-research`; check the actual edition's prerequisites and lab inputs. For extra enabled levels, start with the last gate's pack set and increasing cost as tuning, not a new science type. Establish a safe configurable range from measured prototype load and playable selection, not draw order.

### One plan for preview, placement and repair

Use an ordinary source item plus an elevation shortcut. Keep each player's start, heading, selected level and explicit rise/fall requests separate. Compute straight runs, corners and intermediate anchors between chosen points, rather than automatically searching other heights. Preview geometry, invalid contacts and the complete material delta (including nearby auto-pipes) before confirmation. Use native rotation/flip gestures and a non-text highlight; put amounts and refusal reasons in UI. Cancel restores ordinary placement. At an overlap use the selected level to highlight and target just that route; normal ground interaction stays available outside the tool. Test actual input, not simulated event calls alone.

Maintain an index by surface, tile and level of occupied and planned cells, with separate ground footings and endpoints. Test force permissions before joining. A span owns its interior, not a second copy of each endpoint. Count the span limit between anchor tile centres; start testing at ten tiles, the same for every tier and height. Reserve a ramp's two adjacent levels along its three tiles conservatively; leave lower levels clear except required feet. A splitter ramp reserves the straight side only at its own level. Separate same-tile tower members share ground clearance, not material, cargo or lifecycle. Revalidate affected cells, ports and unlocks on confirmation and revival. Refuse stale conflicts before charging or disconnecting neighbours.

**Worked crossing.** At level-two research use a basic belt eastbound along y=0. Existing iron and water run north through x=9 at ground and level 1 respectively. Keep their anchors outside the new ramp footprints.

| x inclusive | Levels | Function |
| --- | --- | --- |
| 0-2 | 0 to 1 | Receive only from the west ground belt |
| 3-5 | 1 to 2 | Chain directly; high end anchors the span |
| 6-13 | 2 | Eight flat tiles, no contact at x=9 below |
| 14-16 | 2 to 1 | Receive from the span; descend east |
| 17-19 | 1 to 0 | Discharge only to the east ground belt |

Using the same endpoints and available research, compare after warm-up against the same source and sink. These are construction estimates and flow targets, not measurements. Basic belt speed 0.03125 times 480 gives 15 items/s across both lanes (`TransportBeltConnectablePrototype.speed`).

| Alternative | Space and proposed bill | Sustained target |
| --- | --- | --- |
| Ground, if clear | 20 belts; a two-tile offset and return costs 24 belts but still needs a free crossing | 15 items/s |
| Short underground bypass | Ends x=7 and 12, 14 belts plus one underground pair; best if those ends and the tunnel are free | 15 items/s |
| One deck | 20 belts, two ramps and an intermediate support at the trial limit; fails at the occupied water crossing | 15 items/s only with a clear deck |
| Two decks | 20 belts including the slopes, four ramps, no extra supports between ramp anchors; clears both lines | 15 items/s |

Also run the pipe equivalent against a ground control with identical ports, pumps, demand and reach. Compare delivered volume over time and stored volume, not a nominal belt-like pipe rate. Measure latency and throughput separately for every layout. The expensive route earns its place when a longer congested strip also blocks underground endpoints or a tunnel, not by delivering more per second.

### Build and refund actual parts

Treat each installed structural part and transport position as a distinct paid component. Count one universal support per deck member, one universal ramp per incline, one source belt or pipe per carried tile including slopes, and the original splitter in place of its body tiles. Count the inclined splitter branch once. No other charge for shared endpoints. Derive the bill from unique positions and roles, not per-edge sums. Retain material identity and quality through reuse and refunds.

`LuaEntityPrototype.items_to_place_this` says bots choose the first option; a list is not a multi-item bill. Try separate single-cost ghosts for structure and carrier, with inert paid parts until both ends and the intervening run are complete. If co-located ghosts conflict, test separate construction proxies bound to the same plan. Both must survive either build order, partial cancellation, blueprint rotation/flip and reload without free flow, double charges or stray helpers. On replacement, reuse matching paid parts, refund only displaced ones, request only deficits. Never fund a reconnection from an unrelated player's inventory. Preserve explicit demolition intent across robot order and reload; a later deliberate rebuild can supersede it.

### Separate topology from simulation

Persist endpoints, direction, material, height, planned edges, paid state, demolition marks and necessary entity references. For belts follow explicit directed edges; reconnect only an original straight continuation after isolated support removal. For pipes search bounded cardinal rays on edits, stopping at occupied cells. Reconcile incident neighbours, not a whole surface. Use endpoint compatibility and the closest endpoint's material for each interior tile. Break exact ties toward west or north. For seven intervening tiles this gives four to the west and three to the east regardless of robot order. Recompute the final bill on transformed placement. Reject conflicting fluids before linking. Never form a bypass through an unfinished support.

- **Belts:** try native underground runs with isolated endpoints and linked belt pairs for transitions. Compare against native straight, turn, side-load and splitter controls. Native links can displace an existing link: verify both ports are free before binding. If adjacency bleeds between decks or transit is shortened, test physically isolated native lanes with distance-matched runs and explicit endpoint links. Require visible cargo, exact lane destinations, native backpressure, live circuits and editable splitter state even with isolated carriers. A single-branch ramp attaches one incline to one splitter port; the other side stays level. Reverse geometry merges, not a second splitter operation.
- **Pipes:** try height-qualified source connection categories and native fluid boxes with explicit ground ports only on ramps. Underground ports allow one category; a shared catch-all category or a premature underground connection can bypass compatibility and payment. Test explicit linked fluid boxes with stable port IDs instead where needed, retaining source volume per position, temperature, filters and pipeline reach. Do not let a link create free pumping or a shortcut between incompatible networks.
- **Ownership:** native lines or fluid boxes own in-flight contents, including during stalls. Downstream space or fluid demand resumes native movement. Rendering and plan records never own a second payload. Before unlinking, account for every affected line and fluid network; preserve contents in surviving capacity or return actual items via the mining path. If a safe edit cannot complete, leave the live route intact and require draining or space before retry. Prove robot deconstruction can obey this before relying on it. Track actual inventory, spills, remaining lines and fluid totals in tests, not just deliveries.

Use filtered placement, revive, removal, rotation and change events. Recompute only affected spans and active previews; batch dirty work and unregister when empty. Let the engine animate where possible. Refresh only moving visuals that require it, never visit every idle span per tick. Cold load must preserve pending builds and live transport without re-inserting cargo or rebuilding topology in `on_load`. Persist incomplete work and validate stale references on relevant events.

## Risks / Trade-offs

- Overlap may render correctly but still leak to a ground inserter, pipe or splitter. Test all three heights together in both editions, including the second placement order and a rejected edit.
- A native planner gesture, ghost, collision or transport candidate may fail. Test alternatives against identical observable checks. Stop for review before dependent work if none pass; do not silently substitute teleportation, free spans or a scripted tick simulation.
- Changing a startup setting or removing a provider can invalidate paid pieces before runtime recovery. Keep stable identities for recoverable pieces where possible. Test a populated copy before supporting changes; never promise recovery from an absent third-party item without evidence.

## Migration Plan

First installation has no legacy elevated routes. Initialize existing forces from actual research, preserving ground saves. Before disabling a used provider or lowering limits, document backup, drain and dismantling steps; test reconfiguration and report unsupported cases. Roll back with the pre-change save, original mod set and matching settings, not by removing a carrier from a live factory.
