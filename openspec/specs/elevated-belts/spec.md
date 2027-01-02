# elevated-belts Specification

## Purpose

Carry items on directed routes that behave like their ground counterparts, including at a split between heights.

## Requirements

### Requirement: Explicit directed spans
Belts SHALL connect only along player-drawn paths, with direction taken from the path. Same-height supports SHALL automatically form straight, corner and side-loading junctions from attached spans. Proximity alone SHALL NOT create an edge.

#### Scenario: An aligned neighbour is not a branch
- **WHEN** another compatible support is placed in range beside a moving belt
- **THEN** the belt neither changes shape nor feeds it until the player draws a connection

#### Scenario: Remove an intermediate support
- **WHEN** a single inline support is removed from an otherwise valid straight run within the span limit
- **THEN** the original directed continuation reconnects subject to construction and clearance rules
- **AND** no new connection is inferred around a corner, across an excessive gap or to a different nearby route

### Requirement: Source belt behavior
Each section SHALL preserve the source belt's speed and two independent lanes through spans, corners and ramps. Same-height contacts SHALL match ordinary side-loading and mixed-speed transfer. Other heights SHALL neither feed nor extract items through incidental proximity.

#### Scenario: Follow both lanes
- **WHEN** different items enter opposite lanes of a full belt that climbs, turns and descends
- **THEN** each exits on the same lane as on an equivalent ground route and sustained throughput matches the source tier after warm-up

#### Scenario: Side-load a slower segment
- **WHEN** a faster branch side-loads an occupied slower belt
- **THEN** arrivals use the ground-equivalent receiving lane and back up at its capacity without overtaking or changing the other lane

#### Scenario: Block, reload and resume
- **WHEN** the sink stops with items in transit, the save is cold-loaded and the sink reopens
- **THEN** upstream traffic backs up and resumes without intervention, with each supplied item delivered or still present exactly once
- **AND** an overlapping ground belt and nearby inserters do not receive unintended cargo

### Requirement: Elevated splitter parity
Elevated splitters SHALL preserve the original two inputs and two outputs, balancing, lane behavior, speed, priorities, filters, circuit connections and blocked-output behavior.

#### Scenario: Compare a loaded pair
- **WHEN** equal tier ground and elevated splitters receive the same two saturated inputs with no priorities, then one output stalls and reopens
- **THEN** their lane distributions, sustained rates and recovery agree under the same demand

#### Scenario: Control a branch
- **WHEN** a player sets input and output priorities, filters one output, connects a circuit and reloads with traffic moving
- **THEN** the wiring, selection and resulting behavior match the same configuration on the original splitter, including when a filtered destination fills

### Requirement: Single-branch splitter ramp
A splitter ramp SHALL move exactly one branch up or down one adjacent level while its sibling stays level. Players SHALL be able to flip the inclined side, rotate the assembly and use the reverse geometry to merge one changing-height input with a level input. Splitter behavior SHALL apply once to the whole assembly.

#### Scenario: Choose a branch material
- **WHEN** several belts match a modded splitter's speed and the player requests an incline
- **THEN** the planner requires a material choice before confirmation, remembers it only for that planning session and charges three of the chosen belts
- **AND** an unambiguous match needs no material picker

#### Scenario: Reverse the branch
- **WHEN** the player changes the planner switch from Split to Merge
- **THEN** the other height becomes the source of the inclined input and the common deck stays fixed, with rotation and flip still controlling heading and side

#### Scenario: Split off a bus
- **WHEN** a level 2 splitter directs filtered items to an inclined output toward level 3 or level 1
- **THEN** only that output changes height, the other stays on level 2 and flipping exchanges the physical sides without changing the intended filter behavior

#### Scenario: Merge onto a bus
- **WHEN** an ascending or descending input meets a same-level input in merge geometry
- **THEN** both outputs stay on the common level and the configured input priority applies under contention

#### Scenario: Obstruct only the incline
- **WHEN** rotation would place the inclined branch through an occupied span
- **THEN** the whole edit is rejected without disconnecting the level branch or changing the splitter settings
