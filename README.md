# Overelevation

A Factorio 2.1 mod about building **up**. The goal is to carry belts and pipes more than one level above ground, so a busy crossing can use the space over a factory instead of forcing another detour.

Imagine a belt feeding assemblers at ground level, a water pipe crossing above it, and a second belt carrying circuits over both. Each route should keep working when you change one of the others.

**Status:** The development package loads, but it does not add any buildable pieces yet. The height limit, construction controls and progression are still open. Transportation Galore is not required.

## Build and test

From the repository root, with Python 3.10+ and no third-party packages:

```sh
python3 tools/build.py
python3 tools/smoke.py --engine /path/to/factorio
```

The build writes `overelevation_<version>.zip` and prints its SHA-256. Only the files in [overelevation/](overelevation/) and the [MIT license](LICENSE) ship. For manual testing, put the ZIP in an isolated profile’s `mods` directory and enable Overelevation.

The smoke test needs the Factorio **2.1.25** Linux installation directory containing `bin/x64/factorio` and `data/` with Space Age content. Omit `--engine` to use `~/.local/share/factorio-engines/2.1.25/headless`. It builds a private ZIP, creates a map and reloads it in another process for each of the base game and Space Age. A test-only companion checks the active mod version and expansion set. The test prints the temporary log paths.

## Development

[OpenSpec configuration](openspec/config.yaml) describes how to evaluate a proposed route. [AGENTS.md](AGENTS.md) covers the development workflow and verification. Use `openspec list --json` from this checkout to see active changes.
