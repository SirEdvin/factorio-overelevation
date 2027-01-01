"""Create and cold-load isolated maps with the packaged mod and a test companion."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

from build import INFO, ROOT, build

VERSION = '2.1.25'
EXPANSIONS = ('quality', 'elevated-rails', 'recycler', 'space-age')


def smoke(engine, archive, mode):
    case = archive.parent / mode
    mods = case / 'mods'
    probe = mods / 'overelevation-smoke_0.0.1'
    probe.mkdir(parents=True)
    shutil.copy2(archive, mods)
    shutil.copy2(ROOT / 'tests/startup.lua', probe / 'control.lua')
    (probe / 'info.json').write_text(json.dumps({
        'name': 'overelevation-smoke', 'version': '0.0.1', 'title': 'Startup test',
        'author': INFO['author'], 'factorio_version': INFO['factorio_version'],
        'dependencies': ['base', 'overelevation'],
    }))
    enabled = ['base', 'overelevation', 'overelevation-smoke']
    listing = [{'name': name, 'enabled': name in enabled or mode == 'space-age'}
               for name in (*enabled, *EXPANSIONS)]
    (mods / 'mod-list.json').write_text(json.dumps({'mods': listing}))
    config = case / 'config.ini'
    config.write_text(f'[path]\nread-data={engine / "data"}\nwrite-data={case}\n')
    command = [engine / 'bin/x64/factorio', '--config', config, '--mod-directory', mods]
    save = case / 'factory.zip'
    arg = f"{mode}:{INFO['version']}"
    phases = {
        'create': ['--create', save, '--map-gen-seed', '1'],
        'reload': ['--test-save', save, '--test-arg', arg, '--test-ticks', '60'],
    }
    for phase, flags in phases.items():
        log = case / f'{phase}.log'
        with log.open('wb') as output:
            result = subprocess.run(command + flags, cwd=case, stdout=output,
                                    stderr=subprocess.STDOUT, timeout=120)
        text = log.read_text(errors='replace')
        markers = ['Goodbye']
        if phase == 'reload':
            markers += [f'OVERELEVATION_STARTUP_OK {arg}', 'Test passed at tick']
        if result.returncode or any(text.count(marker) != 1 for marker in markers):
            raise RuntimeError(f'{mode} {phase} exit={result.returncode}: see {log}\n{text[-1200:]}')
        print(mode, phase, 'OK', log, flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--engine', type=Path, help='Factorio installation containing bin/ and data/',
                        default=Path.home() / '.local/share/factorio-engines' / VERSION / 'headless')
    engine = parser.parse_args().engine.resolve()
    banner = subprocess.check_output([engine / 'bin/x64/factorio', '--version'], text=True)
    if not banner.startswith(f'Version: {VERSION} '):
        raise SystemExit(f'Expected Factorio {VERSION}, got {banner}')
    print(banner.splitlines()[0])
    archive = build(Path(tempfile.mkdtemp(prefix='overelevation-')).resolve())
    for mode in ('base', 'space-age'):
        smoke(engine, archive, mode)


if __name__ == '__main__':
    main()
