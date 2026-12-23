"""Drive VICE through its remote monitor for automated tests.

    from vicetest import Vice
    v = Vice("build/cosmoblue.crt"); v.wait(8); v.shot("build/t1.png"); v.quit()

A .crt is attached as cartridge (EasyFlash), a .prg is autostarted.
"""
import atexit
import os
import signal
import socket
import subprocess
import sys
import time

X64 = "/Applications/vice-arm64-gtk3-3.9/bin/x64sc"
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))


# A test that is stopped from outside (kill, closed terminal) ends like a failed one, so that
# atexit runs and quits its VICE too.
for _sig in (signal.SIGTERM, signal.SIGHUP):
    signal.signal(_sig, lambda num, frame: sys.exit(128 + num))


class Vice:
    def __init__(self, image, port=None, warp=False):
        # VICE_PORT: another monitor port, when a second session runs its own VICE test
        port = port or int(os.environ.get("VICE_PORT", 6510))
        self.port = port
        args = [X64, "-config", os.path.join(ROOT, "vicerc"), "-pal",
                "+sound", "-remotemonitor", "-remotemonitoraddress", f"ip4://127.0.0.1:{port}"]
        if warp:
            args.append("-warp")
        path = os.path.join(ROOT, image)
        if image.endswith(".crt"):
            args += ["-cartcrt", path]
        else:
            args += ["-autostartprgmode", "1", "-autostart", path]
        self.proc = subprocess.Popen(args,
                                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                     start_new_session=True)
        atexit.register(self._kill)     # no VICE left behind when a test fails
        for _ in range(50):
            try:
                socket.create_connection(("127.0.0.1", port), timeout=0.5).close()
                break
            except OSError:
                time.sleep(0.2)

    def mon(self, *cmds, timeout=0.3):
        s = socket.create_connection(("127.0.0.1", self.port), timeout=3)
        out = b""
        for c in list(cmds) + ["x"]:
            s.sendall((c + "\n").encode())
            time.sleep(0.05)
        s.settimeout(timeout)
        try:
            while True:
                d = s.recv(65536)
                if not d:
                    break
                out += d
        except socket.timeout:
            pass
        s.close()
        return out.decode(errors="replace")

    def wait(self, sec):
        time.sleep(sec)

    def poke(self, addr, *vals):
        self.mon(f"> {addr:04x} " + " ".join(f"{v:02x}" for v in vals))

    def peek(self, addr, n=1):
        import re
        out = self.mon(f"m {addr:04x} {addr + max(n, 16) - 1:04x}")
        vals = []
        for m in re.finditer(r">C:([0-9a-f]{4})((?:  ?[0-9a-f]{2})+)", out):
            vals += [int(b, 16) for b in m.group(2).split()]
        return vals[:n]

    def shot(self, path):
        self.mon(f'screenshot "{os.path.join(ROOT, path)}" 2')

    def cursor(self, x, y):
        """Cursor to hires x (0..319), y (0..199)."""
        self.poke(0x34, x & 0xff, x >> 8, y)

    def fire(self):
        self.poke(0x2f0, 0x10)
        time.sleep(0.15)
        self.poke(0x2f0, 0x00)
        time.sleep(0.1)

    def double(self, x, y, settle=0.3):
        """Double click: two fire presses about 0.3 s apart (the engine allows 0.5 s)."""
        self.cursor(x, y)
        time.sleep(settle)
        for v in (0x10, 0x00, 0x10, 0x00):
            self.mon(f"> 02f0 {v:02x}", timeout=0.05)
            time.sleep(0.05)
        time.sleep(0.1)

    def click(self, x, y, settle=0.3):
        self.cursor(x, y)
        time.sleep(settle)
        self.fire()

    def _kill(self):
        try:
            os.killpg(self.proc.pid, signal.SIGTERM)
        except OSError:
            pass

    def quit(self):
        try:
            self.mon("quit")
        except OSError:
            pass
        try:
            self.proc.wait(5)
        except subprocess.TimeoutExpired:
            self.proc.kill()
