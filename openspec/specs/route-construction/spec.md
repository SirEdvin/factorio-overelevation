# route-construction Specification

## Purpose

Make elevated construction payable with ordinary logistics items and recoverable when supplies or build orders change.

## Requirements

### Requirement: Shared structural items and actual transport costs
Construction SHALL use shared supports and ramps plus the original transport items. Choosing heated hardware SHALL substitute separately crafted heated supports and heated ramps for their ordinary counterparts, without a heat pipe charge per tile. Each carried belt or pipe tile, including inclines, SHALL cost its source item exactly once. The preview SHALL show every component due and credit reused parts.

#### Scenario: Charge an entire route
- **WHEN** a player confirms a route with two new supports and an incline
- **THEN** the bill contains two supports, one ramp and the source material for the route including the three slope tiles
- **AND** extending from a paid endpoint does not charge it again

#### Scenario: Install a branch on a stacked deck
- **WHEN** a player constructs a splitter ramp above an existing tower member
- **THEN** the new structure, original splitter and inclined branch materials are charged once, without a tier-specific elevated recipe or a charge for the lower member

#### Scenario: Build and recover a heated route
- **WHEN** a player plans a heated route needing two new supports and one ramp
- **THEN** the bill includes two heated supports, one heated ramp and the same transport items as the ordinary route
- **AND** a rotated or flipped blueprint, partial robot delivery and reload retain the chosen variant; an ordinary part cannot fulfill a heated ghost
- **AND** dismantling the drained route returns the installed variants once, not their recipe ingredients

### Requirement: Independent component fulfillment
Manual construction SHALL consume available materials and leave ghosts for deficits. Robots and players SHALL be able to supply carrier and structure in either order. An incomplete connection SHALL not pass cargo and SHALL activate automatically once complete and valid.

#### Scenario: Carriers arrive first
- **WHEN** robots install the transport before the structure, the game reloads and the last structural item arrives
- **THEN** no cargo crossed the unfinished connection and it starts without a rebuild or repeat charge

#### Scenario: Structure arrives first
- **WHEN** a player has all structural items but only some required belts or pipes
- **THEN** only unpaid parts remain requested and completing one span enables that span without waiting for unrelated work

#### Scenario: Stale delivery
- **WHEN** a ghost is cancelled or its intended connection becomes obstructed before fulfillment
- **THEN** late delivery cannot activate an invalid span, lose a paid item, overwrite a neighbour or duplicate a refund

### Requirement: Reproducible blueprints
Blueprints SHALL preserve levels, source materials, explicit paths, supports, ramp endpoints, splitter settings and wiring. Rotation and flipping SHALL transform ports, directions and branch sides consistently, with automatic pipe joins evaluated at the destination.

#### Scenario: Build a mirrored crossing
- **WHEN** a player rotates and flips a blueprint containing stacked routes, a wired priority splitter ramp and mixed-material pipes on clear terrain
- **THEN** the transformed connections, priority side, filter, circuit and material bill match an equivalent manual build at the destination
- **AND** robot order does not change the completed layout

#### Scenario: Paste over completed work
- **WHEN** the same aligned blueprint is applied twice without other changes
- **THEN** existing parts are not charged twice and no duplicate connections or outstanding requests appear

### Requirement: Safe edits and demolition
An edit SHALL reuse still-required paid parts, return displaced parts once and request only missing materials. A deliberate demolition SHALL not trigger automatic rebuilding of marked work. Removal SHALL preserve cargo through safe transfer or recovery, or refuse the unsafe edit without loss.

#### Scenario: Remove a route in arbitrary order
- **WHEN** robots remove marked spans and supports in different orders, including across a save and reload
- **THEN** no removed section is re-requested, no unpaid ghost yields items and all paid components are accounted for once
- **AND** unmarked neighbouring decks keep operating

#### Scenario: Attempt a loaded edit
- **WHEN** the selected span contains cargo with no safe destination or recovery path
- **THEN** the player can identify why removal cannot complete and the contents remain available to drain before retry
