#!/usr/bin/env python3
"""Compile a tune in the text format of src/music/*.tune for src/music/player.s (#72).

    sidtune.py TUNE OUT.s                 write the data (ca65) for player.s
    sidtune.py TUNE OUT.s --psid BIN SID  also wrap an assembled player BIN
                                          (load address $0ffe + 2 bytes jumps) as PSID

The format is described in src/music/README.md.
"""
import re
import struct
import sys

NOTE_NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
PAL_CLOCK = 985248


def die(msg, line=None):
    sys.exit(f"sidtune: {'line %d: ' % line if line else ''}{msg}")


def parse_note(tok, line):
    m = re.fullmatch(r"([A-G])([-#])([0-7])", tok)
    if not m:
        die(f"bad note '{tok}' (e.g. C-4, F#3)", line)
    n = NOTE_NAMES[m.group(1)] + (1 if m.group(2) == "#" else 0) + 12 * int(m.group(3))
    if n > 95:
        die(f"note '{tok}' too high", line)
    return n


def strip_comment(s):
    """'#' starts a comment at the line start or after a space (G#5 is a note)."""
    return re.sub(r"(^|\s)#.*", "", s).strip()


def num(s, line, base=16):
    try:
        return int(s, base)
    except ValueError:
        die(f"bad number '{s}'", line)


class Tune:
    def __init__(self):
        self.meta = {"title": "", "author": "", "released": ""}
        self.speed = 6
        self.filter = {"mode": "lowpass", "res": 0, "volume": 15}
        self.waves = {}          # name -> (steps [(wave, note)], loop or None)
        self.instrs = {}         # name -> dict
        self.patterns = {}       # name -> [events]
        self.orders = {}         # voice -> list of (pattern, transpose) and "@"


def parse(path):
    t = Tune()
    lines = open(path).read().split("\n")
    i = 0
    while i < len(lines):
        ln = i + 1
        raw = strip_comment(lines[i])
        i += 1
        if not raw:
            continue
        words = raw.split()
        kw = words[0]
        if kw in t.meta:
            m = re.fullmatch(r'\w+\s+"(.*)"', raw)
            if not m:
                die(f'{kw} needs a "quoted text"', ln)
            t.meta[kw] = m.group(1)
        elif kw == "speed":
            t.speed = int(words[1])
        elif kw == "filter":
            t.filter["mode"] = words[1]
            for w in words[2:]:
                k, v = w.split("=")
                t.filter[k] = int(v)
        elif kw == "wave":
            name, steps, loop = words[1], [], None
            rest = words[2:]
            if "loop" in rest:
                k = rest.index("loop")
                loop = int(rest[k + 1])
                rest = rest[:k]
            for s in rest:
                w, _, n = s.partition(":")
                wave = num(w, ln)
                if not n or n == "+0":
                    note = 0
                elif n.startswith("+"):
                    note = int(n[1:])
                    if not 0 <= note < 0x60:
                        die(f"relative note '{n}' out of range", ln)
                elif n.startswith("="):
                    note = 0x80 | parse_note(n[1:], ln)
                else:
                    die(f"bad wave step '{s}'", ln)
                steps.append((wave, note))
            if not steps or (loop is not None and not 0 <= loop < len(steps)):
                die(f"bad wave table '{name}'", ln)
            t.waves[name] = (steps, loop)
        elif kw == "instr":
            ins = {"ad": 0, "sr": 0, "wave": None, "pw": 8, "pwspeed": 0, "vib": 0,
                   "cutoff": 0, "cutspeed": 0, "line": ln}
            for w in words[2:]:
                k, v = w.split("=")
                if k == "wave":
                    ins[k] = v
                elif k in ("ad", "sr", "pw", "cutoff"):
                    ins[k] = num(v, ln)
                elif k in ("pwspeed", "cutspeed", "vib"):
                    ins[k] = int(v)
                else:
                    die(f"unknown instrument field '{k}'", ln)
            if ins["wave"] is None:
                die("instrument needs wave=", ln)
            if not 2 <= ins["pw"] <= 0x0d:
                die("pw must be 2..d", ln)
            t.instrs[words[1]] = ins
        elif kw in ("pattern", "order"):
            body = []
            while True:
                if i >= len(lines):
                    die(f"{kw} without end", ln)
                b = strip_comment(lines[i])
                i += 1
                if b == "end":
                    break
                body += b.replace("|", " ").split()
            if kw == "pattern":
                t.patterns[words[1]] = (body, ln)
            else:
                t.orders[int(words[1])] = (body, ln)
        else:
            die(f"unknown keyword '{kw}'", ln)
    return t


