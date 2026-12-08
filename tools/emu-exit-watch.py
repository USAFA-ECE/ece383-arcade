#!/usr/bin/env python3
"""Stop an emulator when SELECT (Space) and START (Enter) are held together.

usage: emu-exit-watch.py EMULATOR_PID [HOLD_SECONDS]

Reads the keyboard event devices directly, so it works whichever window has
focus. Costs nothing while idle (it sleeps in select()) and exits when the
emulator does. The cabinet's controllers are a USB keyboard (the Due).
"""
import os, select, signal, struct, sys, time

KEY_ENTER, KEY_SPACE = 28, 57
pid = int(sys.argv[1])
hold = float(sys.argv[2]) if len(sys.argv) > 2 else 0.6
fmt = 'llHHi'                       # struct input_event for this machine
size = struct.calcsize(fmt)

fds = []
try:
    blocks = open('/proc/bus/input/devices').read().strip().split('\n\n')
except OSError:
    blocks = []
for b in blocks:
    handlers = next((l for l in b.splitlines() if l.startswith('H: Handlers=')), '')
    if 'kbd' not in handlers.replace('Handlers=', '').split():
        continue
    for tok in handlers.split():
        if tok.startswith('event'):
            try:
                fds.append(os.open('/dev/input/' + tok, os.O_RDONLY | os.O_NONBLOCK))
            except OSError:
                pass

def alive():
    try:
        os.kill(pid, 0)
        return True
    except OSError:
        return False

down, since, lost = set(), None, None

def poll(timeout):
    """Read pending key events into `down`."""
    r, _, _ = select.select(fds, [], [], timeout) if fds else ([], [], time.sleep(timeout))
    for fd in r:
        try:
            data = os.read(fd, size * 32)
        except OSError:
            continue
        for i in range(0, len(data) - size + 1, size):
            _, _, etype, code, value = struct.unpack(fmt, data[i:i + size])
            if etype == 1 and code in (KEY_ENTER, KEY_SPACE):
                (down.add if value else down.discard)(code)

while alive():
    poll(0.1)
    now = time.time()
    if {KEY_ENTER, KEY_SPACE} <= down:
        since = since or now
        lost = None
        if now - since >= hold:
            os.kill(pid, signal.SIGTERM)
            for _ in range(30):                     # up to 3 s to exit cleanly
                if not alive():
                    break
                time.sleep(0.1)
            else:
                os.kill(pid, signal.SIGKILL)
            # Hold the screen until the buttons are released, so the menu that comes
            # back doesn't see Select/Start still held down and act on them.
            t0 = time.time()
            while down and time.time() - t0 < 3:
                poll(0.1)
            break
    else:
        # Contact bounce on the buttons can drop one key for a moment; only restart
        # the count if the combination stays broken for 0.2 s.
        lost = lost or now
        if now - lost > 0.2:
            since = None
