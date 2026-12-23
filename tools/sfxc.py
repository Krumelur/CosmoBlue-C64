#!/usr/bin/env python3
"""Sound effect compiler (#71): src/sfx/*.sfx -> byte code for src/sfx/player.s.

  sfxc.py <effects.sfx> <out dir>       writes sfx_data.bin (the block of all effects on
                                        the cartridge), sfx_data.s (the same for the
                                        preview, included by player.s) and sfx_ids.inc
                                        (SFX_<NAME> = n, for the engine and the
                                        mini-games)

sfx_data.bin: for each effect the offset of its byte code from the start of the block (a
word), the offset of the end, then the byte code. The engine fetches one effect at a time
(sfx_fetch in src/engine/main.s).

The text format is described in src/sfx/README.md. In short:

    effect DOOR                 # a comment
      env 0 7 0 0               # attack decay sustain release, 0-15 each
      noise $f000 1             # waveform, pitch, frames
      noise $3000 14 to=$0600   # slide linearly to the pitch over the frames
      off 3                     # gate off (release) for 3 frames
    end

Byte code of one effect (the player reads it once per frame, see player.s):
    $00            end: gate off, the effect is over
    $01 ad sr      envelope
    $02 ctl        SID control register (waveform, gate)
    $03 lo hi      frequency (stops a slide)
    $04 lo hi      pulse width (stops a pulse sweep)
    $05 lo hi      frequency change per frame (signed)
    $06 lo hi      pulse width change per frame (signed)
    $07 lo hi      jitter: XOR a random number AND this mask into the frequency
    $08 p          crackle: gate off in a frame with the chance p/256
    $09 ctl lo hi  arpeggio: every second frame this control value and frequency
                   (ctl 0: off)
    $80+n          hold n frames (1-127): write the registers, wait
"""
import os
import re
import sys

PAL_CLOCK = 985248
WAVES = {"tri": 0x10, "saw": 0x20, "pulse": 0x40, "noise": 0x80}
NOTES = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8,
         "A": 9, "A#": 10, "B": 11}
OP_END, OP_ENV, OP_CTL, OP_FREQ, OP_PW, OP_DFREQ, OP_DPW, OP_JIT, OP_CRK, OP_ARP = range(10)
OP_WAIT = 0x80
RESERVED = {"PLAY", "SOFT", "TICK", "STOP", "STATE", "CLEAR", "ADD", "BASE", "BUF", "END", "COUNT", "MAXLEN"}   # SFX_... in mgapi.inc


def freq(tok, where):
    """A pitch: note (C-4, F#3, A-4 = 440 Hz), Hz (697hz) or a raw SID value ($1c00)."""
    m = re.fullmatch(r"([A-G]#?)-?(\d)", tok)
    if m:
        hz = 440.0 * 2 ** ((NOTES[m.group(1)] + 12 * int(m.group(2)) - 57) / 12)
    elif tok.lower().endswith("hz"):
        hz = float(tok[:-2])
    elif tok.startswith("$"):
        return int(tok[1:], 16)
    else:
        raise SystemExit(f"{where}: bad pitch {tok!r}")
    v = round(hz * (1 << 24) / PAL_CLOCK)
    if not 0 <= v <= 0xFFFF:
        raise SystemExit(f"{where}: pitch {tok} out of range")
    return v


def num(tok, where):
    try:
        return int(tok[1:], 16) if tok.startswith("$") else int(tok)
    except ValueError:
        raise SystemExit(f"{where}: bad number {tok!r}")


