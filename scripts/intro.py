"""The intro (#20): a mini-game program (src/minigames/intro.s) with the title picture,
the shuttle, the scroll text and the raster bar of godot/scenes/Intro/, after the
original's fake C64 load screen. The engine starts it at boot, before the main menu
(#17); it starts the music (#72)."""
from cbscript import minigame

INTRO = minigame("Intro", "intro.s", data="tools/intro_gfx.py")