def compile_pattern(name, toks, ln, instr_index):
    """Rows to bytes. Tokens: NOTE, ins:NOTE, ins: (instrument only), . (hold), - (rest)."""
    events = []          # [instr or None, note or 'rest', rows]
    pending_ins = []
    for tok in toks:
        if tok == ".":
            if not events:
                die(f"pattern {name} starts with a hold", ln)
            events[-1][2] += 1
            continue
        ins, colon, n = tok.rpartition(":")
        if not colon:
            ins, n = None, tok
        if ins is not None and ins not in instr_index:
            die(f"pattern {name}: unknown instrument '{ins}'", ln)
        if n == "":
            pending_ins.append(ins)
            continue
        note = "rest" if n == "-" else parse_note(n, ln)
        if ins is None and pending_ins:
            ins = pending_ins.pop()
        pending_ins.clear()
        events.append([ins, note, 1])
    out, cur_dur, rows = [], None, 0
    for ins, note, d in events:
        if d > 64:
            die(f"pattern {name}: a note longer than 64 rows", ln)
        if d != cur_dur:
            out.append(0x80 + d - 1)
            cur_dur = d
        if ins is not None:
            out.append(0xC0 + instr_index[ins])
        out.append(0x60 if note == "rest" else note)
        rows += d
    for ins in pending_ins:          # an instrument-only pattern
        out.append(0xC0 + instr_index[ins])
    out.append(0xFF)
    return out, rows


def compile_tune(t):
    wave_index, wt = {}, []
    for name, (steps, loop) in t.waves.items():
        base = len(wt)
        wave_index[name] = base
        wt += steps
        # jump after the last step: to the loop step, or back to the last step (hold)
        wt.append((0xFF, base + (loop if loop is not None else len(steps) - 1)))
    if len(wt) > 255:
        die("wave tables too long")
    instr_index = {n: k for k, n in enumerate(t.instrs)}
    if len(instr_index) > 63:
        die("too many instruments")
    for n, ins in t.instrs.items():
        if ins["wave"] not in wave_index:
            die(f"instrument {n}: unknown wave '{ins['wave']}'", ins["line"])
    pats, pat_index, pat_rows = [], {}, {}
    for name, (toks, ln) in t.patterns.items():
        data, rows = compile_pattern(name, toks, ln, instr_index)
        pat_index[name] = len(pats)
        pat_rows[name] = rows
        pats.append((name, data))
    if len(pats) > 128:
        die("too many patterns")
    orders, voice_rows = [], []
    for v in (1, 2, 3):
        if v not in t.orders:
            die(f"order {v} missing")
        toks, ln = t.orders[v]
        out, cur_tr, loop_pos, rows, loop_rows = [], None, 0, 0, 0
        for tok in toks:
            if tok == "@":
                loop_pos, loop_rows = len(out), rows
                cur_tr = None            # the loop target sets its transpose again
                continue
            m = re.fullmatch(r"([A-Za-z_]\w*)([+-]\d+)?(\*\d+)?", tok)
            if not m or m.group(1) not in pat_index:
                die(f"order {v}: unknown pattern '{tok}'", ln)
            tr = int(m.group(2) or 0)
            rep = int((m.group(3) or "*1")[1:])
            if not -32 <= tr <= 31:
                die(f"order {v}: transpose {tr} out of range", ln)
            for _ in range(rep):
                if tr != cur_tr:
                    out.append(0xA0 + tr)
                    cur_tr = tr
                out.append(pat_index[m.group(1)])
                rows += pat_rows[m.group(1)]
        out += [0xFF, loop_pos]
        if len(out) > 255:
            die(f"order {v} too long")
        orders.append(out)
        voice_rows.append((rows, loop_rows))
    if len({r for r, _ in voice_rows}) != 1 or len({l for _, l in voice_rows}) != 1:
        die(f"voices differ in length or loop point (rows, loop): {voice_rows}")
    return wt, instr_index, pats, orders, voice_rows[0]


def freq_table():
    lo, hi = [], []
    for n in range(97):
        f = 440.0 * 2 ** ((n - 57) / 12)
        r = min(0xFFFF, round(f * 16777216 / PAL_CLOCK))
        lo.append(r & 0xFF)
        hi.append(r >> 8)
    return lo, hi