class Effect:
    def __init__(self, name, line):
        self.name, self.line = name, line
        self.code = []
        self.frames = 0
        self.ctl = 0             # last control value written (waveform, gate)
        self.f = None            # current frequency
        self.pw = None
        self.df = self.dpw = 0   # slides in effect
        self.jit, self.crk, self.arp = 0, 0, (0, 0)     # modulators in effect

    def emit(self, *b):
        self.code.extend(b)

    def set_freq(self, v):
        if v != self.f or self.df:
            self.emit(OP_FREQ, v & 0xFF, v >> 8)
            self.f, self.df = v, 0

    def set_df(self, d):
        if d != self.df:
            d &= 0xFFFF
            self.emit(OP_DFREQ, d & 0xFF, d >> 8)
            self.df = d if d < 0x8000 else d - 0x10000

    def set_mods(self, jit, crk, arp):
        if jit != self.jit:
            self.emit(OP_JIT, jit & 0xFF, jit >> 8)
            self.jit = jit
        if crk != self.crk:
            self.emit(OP_CRK, crk)
            self.crk = crk
        if arp != self.arp:
            self.emit(OP_ARP, arp[0], arp[1] & 0xFF, arp[1] >> 8)
            self.arp = arp

    def set_ctl(self, c):
        if c != self.ctl:
            self.emit(OP_CTL, c)
            self.ctl = c

    def wait(self, n):
        self.frames += n
        while n > 0:
            k = min(n, 127)
            self.emit(OP_WAIT + k)
            n -= k


def parse(path):
    effects, cur, rep = [], None, None
    for no, raw in enumerate(open(path, encoding="utf-8"), 1):
        where = f"{path}:{no}"
        line = re.sub(r"(^|\s)#.*", "", raw).strip()
        if not line:
            continue
        t = line.split()
        kw = t[0]
        if kw == "effect":
            if cur:
                raise SystemExit(f"{where}: 'end' missing before")
            if len(t) != 2 or not re.fullmatch(r"[A-Z][A-Z0-9_]*", t[1]):
                raise SystemExit(f"{where}: effect NAME (capitals)")
            if t[1] in RESERVED:
                raise SystemExit(f"{where}: SFX_{t[1]} means something else, take another name")
            if any(e.name == t[1] for e in effects):
                raise SystemExit(f"{where}: effect {t[1]} twice")
            cur = Effect(t[1], no)
            continue
        if cur is None:
            raise SystemExit(f"{where}: outside of an effect")
        if kw == "repeat":
            if rep is not None:
                raise SystemExit(f"{where}: repeat inside repeat")
            rep = (num(t[1], where), [])
            continue
        if kw == "end":
            if rep is not None:
                count, body = rep
                rep = None
                for _ in range(count):
                    for w, toks in body:
                        step(cur, toks, w)
                continue
            cur.set_ctl(cur.ctl & 0xFE)     # released at the end in any case
            cur.emit(OP_END)
            effects.append(cur)
            cur = None
            continue
        if rep is not None:
            rep[1].append((where, t))
        else:
            step(cur, t, where)
    if cur:
        raise SystemExit(f"{path}: effect {cur.name} has no 'end'")
    return effects


def step(e, t, where):
    kw = t[0]
    if kw == "env":
        if len(t) != 5:
            raise SystemExit(f"{where}: env attack decay sustain release")
        a, d, s, r = (num(x, where) for x in t[1:])
        if not all(0 <= x <= 15 for x in (a, d, s, r)):
            raise SystemExit(f"{where}: env values are 0-15")
        e.emit(OP_ENV, a << 4 | d, s << 4 | r)
        return
    if kw == "off":
        e.set_df(0)
        e.set_mods(e.jit, 0, (0, 0))       # no new gate in the release
        e.set_ctl(e.ctl & 0xFE)
        e.wait(num(t[1], where))
        return
    if kw not in WAVES:
        raise SystemExit(f"{where}: unknown statement {kw!r}")
    if len(t) < 3:
        raise SystemExit(f"{where}: WAVE PITCH FRAMES [options]")
    wave, f0, n = WAVES[kw], freq(t[1], where), num(t[2], where)
    if n < 1:
        raise SystemExit(f"{where}: at least 1 frame")
    opts = {}
    for o in t[3:]:
        k, _, v = o.partition("=")
        opts[k] = v
    for k in opts:
        if k not in ("to", "pw", "pwslide", "arp", "jitter", "crackle"):
            raise SystemExit(f"{where}: unknown option {k!r}")
    if "pw" in opts:
        p = num(opts["pw"], where)
        e.emit(OP_PW, p & 0xFF, p >> 8)
        e.pw, e.dpw = p, 0
    if "pwslide" in opts:
        d = num(opts["pwslide"], where) & 0xFFFF
        e.emit(OP_DPW, d & 0xFF, d >> 8)
        e.dpw = d
    arp = (0, 0)
    if "arp" in opts:
        w2, _, p2 = opts["arp"].rpartition(":")
        arp = ((WAVES[w2] if w2 else wave) | 1, freq(p2, where))
    jit = num(opts.get("jitter", "0"), where)
    crk = num(opts.get("crackle", "0"), where)
    if not (0 <= jit <= 0xFFFF and 0 <= crk <= 100):
        raise SystemExit(f"{where}: jitter is a 16-bit mask, crackle 0-100 (%)")
    e.set_mods(jit, round(crk * 256 / 100), arp)
    e.set_freq(f0)
    e.set_ctl(wave | 1)
    if "to" in opts:
        f1 = freq(opts["to"], where)
        d = round((f1 - f0) / max(1, n - 1))   # the first frame plays f0 unchanged
        if d and n > 1:
            if not 0 <= f0 + d * (n - 1) <= 0xFFFF:
                raise SystemExit(f"{where}: slide out of range")
            e.set_df(d)
            e.wait(n)
            e.f = (f0 + d * (n - 1)) & 0xFFFF   # the player's frequency after the slide
            return
    e.wait(n)


