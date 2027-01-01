"""Exercise the packaged planner with two real loopback clients on private X displays."""
import argparse
import ctypes as c
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess as sp
import tempfile
import time
from contextlib import ExitStack, contextmanager

from smoke import VERSION, build, prepare

X = c.CDLL('libX11.so.6')
X.XOpenDisplay.restype = c.c_void_p
TEST = c.CDLL('libXtst.so.6')
CTRL, SHIFT, UP, DOWN = 0xffe3, 0xffe1, 0xff52, 0xff54


class Message(c.Structure):
    _fields_ = [('type', c.c_int), ('serial', c.c_ulong), ('send', c.c_int),
                ('display', c.c_void_p), ('window', c.c_ulong), ('msg', c.c_ulong),
                ('format', c.c_int), ('data', c.c_long * 5), ('pad', c.c_long * 18)]


def wait(log, marker, processes, timeout=20):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        text = log.read_text(errors='replace')
        if marker in text:
            print(marker, flush=True)
            return
        if 'Error while running' in text or any(p.poll() is not None for p in processes):
            break
        time.sleep(.15)
    raise RuntimeError(f'Missing {marker} in {log}\n{text[-1100:]}')


def flush(display):
    X.XSync(display, 0)
    time.sleep(.2)


def key(display, *keys):
    for down in (1, 0):
        for sym in keys if down else reversed(keys):
            TEST.XTestFakeKeyEvent(display, X.XKeysymToKeycode(display, sym), down, 0)
        flush(display)


def move(display, y=360):
    TEST.XTestFakeMotionEvent(display, 0, 448, y, 0)
    flush(display)


def click(display, drag=False):
    if drag:
        move(display, 296)
    TEST.XTestFakeButtonEvent(display, 1, 1, 0)
    flush(display)
    if drag:
        move(display, 424)
    TEST.XTestFakeButtonEvent(display, 1, 0, 0)
    flush(display)


@contextmanager
def running(command, path, env=None):
    with path.open('wb') as out, sp.Popen(command, cwd=path.parent, env=env, stdin=sp.PIPE,
                                         stdout=out, stderr=sp.STDOUT) as proc:
        try:
            yield proc
        finally:
            if proc.poll() is None:
                proc.terminate()
            try:
                proc.wait(timeout=10)
            except sp.TimeoutExpired:
                proc.kill()


@contextmanager
def client(folder, engine, address):
    xvfb = sp.Popen(['Xvfb', '-displayfd', '1', '-screen', '0', '1280x720x24', '-nolisten', 'tcp'],
                    stdout=sp.PIPE, text=True)
    try:
        name = ':' + str(int(xvfb.stdout.readline()))
        env = dict(os.environ, DISPLAY=name, LP_NUM_THREADS='2')
        d = c.c_void_p(X.XOpenDisplay(name.encode()))
        assert d
        config = folder / 'config.ini'
        config.write_text(f'[path]\nread-data={engine / "data"}\nwrite-data={folder}\n')
        (folder / 'player-data.json').write_text(json.dumps({'service-username': folder.name}))
        cmd = [engine / 'bin/x64/factorio', '--config', config, '--mod-directory', folder / 'mods',
               '--mp-connect', address, '--window-size', '1280x720', '--disable-audio', '--graphics-quality', 'medium']
        with running(cmd, folder / 'client.log', env) as proc:
            try:
                yield d, proc
            finally:
                windows = sp.check_output(['xwininfo', '-root', '-tree'], env=env, text=True)
                match = re.search(r'(0x[0-9a-f]+) "Factorio', windows)
                if match and proc.poll() is None:
                    w = int(match[1], 16)
                    ev = Message(33, 0, 1, d, w, X.XInternAtom(d, b'WM_PROTOCOLS', 0), 32)
                    ev.data[0] = X.XInternAtom(d, b'WM_DELETE_WINDOW', 0)
                    X.XSendEvent(d, w, 0, 0, c.byref(ev))
                    flush(d)
                    assert proc.wait(timeout=20) == 0
                X.XCloseDisplay(d)
    finally:
        xvfb.terminate()
        xvfb.wait(timeout=10)


