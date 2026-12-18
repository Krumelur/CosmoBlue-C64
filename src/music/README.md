# Music (#72)

The title theme of Cosmo Blue 64 is an original tune **composed by Claude** (Anthropic's AI) for this port. It is not René's and not taken from the original game's music. It plays in the intro, on the moon once the DJ bot is on, and in the credits.

| File | What |
|---|---|
| `cosmo.tune` | the tune, in the text format below |
| `player.s` | the SID player (ca65), written for this port |
| `psid.s`, `psid.cfg`, `loadaddr.s` | standalone PSID build at $1000 (for SID players and the preview) |
| `../../tools/sidtune.py` | compiles a `.tune` to `music_data.s` (included by `player.s`) and wraps a PSID |
| `../../tools/render_sid.sh` | records a PSID to WAV/MP3 with VICE's `vsid` (real time) |

`make music` builds `build/cosmoblue_theme.sid`; `make music-mp3` also records `build/cosmoblue_theme.mp3`.

## Player

- `mus_init` starts the tune, `mus_play` is called once per frame (50 Hz), `mus_stop` releases all voices and stops.
- Player, tune and state are one segment `MUSIC` (about 1.8 KB with this tune). It must live outside $8000–$BFFF in the game, because the IRQ that calls it also runs while `flash_read` has the cartridge there.
- In the game, `service.s` wraps the player as one shared service at $7200–$79FF (`music.cfg`; the boot code copies it there): `MUS_TICK` (once per frame from whatever raster IRQ is active), `MUS_IRQ_ON` (a music-only raster IRQ while a program has none), `MUS_START`, `MUS_STOP`. See `src/minigames/mgapi.inc` and docs/ENGINE.md, "Start flow and music". The intro starts it, it plays on in the main menu, the engine stops it when the game starts.
- Zero page: `MUS_ZP` and `MUS_ZP+1` (default $FB/$FC), used only inside the player calls.
- Sound effects (#71): in the game build (`-D WITH_SFX`) the player leaves voice 3 alone while a sound effect plays (`SFX_STATE` not 0): it goes on counting, writes nothing to that voice and keeps it out of the filter.
- Each note gets a hard restart (gate off and ADSR 0 two frames before it), so attacks sound the same every time.
- Per frame and voice: wave table step (waveform and note: arpeggios, drums), vibrato, pulse width sweep, filter cutoff sweep. One filter for the whole SID: voices whose instrument has a cutoff are routed through it.

## Tune format

One statement per line; `#` at the line start or after a space starts a comment.

```
title "…"  author "…"  released "…"    PSID header texts
speed 6                                frames per row (6 = 125 BPM with 16th rows)
filter lowpass res=9 volume=15         filter mode (lowpass, bandpass, highpass, notch), resonance 0-15

wave NAME STEP STEP … [loop N]
```

A wave table step is `WW` (hex SID waveform/control byte, e.g. `41` pulse + gate, `21` saw, `81` noise, `40` pulse with gate off) with an optional note: `WW:+N` N semitones above the played note, `WW:=C-5` an absolute note (drums). One step per frame; at the end it jumps to step N (`loop N`) or holds the last step.

```
instr NAME ad=09 sr=a9 wave=NAME pw=8 pwspeed=24 vib=14 cutoff=90 cutspeed=-5
```

`ad`, `sr`: SID envelope (hex). `pw`: start pulse width, high nibble (2-d). `pwspeed`: pulse sweep per frame (signed, bounces between $200 and $e00). `vib`: vibrato after that many frames (0 = none). `cutoff`: filter cutoff (hex, high byte) at the note start, 0 = not filtered; `cutspeed`: change per frame (signed).

```
pattern NAME
  bs:A-1 . A-2 . | A-1 A-1 - .
end
```

One token per row: a note `C-4`, `F#3` (C-0 to B-7), `.` hold the previous note, `-` rest (gate off). `ins:NOTE` switches the instrument; `ins:` alone switches it without a row (a pattern of only that changes the instrument for the next patterns). `|` is ignored (bar lines for reading). A note may last at most 64 rows.

```
order 1
  @ intro bass-4 bass+3*2
end
```

The pattern list of voice 1, 2 or 3. `+N`/`-N` transposes the pattern, `*N` repeats it, `@` is where the tune loops to after the end. All three voices must have the same length and loop point (the compiler checks).

## Byte code

Patterns: `$00-$5f` note, `$60` rest, `$80-$bf` duration 1-64 rows, `$c0-$fe` instrument, `$ff` end. Order lists: `$00-$7f` pattern, `$80-$bf` transpose (value - $a0), `$ff n` jump to position n.
