"""The intro (#20): a mini-game program (src/minigames/intro.s) with the title picture,
the shuttle, the scroll text and the raster bar of godot/scenes/Intro/. It is started
from the main menu (#17); the test build `make intro` starts it at boot."""
from cbscript import minigame

INTRO = minigame("Intro", "intro.s", data="tools/intro_gfx.py")
