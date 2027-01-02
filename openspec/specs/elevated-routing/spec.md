# elevated-routing Specification

## Purpose

Let players plan, inspect and edit independent routes through the same factory footprint without disturbing other heights.

## Requirements

### Requirement: Player-directed route planning
The planner SHALL start from an ordinary eligible transport item via a shortcut, preview the path, corners, supports, collisions and bill, and insert ramps only on explicit height input. Players SHALL be able to place individual supports and cancel without changing the world.

#### Scenario: An occupied deck needs a deliberate climb
- **WHEN** a player draws across an occupied deck
- **THEN** the preview marks the obstruction without climbing or spending items
- **AND** an explicit rise before it previews a ramp and keeps the new height until another command

#### Scenario: Turn and cancel
- **WHEN** a player previews a bend through a manually placed anchor and cancels
- **THEN** the preview shows the corner and only the additional materials before cancellation
- **AND** normal placement resumes with the anchor and inventory unchanged

### Requirement: One shared span limit
The planner SHALL enforce one startup-configurable maximum horizontal anchor spacing across all tiers, transport types and heights. It SHALL add intermediate supports on long runs or flag an unbuildable route if no legal support fits.

#### Scenario: Boundary and longer route
- **WHEN** a belt and a pipe are planned at different heights first at the configured limit and then one tile beyond it
- **THEN** both accept the exact limit without an extra support and neither permits the longer unsupported run

### Requirement: Adjacent-level inclines
Each belt or pipe ramp SHALL span 1x3 tiles, connect exactly two adjacent heights in either direction and serve as an anchor. Consecutive ramps SHALL not require an intervening support. Only transition ports SHALL connect different heights or reach the ground network.

#### Scenario: Chain to level three
- **WHEN** a belt or pipe climbs from ground to level 3 on three consecutive ramps and descends the same way
- **THEN** each slope sequence occupies nine longitudinal tiles and no intermediate ground connection appears

#### Scenario: Elevated incline clears lower routes
- **WHEN** a level 2 to 3 ramp passes over a ground belt and a level 1 pipe with the required footings clear
- **THEN** both lower routes remain operational and independent

### Requirement: Exclusive route space
Every span SHALL reserve its full path on its own level. Independent same-level crossings or overlaps SHALL be refused for any pairing of belts and pipes, including contacts with reserved ramp space. Compatible joins at intended ports SHALL remain possible.

#### Scenario: Reject crossing between supports
- **WHEN** a belt or pipe would cross another span on the same level away from a port, by drawing, rotating or pasting
- **THEN** the conflicting operation is refused without charging for it, breaking the occupied route or changing its cargo

#### Scenario: Use the same footprint on three levels
- **WHEN** a ground iron belt, level 1 water pipe and level 2 circuit belt cross the same tile
- **THEN** all three carry their own contents without exchange, including when built in reverse order

### Requirement: Open and independently editable towers
Each support SHALL occupy a 1x1 footing and one deck. Supports on different decks SHALL share the footing as independently paid and removable members. Unused intermediate heights SHALL allow pass-through. Players SHALL be able to identify, select and edit the intended height even with Alt off.

#### Scenario: Tower through a running belt
- **WHEN** a player adds a level 3 support above a level 1 span with a free footing
- **THEN** the lower belt keeps moving without joining the tower or needing an additional support
- **AND** an unrelated ground building occupying the required footing would instead prevent placement

#### Scenario: Target one member
- **WHEN** a player selects and removes the middle member of a tower with a belt and pipe on the surviving decks
- **THEN** the selected member alone is highlighted before removal and the other members retain their connections and contents

#### Scenario: Read a moving crossing
- **WHEN** a player views an idle and then a loaded crossing at normal zoom with Alt off
- **THEN** hardware and visible moving cargo distinguish heights, belt direction, branches and inclines without world text
