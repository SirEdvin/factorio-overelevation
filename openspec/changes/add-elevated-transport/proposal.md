# Proposal

## Why

An iron belt feeds assemblers on the floor, a water line crosses above it, and a new circuit belt must pass through the same narrow corridor. A ground detour wins when the aisle is free, an underground pair wins a short crossing with room for both ends, and one deck suffices until it too is occupied; a second deck lets the player trade ramp space at the edges for an independent route through the middle.

## What Changes

- Let players choose when to climb or descend while a planner previews the route, bill, corners and supports. Give belts and pipes the same one-level ramps, stackable open towers and clearance rules.
- Build with ordinary transport items plus shared supports and ramps. Allow partial construction by hand and by robot without passing cargo through gaps.
- In Space Age, spend cryogenic science to unlock separately craftable heated supports and heated ramps. On Aquilo, connect a heat pipe to supply a raised line without running a parallel ground heating line through the crossing. Heat follows the connected heated route, not every deck on a tower.
- Draw belt connections explicitly. Preserve lanes, side-loading and mixed speeds; split or merge traffic on a deck or change the height of just one splitter branch.
- Connect compatible pipe supports automatically, including material-aware reconnection after edits. Keep fluids isolated across heights.
- Unlock three elevations by default through separate research in base and Space Age. Make height count and span limit startup choices. Discover compatible modded belts, pipes and splitters with author and player opt-outs.
- Exclude automatic height selection, arbitrary per-port splitter heights, vertical elevators, new transport tiers and imitation of arbitrary third-party scripts. No dependency on Elevated Rails, Elevated Pipes or Transportation Galore.

## Capabilities

### New Capabilities

- `elevated-routing`: Route planning, ramp geometry, support spacing, clearance and selection at overlaps.
- `route-construction`: Standard and heated hardware, material ownership, ghosts, robot builds, blueprints, removal and refunds.
- `elevated-belts`: Directed belt spans, lane behavior, splitters and single-branch splitter ramps.
- `elevated-pipes`: Automatic fluid connections, mixed materials, isolation and reconnection.
- `elevation-research`: Configured heights, edition-specific research, the cryogenic unlock and independent tier access.
- `transport-integration`: Eligible source prototypes, inherited properties, route-specific heating and opt-outs.

### Modified Capabilities

## Impact

The current package has a manifest and startup checks, not transport gameplay. Implementation adds prototypes, settings, controls, runtime state, locale and original assets under `overelevation/`, plus external test fixtures, editable art and a documented factory layout. Existing ground logistics remain usable without the planner.

Factorio 2.1.25 documents linked belts, fluid connection categories and construction ghosts. These do not establish that stacked junctions isolate cargo, that robots can assemble the complete bill or that players can target a lower deck. Require engine and client evidence before choosing the transport implementation. Test the packaged mod in both editions.
