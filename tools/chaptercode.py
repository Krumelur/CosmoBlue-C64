"""Chapter codes (#10): THE RULES OF THE FORMAT. Everything else (the build, the C64 program
src/minigames/chaptercode.s, the tests) takes its tables from here.

These rules are fixed for good: a code a player has written down must work in every later
release. Do not change ALPHABET, MASK, the field sizes or the check characters. What may grow
is only the list of save points (scripts/*.py, save_point()), see "Growing" below.

A code is 8 characters, shown as two groups of four ("XXXX XXXX").

1. Characters. 23 of them, each a digit from 0 to 22 (its place in ALPHABET). Left out is
   what looks like another character in the C64 font: 0 O 1 I, 8 B (like 6, 9 and each
   other), E (F), G (6), N (H), S (5), U (V), Z (2). A is left out too: without vowels no
   code is a word.
   23 is a prime number, which rule 4 needs.

2. Payload: 18 bits = save point number (bits 0-4, 1 to 31; 0 is never valid)
                    + 32 * option bits (bits 5-17; 13 bits, option 0 is bit 5).
   What the option bits mean is defined per save point. Bits a save point does not define
   must be 0, otherwise the code is not valid.

3. Data digits: the payload as four digits in base 23, d0 d1 d2 d3, highest first.
   (A payload of 2^18 or more is not valid.)

4. Check digits d4 d5 d6 d7: chosen so that the polynomial
        d0*x^7 + d1*x^6 + ... + d6*x + d7
   is 0 mod 23 for x = 1, 2, 4 and 8. This is a Reed-Solomon code: two different codes
   differ in at least 5 of the 8 characters. So up to 4 wrong characters are ALWAYS
   noticed (one wrong character, two swapped ones, ...), and a random code passes this
   test with a chance of 1 in 23^4 = 279841, before the save point is even looked at.

5. Mask: character i is ALPHABET[(d_i + MASK[i]) mod 23]. It only makes the codes of
   low numbers look less regular.

Growing, without breaking old codes:
- A save point number is never used for something else, not even when it is given up.
- Options are only appended to a save point; a new option must mean "as before" when it
  is 0 (that is what old codes say).
- What a save point restores is not in the code (flags, objects and rooms are looked up in
  the release that reads it), so it may change with the game.
"""
ALPHABET = "2345679CDFHJKLMPQRTVWXY"
P = 23
MASK = (7, 18, 3, 12, 21, 9, 15, 5)
LENGTH = 8
POINT_BITS, OPTION_BITS = 5, 13
ROOTS = (1, 2, 4, 8)

assert len(ALPHABET) == len(set(ALPHABET)) == P


def payload(point, options=0):
    assert 1 <= point < 1 << POINT_BITS and 0 <= options < 1 << OPTION_BITS, (point, options)
    return point | options << POINT_BITS


def _value(digits, x):
    s = 0
    for d in digits:
        s = (s * x + d) % P
    return s


def _check_matrix():
    """CHECK[j][i]: how much data digit i adds to check digit j."""
    # invert the 4x4 Vandermonde matrix of the check digits (mod 23)
    a = [[pow(x, 3 - j, P) for j in range(4)] + [int(r == k) for k in range(4)]
         for r, x in enumerate(ROOTS)]
    for c in range(4):
        piv = next(r for r in range(c, 4) if a[r][c])
        a[c], a[piv] = a[piv], a[c]
        inv = pow(a[c][c], -1, P)
        a[c] = [v * inv % P for v in a[c]]
        for r in range(4):
            if r != c:
                a[r] = [(v - a[r][c] * w) % P for v, w in zip(a[r], a[c])]
    inv = [row[4:] for row in a]
    return [[-sum(inv[j][r] * pow(x, 7 - i, P) for r, x in enumerate(ROOTS)) % P
             for i in range(4)] for j in range(4)]


CHECK = _check_matrix()


def encode(point, options=0):
    """-> 8 characters."""
    v = payload(point, options)
    d = [v // P ** 3, v // P ** 2 % P, v // P % P, v % P]
    d += [sum(m * x for m, x in zip(row, d)) % P for row in CHECK]
    return "".join(ALPHABET[(x + m) % P] for x, m in zip(d, MASK))


def decode(code, points):
    """points: {number: how many options it has}. -> (point, options), or None if the code
    is not valid. Spaces do not count."""
    code = code.replace(" ", "").upper()
    if len(code) != LENGTH or any(c not in ALPHABET for c in code):
        return None
    d = [(ALPHABET.index(c) - m) % P for c, m in zip(code, MASK)]
    if any(_value(d, x) for x in ROOTS):
        return None
    v = 0
    for x in d[:4]:
        v = v * P + x
    if v >> POINT_BITS + OPTION_BITS:
        return None
    point, options = v & (1 << POINT_BITS) - 1, v >> POINT_BITS
    if point not in points or options >> points[point]:
        return None
    return point, options


def show(code):
    return code[:4] + " " + code[4:]


def asm_tables():
    """The tables of the format for src/minigames/chaptercode.s."""
    from cbscript import to_screen
    return ["; ---- format (tools/chaptercode.py) ----",
            f"CC_P = {P}",
            "cc_alphabet: .byte " + ", ".join(str(c) for c in to_screen(ALPHABET)),
            "cc_mask: .byte " + ", ".join(map(str, MASK)),
            "cc_check:                  ; 4 rows: check digit = sum of factor * data digit",
            *("  .byte " + ", ".join(map(str, row)) for row in CHECK)]
