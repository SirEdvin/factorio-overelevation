"""Create and cold-load isolated maps with the packaged mod and a test companion."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
from zipfile import ZipFile, is_zipfile

from build import INFO, ROOT, build

VERSION = '2.1.25'
EXPANSIONS = ('quality', 'elevated-rails', 'recycler', 'space-age')


def warm(engine, command, case, output, checkpoint):
    settings = case / 'server.json'
    defaults = json.loads((engine / 'data/server-settings.example.json').read_text())
    settings.write_text(json.dumps(defaults | {
        'name': 'Overelevation test', 'auto_pause': False,
        'visibility': {'public': False, 'lan': False},
    }))
    flags = ['--start-server', case / 'factory.zip', '--bind', '127.0.0.1:0',
             '--server-settings', settings]
    with subprocess.Popen(command + flags, cwd=case, stdin=subprocess.PIPE, stdout=output,
                          stderr=subprocess.STDOUT) as server:
        try:
            deadline = time.monotonic() + 120
            while server.poll() is None and not is_zipfile(checkpoint):
                if time.monotonic() >= deadline:
                    raise TimeoutError(f'No checkpoint: see {case / "warm.log"}')
                time.sleep(0.05)
            if server.poll() is None:
                server.stdin.write(b'/quit\n')
                server.stdin.flush()
            return server.wait(timeout=30)
        finally:
            if server.poll() is None:
                server.kill()


def prepare(engine, archive, mode, fixture, fail=False, preset='default'):
    client = fixture in ('occupancy', 'controls', 'placement', 'planning', 'editor', 'branch-ui', 'stamp', 'showcase', 'aquilo-view')
    case = archive.parent / mode
    if preset != 'default':
        case /= preset
    mods = case / 'mods'
    probe = mods / 'overelevation-smoke_0.0.1'
    probe.mkdir(parents=True)
    (case / 'saves').mkdir()
    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    staged = mods / archive.name
    shutil.copy2(archive, staged)
    identity = f"{mode}:{INFO['version']}:{fixture}:{digest}"
    if preset != 'default' and fixture != 'configuration':
        identity += ':' + preset
    (probe / 'case.lua').write_text(
        f"return {{mode='{mode}', version='{INFO['version']}', id='{identity}', "
        f"fail={json.dumps(fail)}, client={json.dumps(client)}, preset='{preset}'}}\n")
    shutil.copy2(ROOT / 'tests/control.lua', probe)
    scenario = {'showcase': 'crossing', 'aquilo-view': 'aquilo'}.get(fixture, fixture)
    shutil.copy2(ROOT / 'tests' / f'{scenario}.lua', probe / 'fixture.lua')
    for stage in ('settings-final-fixes', 'data', 'data-updates', 'data-final-fixes'):
        provider = {'branch-ui': 'branches', 'stamp': 'waterworks'}.get(fixture, fixture)
        source = ROOT / 'tests' / f'{provider}-{stage}.lua'
        if source.exists():
            shutil.copy2(source, probe / f'{stage}.lua')
    (probe / 'info.json').write_text(json.dumps({
        'name': 'overelevation-smoke', 'version': '0.0.1', 'title': 'Overelevation tests',
        'author': INFO['author'], 'factorio_version': INFO['factorio_version'],
        'dependencies': ['base', 'overelevation', '? space-age'],
    }))
    enabled = ['base', 'overelevation', 'overelevation-smoke']
    if fixture == 'configuration' and preset != 'removed':
        provider = mods / 'test-pipes_0.0.1'
        provider.mkdir()
        (provider / 'info.json').write_text(json.dumps({
            'name': 'test-pipes', 'version': '0.0.1', 'title': 'Test pipe provider',
            'author': INFO['author'], 'factorio_version': INFO['factorio_version'],
            'dependencies': ['base'],
        }))
        shutil.copy2(ROOT / 'tests/waterworks-data.lua', provider / 'data.lua')
        enabled.append('test-pipes')
    listing = [{'name': name, 'enabled': name in enabled or mode == 'space-age'}
               for name in (*enabled, *EXPANSIONS)]
    (mods / 'mod-list.json').write_text(json.dumps({'mods': listing}))
    config = case / 'config.ini'
    config.write_text(f'[path]\nread-data={engine / "data"}\nwrite-data={case}\n')
    command = [engine / 'bin/x64/factorio', '--config', config, '--mod-directory', mods]
    return case, command, identity, listing, client


def smoke(engine, archive, mode, fixture, fail=False, preset='default', previous=None):
    case, command, identity, listing, client = prepare(engine, archive, mode, fixture, fail, preset)
    mods = case / 'mods'
    staged = mods / archive.name
    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    save = case / 'factory.zip'
    checkpoint = case / 'saves/checkpoint.zip'
    phases = {'create': ['--create', save, '--map-gen-seed', '1']}
    # Install into an existing vanilla save. The companion first initializes
    # on the warm server, not during creation of the unmodded map.
    install = fixture == 'research' and preset == 'default'
    if client:
        phases['client'] = ['--load-game', save, '--window-size', '1280x720', '--disable-audio']
    else:
        if fixture == 'configuration' and preset != 'default':
            # Never migrate the only copy, or reuse a previous migration's settings.
            shutil.copy2(case.parent / 'saves/checkpoint.zip', checkpoint)
            phases.clear()
        else:
            phases['warm'] = None
        phases['reload'] = ['--test-save', checkpoint, '--test-arg', identity, '--test-ticks', '36000']
    if previous:
        legacy = mods / previous.name
        old_digest = hashlib.sha256(previous.read_bytes()).hexdigest()
        print('Upgrade input:', previous, old_digest, flush=True)
        staged.unlink()
        shutil.copy2(previous, legacy)
        companion = mods / 'overelevation-smoke_0.0.1/case.lua'
        current_case = companion.read_text()
        companion.write_text(current_case.replace(f"version='{INFO['version']}'", "version='0.1.2'"))
    for phase, flags in phases.items():
        if previous and phase == 'reload':
            legacy.unlink()
            shutil.copy2(archive, staged)
            companion.write_text(current_case)
        if install and phase == 'create':
            vanilla = [dict(row, enabled=False) if row['name'] in ('overelevation', 'overelevation-smoke')
                       else row for row in listing]
            (mods / 'mod-list.json').write_text(json.dumps({'mods': vanilla}))
        elif install and phase == 'warm':
            (mods / 'mod-list.json').write_text(json.dumps({'mods': listing}))
        if previous and phase != 'reload':
            if hashlib.sha256(legacy.read_bytes()).hexdigest() != old_digest:
                raise RuntimeError('Upgrade input changed')
        elif hashlib.sha256(staged.read_bytes()).hexdigest() != digest:
            raise RuntimeError(f'Player ZIP changed: {staged}')
        log = case / f'{phase}.log'
        with log.open('wb') as output:
            if phase == 'warm':
                code = warm(engine, command, case, output, checkpoint)
            else:
                timeout = 480 if phase == 'client' else 120
                code = subprocess.run(command + flags, cwd=case, stdout=output,
                                      stderr=subprocess.STDOUT, timeout=timeout).returncode
        text = log.read_text(errors='replace')
        markers = ['Goodbye', f'OVERELEVATION_{phase.upper()}_OK {identity} tick=']
        if install and phase == 'create':
            markers = ['Goodbye']
            if not is_zipfile(save) or 'Loading mod overelevation' in text or 'OVERELEVATION_' in text:
                raise RuntimeError(f'Expected a vanilla map before installation: {log}')
        elif install and phase == 'warm':
            markers.append(f'OVERELEVATION_CREATE_OK {identity} tick=')
        if phase == 'reload':
            markers.append('Test passed at tick')
            if fixture == 'configuration':
                markers.append(f'OE_RESUME {preset} sent=')
        if code or any(text.count(marker) != 1 for marker in markers):
            raise RuntimeError(f'{mode} {phase} exit={code}: see {log}\n{text[-1200:]}')
        print(mode, phase, 'OK', log, flush=True)


def metered_copy(archive):
    """Keep test hooks out of the player build and label the distinct hash."""
    target = archive.parent / 'diagnostic' / archive.name
    target.parent.mkdir()
    entry = f'{archive.stem}/control.lua'
    hooks = (ROOT / 'tests/work-meter.lua').read_bytes()
    with ZipFile(archive) as source, ZipFile(target, 'w') as dest:
        for name in source.namelist():
            data = source.read(name)
            dest.writestr(name, data + b'\n' + hooks if name == entry else data)
    with ZipFile(archive) as source, ZipFile(target) as copy:
        assert copy.namelist() == source.namelist()
        assert [n for n in source.namelist() if copy.read(n) != source.read(n)] == [entry]
    print('Diagnostic only:', target, hashlib.sha256(target.read_bytes()).hexdigest(), flush=True)
    return target


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--engine', type=Path, help='Factorio installation containing bin/ and data/',
                        default=Path.home() / '.local/share/factorio-engines' / VERSION / 'headless')
    fixtures = ['startup', 'occupancy', 'belts', 'splitters', 'pipes', 'robots', 'controls',
                'heating', 'freezing', 'platforms', 'aquilo', 'aquilo-view', 'heated-build', 'cold-upgrade',
                'catalogue', 'research', 'placement', 'blueprint', 'routing', 'fulfillment',
                'removal', 'directed', 'caps', 'editor', 'junctions', 'branches', 'branch-ui',
                'waterworks', 'pressure', 'stamp', 'locality', 'configuration', 'crossing', 'showcase']
    parser.add_argument('--fixture', choices=fixtures, default='startup')
    parser.add_argument('--mode', choices=['base', 'space-age'], help='Run one edition only')
    parser.add_argument('--fail', action='store_true', help='Deliberately fail the cold assertion')
    parser.add_argument('--previous', type=Path, help='0.1.2 player ZIP for cold-upgrade only')
    args = parser.parse_args()
    if args.fixture == 'cold-upgrade':
        if not args.previous or args.previous.name != 'overelevation_0.1.2.zip' or args.mode == 'base':
            parser.error('cold-upgrade requires --previous /path/to/overelevation_0.1.2.zip and Space Age')
        args.mode = 'space-age'
    elif args.previous:
        parser.error('--previous is only for cold-upgrade')
    engine = args.engine.resolve()
    banner = subprocess.check_output([engine / 'bin/x64/factorio', '--version'], text=True)
    if not banner.startswith(f'Version: {VERSION} '):
        raise SystemExit(f'Expected Factorio {VERSION}, got {banner}')
    print(banner.splitlines()[0])
    archive = build(Path(tempfile.mkdtemp(prefix='overelevation-')).resolve())
    presets = ['default']
    if args.fixture == 'catalogue':
        presets += ['off', 'excluded', 'combined', 'on']
    elif args.fixture == 'research':
        presets += ['one', 'two']
    elif args.fixture == 'routing':
        presets += ['short']
    elif args.fixture == 'locality':
        diagnostic = metered_copy(archive)
        presets += ['meter']
    elif args.fixture == 'configuration':
        presets += ['short', 'low', 'off', 'removed']
    for mode in ([args.mode] if args.mode else ['base', 'space-age']):
        for preset in presets:
            smoke(engine, diagnostic if preset == 'meter' else archive, mode, args.fixture, args.fail, preset, args.previous)


if __name__ == '__main__':
    main()
