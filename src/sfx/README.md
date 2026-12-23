# Sound effects (#71)

The sound effects of Cosmo Blue 64 are made by Claude for this port and play where the original game plays its sounds. None of the original recordings is used. Most sound files in the open source version are silent for licence reasons (`peeing.ogg`, `door.ogg`, `step.ogg`, `handwashing.ogg` and others), so those effects are Claude's own idea of the sound, tuned after René's feedback on the real machine. Like the original, the game plays them sparingly: doors, picking things up, footsteps, and the few sounds the room scripts ask for.

| File | What |
|---|---|
| `effects.sfx` | all effects, in the text format below; each with a note on the intended sound and where it plays |
| `player.s` | the player (ca65): one SID voice, one effect at a time, called once per frame |
| `sfx.cfg` | linker config of the player in the game (at `$7A00`, at most 640 bytes) |
| `preview.s`, `preview.cfg` | a PSID that plays every effect once, for listening |
| `../../tools/sfxc.py` | compiles `effects.sfx` to `build/gen/sfx_data.bin` (the block on the cartridge), `build/gen/sfx_data.s` (for the preview) and `build/gen/sfx_ids.inc`, and wraps the preview as a PSID |

`make sfx` builds `build/cosmoblue_sfx.sid`; `make sfx-mp3` records it to `build/cosmoblue_sfx.mp3` with VICE's `vsid` (real time, about 60 s).

## In the game

- **The player** (`$7A00`–`$7C7F`) is a block on the cartridge. The engine copies it right after the music service (`$7200`–`$79FF`) at boot and after every mini-game.
- **The effects** are a second block and stay on the cartridge, so there is room for many: at most 127, the build checks the length of each. The player only plays from the buffer `SFX_BUF` (`$7C80`–`$7FFF`, 896 bytes, 8 effects). The engine copies an effect there when it is needed for the first time (`sfx_start`); when the buffer is full it is emptied first. Nothing to do for a new effect: write it at the end of `effects.sfx` and use it.
- Player and buffer must stay below `$8000`: the raster IRQ reads them, also while `flash_read` has the cartridge at `$8000`–`$BFFF`.
- **Voice 3** only, plus `$D418` (volume 15, no filter), set at the start of each effect. When music plays during the game later (on the moon), an effect takes voice 3 from the music for its length: the music player has to leave voice 3 and `$D418` alone while `sfx_state` is not 0.
- Entry points (`src/minigames/mgapi.inc`): `SFX_PLAY` (`$7A00`, A = effect: start it and cut off the one playing; C = 1 if it is not in the buffer, then nothing happens), `SFX_SOFT` (`$7A03`, start it only if nothing is playing: footsteps), `SFX_TICK` (`$7A06`, once per frame), `SFX_STOP` (`$7A09`), `SFX_STATE` (`$7A0C`, 0 while no effect plays), `SFX_CLEAR` (`$7A0D`, stop and empty the buffer) and `SFX_ADD` (`$7A10`, make room for an effect; the caller copies it).
- The engine's raster IRQ calls `SFX_TICK` at line 251, right after `MUS_TICK`. While an effect plays, the music player (built with `WITH_SFX`) goes on counting but writes nothing to voice 3 and keeps it out of the filter, so the voice comes back in time when the effect ends.
- Mini-games: `MG_SFX` (`$0821`) starts an effect and from then on `MG_WAITFRAME` plays it; only for a mini-game that leaves `$7A00`–`$7FFF` alone. It cannot load effects itself: the build finds every `SFX_<NAME>` in its main source, and the engine loads these before the start (at most 8 effects and 896 bytes together, the build checks it). The intro and the menu use that RAM and play no effects; the engine copies the player back after every mini-game.
- Who plays what: the engine plays `DOOR` when a door changes the room by default, and `STEP` once per walk cycle (every 28 frames) if nothing else plays. `s.pickup(item)` in a room script plays `TAKE`. Everything else is `s.sfx("NAME")` in the room scripts, where the original calls `play_fx()`. The effect starts at once and the script goes on, so a text shows while it plays.
- Each effect starts with a hard restart: one frame with the gate off, the test bit set and the envelope at 0, so it sounds the same every time.

## Format

One statement per line; `#` at the line start or after a space starts a comment. One frame is 1/50 s.

```
effect NAME             capitals; its number is its place in the file (SFX_NAME = 1, 2, ...)
  env A D S R           SID envelope: attack, decay, sustain, release, 0-15 each
  WAVE PITCH FRAMES [options]
  off FRAMES            gate off (the release), the waveform and pitch stay
  repeat N              the lines up to the next "end", N times
  end
end
```

`WAVE` is `tri`, `saw`, `pulse` or `noise`. The gate goes on with the first step and stays on until `off` or the end, so a new step changes the sound without a new attack; for a new attack, put an `off` before it. `PITCH` is a note (`C-4`, `F#3`; A-4 = 440 Hz), a frequency (`697hz`) or a raw SID value (`$f000`; for noise it sets how bright the noise is).

Options of a step:

| | |
|---|---|
| `to=PITCH` | slide linearly to this pitch over the frames |
| `pw=N` | pulse width, 0-4095 (`$800` = square) |
| `pwslide=N` | pulse width change per frame (goes on in the next steps) |
| `arp=[WAVE:]PITCH` | every second frame this pitch (and waveform) instead: two-tone sounds, hum under noise |
| `jitter=MASK` | every frame a random number, ANDed with this 16-bit mask, is XORed into the frequency (`$3f00`: wide, `$0f00`: narrow): water, crackle |
| `crackle=P` | the gate is off in P % of the frames, at random |

`arp`, `jitter` and `crackle` are done by the player every frame (a small random generator), so they cost no data; they last for the step (`off` keeps the jitter for the release).

## Byte code

| Byte | |
|---|---|
| `$00` | end: gate off, the effect is over |
| `$01 ad sr` | envelope |
| `$02 ctl` | control register (waveform, gate) |
| `$03 lo hi` | frequency (stops a slide) |
| `$04 lo hi` | pulse width (stops a sweep) |
| `$05 lo hi` | frequency change per frame (signed) |
| `$06 lo hi` | pulse width change per frame (signed) |
| `$07 lo hi` | jitter mask (0: none) |
| `$08 p` | crackle: gate off in a frame with the chance p/256 |
| `$09 ctl lo hi` | arpeggio: every second frame this control value and frequency (ctl 0: none) |
| `$80+n` | write the registers and hold them n frames (1-127); slides go on every frame |