def exercise(a, b, expect):
    for d in (a, b):
        move(d)
        key(d, CTRL, ord('j'))
    expect('1>1/1>1 tiles=1,1 clicks=0')
    key(a, CTRL, SHIFT, UP)
    expect('2>2/1>1 tiles=1,1 clicks=0')
    key(a, CTRL, SHIFT, DOWN)
    key(a, CTRL, SHIFT, DOWN)
    expect('oe.ground/1>1 tiles=0,1 clicks=0')
    key(a, CTRL, UP)
    expect('0>1/1>1 tiles=4,1 clicks=0')
    key(a, CTRL, SHIFT, UP)
    time.sleep(.75)
    click(b)
    expect('1>1/- tiles=1,0 clicks=1')
    click(a)
    expect('1>1/- tiles=1,0 clicks=2')
    click(a, drag=True)
    expect('oe.blocked/- tiles=5,0 clicks=3')
    key(b, ord('q'))
    key(a, ord('q'))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=['base', 'space-age'])
    parser.add_argument('--engines', type=Path, default=Path.home() / '.local/share/factorio-engines' / VERSION)
    args = parser.parse_args()
    root = args.engines.resolve()
    headless, full = root / 'headless', root / args.mode
    for engine in (headless, full):
        banner = sp.check_output([engine / 'bin/x64/factorio', '--version'], text=True)
        assert banner.startswith(f'Version: {VERSION} ')
    archive = build(Path(tempfile.mkdtemp(prefix='oe-peers-')).resolve())
    case, cmd, identity, _, _ = prepare(headless, archive, args.mode, 'planning')
    save = case / 'factory.zip'
    with (case / 'create.log').open('wb') as out:
        sp.run(cmd + ['--create', save, '--map-gen-seed', '1'], check=True, cwd=case,
               stdout=out, stderr=sp.STDOUT, timeout=120)
    settings = json.loads((headless / 'data/server-settings.example.json').read_text())
    config = case / 'server.json'
    config.write_text(json.dumps(settings | {'name': 'Planner probe', 'visibility': {'public': False, 'lan': False},
                                             'require_user_verification': False, 'auto_pause': False}))
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        sock.bind(('127.0.0.1', 0))
        address = f'127.0.0.1:{sock.getsockname()[1]}'
    log = case / 'server.log'
    marker = f'OVERELEVATION_CLIENT_OK {identity} tick='
    clients = []
    with running(cmd + ['--start-server', save, '--bind', address, '--server-settings', config], log) as server:
        processes = [server]
        wait(log, 'Hosting game at', processes)
        with ExitStack() as stack:
            displays = {}
            for name in ('Birch', 'Willow'):
                folder = case / name
                shutil.copytree(case / 'mods', folder / 'mods')
                d, proc = stack.enter_context(client(folder, full, address))
                displays[name] = d
                processes.append(proc)
                clients.append(folder / 'client.log')
            wait(log, 'OE_READY ', processes, 480)
            names = re.search(r'OE_READY (\w+) (\w+)', log.read_text()).groups()
            a, b = [displays[name] for name in names]
            time.sleep(2)
            exercise(a, b, lambda s: wait(log, 'OE_VIEW ' + s, processes))
            for path in [log, *clients]:
                wait(path, marker, processes)
        server.stdin.write(b'/quit\n')
        server.stdin.flush()
        assert server.wait(timeout=25) == 0
    for path in [case / 'create.log', log, *clients]:
        text = path.read_text(errors='replace')
        witness = f'OVERELEVATION_CREATE_OK {identity} tick=' if path.name == 'create.log' else marker
        assert text.count(witness) == text.count('Goodbye') == 1 and 'desync report' not in text.lower(), path
        assert hashlib.sha256((path.parent / 'mods' / archive.name).read_bytes()).digest() == hashlib.sha256(archive.read_bytes()).digest()
        print('OK', path)


if __name__ == '__main__':
    main()
