# elevation-research Specification

## Purpose

Give each force access to higher routes through research without granting new transport tiers.

## Requirements

### Requirement: Configurable sequential elevations
A startup setting SHALL provide three levels above ground by default. Each enabled level SHALL have its own sequential research for all eligible belts, pipes, splitters and transitions. Access SHALL be per force, separate from the source tier, and require the highest level touched by a piece.

#### Scenario: Locked upper port
- **WHEN** a force has researched level 1 only and tries to build a splitter ramp from level 1 to 2 by hand or by blueprint
- **THEN** the entire splitter ramp is rejected without charging items, leaving ghosts or reserving space, even if another force has researched level 2
- **AND** the player sees the missing research and can try again after unlocking it; research alone does not build the rejected ramp
- **AND** ordinary ground placement, existing level 1 routes and unrelated unlocked pieces in the same blueprint remain available

#### Scenario: Change the enabled count
- **WHEN** a new game uses a supported count other than three
- **THEN** exactly that many levels have research in order, and neither placement nor research offers a disabled level

#### Scenario: Height is not a belt upgrade
- **WHEN** a force unlocks a new height
- **THEN** it can use its existing eligible transport tiers there, including discovered ones, without gaining recipes or materials for a locked tier

### Requirement: Base game science gates
Without Space Age the first, second and third elevation technologies SHALL require chemical, production and utility science respectively, retaining earlier packs. The third SHALL require automation, logistic, chemical, production and utility science, not military or space science.

#### Scenario: Build before launching a rocket
- **WHEN** a base-game force progresses through chemical, then production, then utility science and completes each available elevation research
- **THEN** each stage permits exactly one additional default elevation and all three are reachable without military science or a rocket launch

### Requirement: Space Age science gates
With Space Age the first, second and third elevation technologies SHALL be gated by chemical science, space science and electromagnetic science respectively, in addition to earlier elevation research.

#### Scenario: Reach the upper deck through Fulgora science
- **WHEN** a Space Age force completes the first research at chemical science and the second with space science
- **THEN** the first two levels are usable without the base game's production and utility elevation gates
- **AND** the third requires completing its own research with electromagnetic science; space science alone is insufficient

### Requirement: Heated platforms require cryogenic science
Only Space Age SHALL offer Heated Platforms research. It SHALL require first elevation research and consume cryogenic science packs to unlock the heated support and heated ramp recipes for that force. Both the heated unlock and the usual height permissions SHALL apply to placement. Ordinary recipes and height gates SHALL remain unchanged.

#### Scenario: Discovery is not research
- **WHEN** a force has unlocked cryogenic science production but has supplied no cryogenic packs to its labs
- **THEN** neither heated recipe is unlocked and a locked heated assembly is rejected under the same rules as a locked elevation
- **WHEN** that force completes Heated Platforms research
- **THEN** both heated recipes are available, but no extra deck, transport tier or other force receives an unlock