def hexb(vals):
    return ", ".join(f"${v & 0xFF:02x}" for v in vals)


def write_asm(t, path, src):
    wt, instr_index, pats, orders, (rows, loop_rows) = compile_tune(t)
    modes = {"lowpass": 0x10, "bandpass": 0x20, "highpass": 0x40, "notch": 0x50}
    o = [f"; generated by tools/sidtune.py from {src}: do not edit",
         f"; {t.meta['title']} / {t.meta['author']} / {t.meta['released']}",
         f"; {rows} rows, loop from row {loop_rows}; {rows * t.speed / 50:.1f} s",
         f"mus_speed:    .byte {t.speed}",
         f"mus_filtres:  .byte ${(t.filter['res'] & 15) << 4:02x}",
         f"mus_filtmode: .byte ${modes[t.filter['mode']] | (t.filter['volume'] & 15):02x}",
         "mus_ord_lo:   .byte <mus_ord1, <mus_ord2, <mus_ord3",
         "mus_ord_hi:   .byte >mus_ord1, >mus_ord2, >mus_ord3"]
    for v, data in enumerate(orders, 1):
        o.append(f"mus_ord{v}:     .byte {hexb(data)}")
    o.append("mus_pat_lo:   .byte " + ", ".join(f"<mus_p_{n}" for n, _ in pats))
    o.append("mus_pat_hi:   .byte " + ", ".join(f">mus_p_{n}" for n, _ in pats))
    for n, data in pats:
        o.append(f"mus_p_{n}: .byte {hexb(data)}")
    ins = list(t.instrs.values())
    o.append("; instruments: " + " ".join(t.instrs))
    for col, f in (("ins_ad", lambda i: i["ad"]), ("ins_sr", lambda i: i["sr"]),
                   ("ins_pw", lambda i: i["pw"]), ("ins_pws", lambda i: i["pwspeed"]),
                   ("ins_vib", lambda i: i["vib"]), ("ins_cut", lambda i: i["cutoff"]),
                   ("ins_cuts", lambda i: i["cutspeed"])):
        o.append(f"{col + ':':13} .byte {hexb(f(i) for i in ins)}")
    wave_base, k = {}, 0
    for name, (steps, _) in t.waves.items():
        wave_base[name] = k
        k += len(steps) + 1
    o.append(f"{'ins_wave:':13} .byte {hexb(wave_base[i['wave']] for i in ins)}")
    o.append(f"{'wt_wave:':13} .byte {hexb(w for w, _ in wt)}")
    o.append(f"{'wt_note:':13} .byte {hexb(n for _, n in wt)}")
    lo, hi = freq_table()
    o.append(f"{'freq_lo:':13} .byte {hexb(lo)}")
    o.append(f"{'freq_hi:':13} .byte {hexb(hi)}")
    open(path, "w").write("\n".join(o) + "\n")
    return rows


def write_psid(t, binpath, sidpath, sid_model):
    data = open(binpath, "rb").read()
    load = data[0] | data[1] << 8
    init, play = load, load + 3              # src/music/psid.s: jmp mus_init, jmp mus_play
    # flags: bit 2-3 video PAL (01), bit 4-5 SID model (01 = 6581, 10 = 8580)
    flags = (1 << 2) | ((1 if sid_model == "6581" else 2) << 4)
    hdr = struct.pack(">4sHHHHHHHI32s32s32sHBBH", b"PSID", 2, 0x7C, 0, init, play, 1, 1, 0,
                      t.meta["title"].encode("latin-1")[:32],
                      t.meta["author"].encode("latin-1")[:32],
                      t.meta["released"].encode("latin-1")[:32],
                      flags, 0, 0, 0)
    assert len(hdr) == 0x7C
    open(sidpath, "wb").write(hdr + data)


def main():
    a = sys.argv[1:]
    if len(a) not in (2, 5) or (len(a) == 5 and a[2] != "--psid"):
        sys.exit(__doc__)
    t = parse(a[0])
    rows = write_asm(t, a[1], a[0])
    print(f"sidtune: {a[0]}: {rows} rows, {rows * t.speed / 50:.1f} s")
    if len(a) == 5:
        write_psid(t, a[3], a[4], "6581")


if __name__ == "__main__":
    main()
