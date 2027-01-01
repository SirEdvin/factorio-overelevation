# Transport integration

## Purpose

Let compatible modded transport participate without bespoke recipes or dependencies, with clear ways to decline integration.

## ADDED Requirements

### Requirement: Discover ordinary transport sources
Overelevation SHALL automatically offer elevated forms of eligible player-placeable `transport-belt`, `pipe` and `splitter` prototypes visible at discovery, using their actual placing items. It SHALL exclude hidden helpers, its own generated variants and unsupported families. Unsupported or ambiguous candidates SHALL be skipped with a diagnostic rather than breaking unrelated sources.

#### Scenario: An unfamiliar tier
- **WHEN** another mod supplies a conventional belt, pipe and splitter with placing items named differently from their entities before discovery
- **THEN** all three are usable at every unlocked height with the actual items, including the splitter on a single-branch ramp, without per-height craftable variants

#### Scenario: Avoid recursive and unsafe generation
- **WHEN** the installed set includes internal helpers, generated variants, underground belts, pipes to ground, linked belts, lane splitters and a candidate with no usable placing item
- **THEN** none is offered as a new elevated source, the unusable candidate is identified in diagnostics and ordinary supported sources still work

### Requirement: Preserve source characteristics
The elevated form SHALL preserve applicable source speed, animation rate, fluid properties, health, resistances, surface and heating restrictions. Integration SHALL NOT change the ground source's behavior, crafting progression or availability.

#### Scenario: A restricted custom family
- **WHEN** a modded fast belt, matching splitter and restricted high-volume pipe are used on an allowed surface
- **THEN** their relevant performance, physical characteristics and fluid restrictions follow their sources
- **AND** placing an elevated variant on a surface forbidden to its source fails without changing the source or its recipe

### Requirement: Author and player exclusions
A source marked `oe_ignore = true` before discovery or named in the comma-separated startup setting `oe-excluded-prototypes` SHALL be excluded. The startup switch `oe-auto-integrate-mods` SHALL default to enabled. Disabling it SHALL omit third-party sources without excluding base or installed Space Age sources. Explicit exclusions SHALL take precedence over automatic inclusion.

#### Scenario: Author veto
- **WHEN** integration is enabled and a mod marks only its pipe with `oe_ignore = true`
- **THEN** its belt and splitter remain eligible but its pipe has no elevated variant and remains usable on the ground

#### Scenario: Modpack veto
- **WHEN** an exclusion list contains two exact prototype names with surrounding spaces, a duplicate and an unknown name
- **THEN** only the named existing sources are excluded, similarly named tiers remain eligible and startup succeeds

#### Scenario: Disable and re-enable integration
- **WHEN** the same source set is loaded with automatic third-party integration disabled and no explicit exclusions
- **THEN** vanilla transport and installed Space Age turbo transport remain eligible, while third-party variants are unavailable
- **AND** re-enabling integration restores eligible third-party variants but never overrides an author veto
