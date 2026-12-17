"""Tiny LZ77 packer for the C64 engine (decoder: src/engine/lz.s).

Stream of tokens:
  c < $80          literal run, c+1 bytes follow
  c >= $80         match, length (c & $7F) + 2, then 16-bit little-endian distance (1..65535)
  $FF $00 $00      end of stream
"""

MIN_MATCH, MAX_MATCH = 3, 0x7E + 2   # $FF reserved for end marker -> max length 128
WINDOW = 0x2000


def pack(data: bytes) -> bytes:
    out = bytearray()
    lits = bytearray()
    heads = {}
    i, n = 0, len(data)

    def flush():
        while lits:
            chunk = lits[:128]
            del lits[:128]
            out.append(len(chunk) - 1)
            out.extend(chunk)

    while i < n:
        best_len, best_dist = 0, 0
        if i + MIN_MATCH <= n:
            key = data[i:i + 3]
            for j in reversed(heads.get(key, [])[-64:]):
                if i - j > WINDOW:
                    break
                ln = 0
                while ln < MAX_MATCH and i + ln < n and data[j + ln] == data[i + ln]:
                    ln += 1
                if ln > best_len:
                    best_len, best_dist = ln, i - j
                    if ln == MAX_MATCH:
                        break
        if best_len >= MIN_MATCH:
            flush()
            out.append(0x80 | (best_len - 2))
            out += best_dist.to_bytes(2, "little")
            for k in range(i, i + best_len):
                if k + 3 <= n:
                    heads.setdefault(data[k:k + 3], []).append(k)
            i += best_len
        else:
            lits.append(data[i])
            if i + 3 <= n:
                heads.setdefault(data[i:i + 3], []).append(i)
            i += 1
    flush()
    out += b"\xff\x00\x00"
    return bytes(out)


def unpack(stream: bytes) -> bytes:
    out = bytearray()
    i = 0
    while True:
        c = stream[i]
        i += 1
        if c < 0x80:
            out += stream[i:i + c + 1]
            i += c + 1
        else:
            dist = stream[i] | (stream[i + 1] << 8)
            i += 2
            if dist == 0:
                return bytes(out)
            for _ in range((c & 0x7F) + 2):
                out.append(out[-dist])


if __name__ == "__main__":
    import sys
    d = open(sys.argv[1], "rb").read()
    p = pack(d)
    assert unpack(p) == d
    print(len(d), "->", len(p))