def psid(prg, out):
    """Wrap the preview (load address + code, init at +0, play at +3) as a PSID v2."""
    data = open(prg, "rb").read()
    load = data[0] | data[1] << 8
    h = bytearray(b"PSID") + (2).to_bytes(2, "big") + (0x7C).to_bytes(2, "big")
    h += (0).to_bytes(2, "big") + load.to_bytes(2, "big") + (load + 3).to_bytes(2, "big")
    h += (1).to_bytes(2, "big") + (1).to_bytes(2, "big") + (0).to_bytes(4, "big")
    for t in ("Cosmo Blue 64 sound effects", "Claude, after Rene Ruppert", "2026"):
        h += t.encode("ascii").ljust(32, b"\0")
    h += (0x0014).to_bytes(2, "big") + bytes(4)     # PAL, 6581
    assert len(h) == 0x7C
    open(out, "wb").write(bytes(h) + data)


def main():
    if sys.argv[1] == "--psid":
        return psid(sys.argv[2], sys.argv[3])
    src, out = sys.argv[1], sys.argv[2]
    effects = parse(src)
    if not effects:
        raise SystemExit(f"{src}: no effects")
    if len(effects) > 127:
        raise SystemExit("at most 127 effects")
    os.makedirs(out, exist_ok=True)
    s = [f"; generated by tools/sfxc.py from {src}"]
    s.append("sfx_lo: .byte " + ", ".join(f"<fx_{e.name}" for e in effects))
    s.append("sfx_hi: .byte " + ", ".join(f">fx_{e.name}" for e in effects))
    total = 0
    for e in effects:
        s.append(f"fx_{e.name}:   ; {e.frames} frames")
        for i in range(0, len(e.code), 16):
            s.append("  .byte " + ", ".join(f"${b:02x}" for b in e.code[i:i + 16]))
        total += len(e.code)
    open(os.path.join(out, "sfx_data.s"), "w").write("\n".join(s) + "\n")
    pos, offs = 2 * (len(effects) + 1), []
    for e in effects:
        offs.append(pos)
        pos += len(e.code)
    if pos > 0x7FFF:
        raise SystemExit(f"{src}: {pos} bytes, at most 32 KB")
    with open(os.path.join(out, "sfx_data.bin"), "wb") as f:
        f.write(b"".join(o.to_bytes(2, "little") for o in offs + [pos]))
        for e in effects:
            f.write(bytes(e.code))
    ids = ["; generated by tools/sfxc.py: effect numbers for SFX_PLAY (src/sfx/player.s)"]
    ids += [f"SFX_{e.name} = {i + 1}" for i, e in enumerate(effects)]
    ids.append(f"SFX_COUNT = {len(effects)}")
    ids.append(f"SFX_MAXLEN = {max(len(e.code) for e in effects)}")
    open(os.path.join(out, "sfx_ids.inc"), "w").write("\n".join(ids) + "\n")
    names = " ".join(f"{e.name}({e.frames / 50:.2f}s)" for e in effects)
    print(f"sfx: {len(effects)} effects, {total} bytes: {names}")


def effect_names(path):
    """Effect names in order (number = index + 1), for tools/cbscript.py."""
    return [e.name for e in parse(path)]


if __name__ == "__main__":
    main()
