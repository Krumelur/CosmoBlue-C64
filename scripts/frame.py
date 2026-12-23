"""The frame of the game (#17, later the credits): programs in the mini-game frame (#28)
that are not part of a room. At boot the engine starts the intro (scripts/intro.py:
load screen, then intro), then the main menu (src/engine/main.s, start: MG_MENU).
"Start New Game" returns, the music stops and the first room loads (docs/ENGINE.md,
"Start flow and music").
"""
from cbscript import minigame

MENU = minigame("Menu", "menu.s", data="tools/menu_gfx.py")

# Full-screen question with two answers: death (s.die, #11) and RUN/STOP (#87). The engine
# starts it (run_dialog in src/engine/main.s).
DIALOG = minigame("Dialog", "dialog.s")

# Chapter codes (#10): the page that shows a code (s.chapter_code) and the screen behind
# "Enter Code" in the main menu. One program: SAVE_POINT is 0 only in the menu.
CHAPTER_CODE = minigame("ChapterCode", "chaptercode.s")
