# elevated-pipes Specification

## Purpose

Connect nearby elevated pipe supports automatically while respecting source pipe compatibility, paid materials and fluid isolation.

## Requirements

### Requirement: Automatic cardinal connections
Each pipe support SHALL seek the nearest reachable compatible port in each of four cardinal directions on its own level, within the shared span limit. The preview SHALL include all resulting connections and material costs. No separate drawing gesture SHALL be required for those joins.

#### Scenario: Insert a four-way support
- **WHEN** a player previews and then places a support with compatible neighbours north, east, south and west
- **THEN** all four clear joins and their total cost appear in the preview and construction uses available items, leaving ghosts for missing parts
- **AND** a nearer support is not bypassed for a more distant one on the same ray

#### Scenario: A span is not a port
- **WHEN** a potential join would cross another span on the same level, exceed the limit or pass through an incompatible support
- **THEN** that join is not made or charged and the existing route remains intact

### Requirement: Source-compatible mixed spans
Pipe endpoints SHALL preserve the source connection restrictions. A compatible mixed span SHALL use each endpoint's material and corresponding properties on its half, assigning any equidistant interior tile to the west or north endpoint independently of placement order.

#### Scenario: Odd and even gaps
- **WHEN** compatible different materials span seven intervening tiles west to east
- **THEN** four use the western material and three the eastern material, even if the eastern support is built first
- **AND** for six intervening tiles each supplies three and a north-south odd gap gives its middle tile to the north

#### Scenario: Restricted material
- **WHEN** two empty source pipes with no compatible ground connection category face each other at the same elevation
- **THEN** no span forms, even though no fluid is present to reveal the conflict

### Requirement: Reconcile isolated support edits
Adding an intermediate support SHALL split an existing compatible span. Removing one outside a demolition order SHALL reconnect the surviving compatible ends automatically when clear and in range, reusing paid material before requesting deficits or returning surplus.

#### Scenario: Remove and rebuild the middle of a run
- **WHEN** the middle support is removed and replacing the two spans with one changes the required mix of materials
- **THEN** the compatible remainder is reused, surplus is returned once and missing materials become ghosts
- **AND** the direct path carries no fluid until complete and resumes automatically after fulfillment

#### Scenario: Gap too long
- **WHEN** both original spans were legal but their combined unsupported distance exceeds the limit
- **THEN** removal leaves disconnected ends with no out-of-range ghost or invisible connection

### Requirement: Bidirectional isolated flow
Complete pipe routes SHALL carry fluid in either direction through ramps, spans and junctions with the source materials' volume, filters and flow restrictions. Different heights SHALL exchange fluid only via intended transitions. New joins SHALL NOT mix incompatible contents or bypass an incomplete section.

#### Scenario: Two levels, two fluids
- **WHEN** water and petroleum gas cross on different decks and a nearby ground pipe passes a support
- **THEN** all three networks stay separate and adding a connection that would mix incompatible fluids fails without changing existing contents

#### Scenario: Stall and cold recovery
- **WHEN** the sink closes, a full route is saved and reloaded, and demand returns
- **THEN** flow resumes without rebuilding and the supplied amount equals delivered plus retained fluid of the same identity, within measured engine precision
- **AND** reversing the supply and demand on an unrestricted drained route permits flow in the opposite direction

#### Scenario: Dismantle one wet crossing
- **WHEN** a player removes one overlapping route after making room to retain its contents
- **THEN** the removed route's fluid is accounted for and the neighbouring network keeps its original fluid and uninterrupted delivery
