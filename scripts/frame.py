"""The frame of the game (#17, later #20 and the credits): programs in the mini-game
frame (#28) that are not part of a room. The engine starts the main menu at boot
(src/engine/main.s, start: MG_MENU); it shows the original's fake C64 boot screen
first (load_screen.tscn). "Start New Game" returns and the first room loads.
"""
from cbscript import minigame

MENU = minigame("Menu", "menu.s", data="tools/menu_gfx.py")
