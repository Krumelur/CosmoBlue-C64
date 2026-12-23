"""Automated playthrough of the Moon (chapter 4, #58 to #62) in VICE, from "Moon, here I come!" to the way back.

    make moontest           (all parts at once, about a minute, ports AM_PORT (6580) and up)
    .venv/bin/python tools/moon_test.py note|crank|passage|fed|disco|cola|sauna|slush|home|there

Uses build/cosmoblue_moon.crt (make moon; build/gen must be from that build). Every part starts at the
arrival; what the parts before it do is poked into the game state, so they can run at the same time.
note: the caves up to the note.   crank: the teleporter breaks, the toolbox.   passage: the skeleton, the crack in the crater.
fed: the living Lunolotl gets something to eat, the death and Retry.   disco: the D.J., volume 11.
cola: a glass of Space Cola, the first rock.
sauna: rocks, fungus and infusion.   slush: the floating Lunolotl, death at the puddle, the cold towel.
home: the towel on the teleporter, back to the station, its code page.   there: "Moon, here I come!", the arrival's code page.
Screenshots build/mo_<part>_NN_<tag>.png. Stops with an assert when a room, flag or the bar is wrong.
"""
import json, os, subprocess, sys, time
from PIL import Image
from aftermoon_test import Game, GEN, INV, ITEMS, OWNER, ROOM, SH, STATE
TP, PA, ST, C1, C2 = "MoonTeleporter", "MoonPartyArea", "MoonStorageTunnel", "MoonSecretCave1", "MoonSecretCave2"
OBJ = {"Icicle": "MessHall/Icicle", "Crank": TP + "/Crank", "Fungus": C1 + "/Fungus", "FrozenTowel": C2 + "/FrozenTowel",
       "RockTeleporter": TP + "/Rock"}
ALWAYS = ["Badge", "Towel", "Clip", "Uniform", "ZeroGummiesBag"]


class Moon(Game):
    CRT, SHOTS = "build/cosmoblue_moon.crt", "mo"

    def at(self, obj):
        """A place on the picture of the object that no other one covers."""
        rn = list(SH)[self.v.peek(ROOM)[0]]
        j = json.load(open(f"{GEN}{rn}/s{SH[rn]}/base_room.json"))
        def dots(n):
            im = Image.open(f"{GEN}{rn}/s{SH[rn]}/base_o_{n}.png").convert("RGB").crop((0, 20, 320, 174))
            return {(i % 320, 20 + i // 320) for i, c in enumerate(im.get_flattened_data()) if c != (255, 0, 255)}
        place = {o["name"]: o["origin"] for o in j["objects"]}
        free = dots(obj).difference(*(dots(o["name"]) for o in j["objects"]       # (not its own other states)
                                      if o["is_in_scene"] and o["origin"] != place[obj]))
        cx, cy = (sum(p[k] for p in free) / len(free) for k in (0, 1))
        return min(free, key=lambda p: (p[0] - cx) ** 2 + (2 * (p[1] - cy)) ** 2)

    def flags(self, *names, **values):
        for n in names:
            self.v.poke(STATE[n], 1)
        for n, x in values.items():
            self.v.poke(STATE[n], x)

    def have(self, *names):
        """Exactly these things in the bar (the arrival's are the player's already)."""
        self.v.poke(INV, *map(ITEMS.index, names))
        self.v.poke(0x5a, len(names))
        for n in names:
            if n in OBJ:
                self.v.poke(OWNER[OBJ[n]], 1)

    def door(self, to, tag=None, keep=False):
        self.do("DoorTo" + to, keep=True)
        self.room(to, tag)
        if not keep:
            self.text()


def note(g):
    g.shot("arrival"); g.text(); g.bar(*ALWAYS, "EmptyGlass")
    g.do("TeleporterFunctional", "hand", tag="not_yet")
    g.do("Toolbox", "hand", tag="toolbox"); g.do("MainSwitch", tag="switch")
    g.do("Rock2", "hand"); g.shot("rock_gone"); g.do("Rock", "hand", tag="only_one"); g.bar(*ALWAYS, "EmptyGlass", "RockTeleporter2")
    g.door(PA, "party"); g.door(ST, "tunnel")
    g.do("Table", "hand", tag="note"); g.check(MOON_HAS_FOUND_NOTE=1)


def crank(g):
    g.text(); g.flags("MOON_HAS_FOUND_NOTE")
    g.do("TeleporterFunctional", "hand", tag="activation"); g.shot("broken"); g.check(MOON_TELEPORTER_BROKEN=1)
    g.do("MainSwitch", "hand", tag="switch")
    g.do("Toolbox", "hand", tag="toolbox"); g.do("Toolbox", "hand", tag="empty"); g.bar(*ALWAYS, "EmptyGlass", "Crank")
    g.do("TeleporterBroken", "Crank", tag="crank")


def passage(g):
    g.text(); g.flags("MOON_HAS_FOUND_NOTE", "MOON_TELEPORTER_BROKEN"); g.have(*ALWAYS, "EmptyGlass", "Crank")
    g.door(PA); g.do("DjBot", "hand", tag="no_mood"); g.door(ST)
    g.do("Skeleton", tag="skeleton"); g.do("Skeleton", "Crank", tag="crumble"); g.shot("open"); g.check(MOON_PASSAGE_OPEN=1)
    g.door(C1, "cave")
    g.do("CraterInactive", "Crank", tag="crack"); g.check(MOON_FOUND_CRATER_CRACK=1)
    g.do("Fungus", "hand"); g.shot("fungus_taken"); g.bar(*ALWAYS, "EmptyGlass", "Crank", "Fungus")


def fed(g):
    g.text(); g.flags("MOON_HAS_FOUND_NOTE", "MOON_TELEPORTER_BROKEN", "MOON_PASSAGE_OPEN", "SEEN_" + PA, "SEEN_" + ST)
    g.have(*ALWAYS, "EmptyGlass", "Crank")
    g.door(PA); g.door(ST); g.door(C1); g.door(C2, "lunolotl")
    assert g.do("Puddle", "hand") == 0                      # it lies in the way: nothing happens
    g.do("Lunolotl", "hand", tag="hand"); g.do("Lunolotl", "Towel", tag="fed"); g.check(LUNOLOTL_FED=1)
    g.do("DoorTo" + C1, tag="sierra"); time.sleep(1.5); g.shot("stuck")
    g.v.click(80, g.v.peek(0x36)[0]); g.room(C2, "retry"); g.text()
    g.check(LUNOLOTL_FED=0); g.bar(*ALWAYS, "EmptyGlass", "Crank")
    g.door(C1)


def disco(g):
    g.text(); g.flags("MOON_HAS_FOUND_NOTE", "MOON_TELEPORTER_BROKEN", "MOON_PASSAGE_OPEN", "MOON_FOUND_CRATER_CRACK", "SEEN_" + ST)
    g.have(*ALWAYS, "EmptyGlass", "Crank")
    g.door(PA); g.do("Speaker2", "hand", tag="silent"); g.do("DjBot", "Uniform", tag="why")
    g.do("DjBot", "hand", tag="white_noise"); g.do("DjBot", "Uniform", tag="antenna"); g.shot("dj")
    g.check(MOON_DJ_FIXED=1, MOON_DJ_STATUS=2)
    g.do("Speaker2", "hand", tag="knob"); time.sleep(1); g.text(); g.check(MOON_DJ_STATUS=3, MOON_CRATER_ACTIVE=1)


def cola(g):
    g.text(); g.flags("MOON_HAS_FOUND_NOTE", "MOON_TELEPORTER_BROKEN", "MOON_PASSAGE_OPEN", "MOON_FOUND_CRATER_CRACK",
                      "MOON_DJ_FIXED", "MOON_CRATER_ACTIVE", "SEEN_" + PA, "SEEN_" + ST, MOON_DJ_STATUS=3)
    g.have("Badge", "Towel", "Clip", "ZeroGummiesBag", "EmptyGlass", "Crank")
    g.door(PA); g.do("SpaceColaDispenser", "EmptyGlass", tag="cola")
    g.bar("Badge", "Towel", "Clip", "ZeroGummiesBag", "GlassOfSpaceCola", "Crank")
    g.do("RockSmall", "hand"); g.shot("rock")
    g.door(ST); g.door(C1, "active"); g.do("CraterActive", "RockParty", tag="one_rock"); g.check(SAUNA_ROCKS=1)


def sauna(g):
    g.text(); g.flags("MOON_HAS_FOUND_NOTE", "MOON_TELEPORTER_BROKEN", "MOON_PASSAGE_OPEN", "MOON_FOUND_CRATER_CRACK",
                      "MOON_DJ_FIXED", "MOON_CRATER_ACTIVE", "SEEN_" + PA, "SEEN_" + ST, MOON_DJ_STATUS=3, SAUNA_ROCKS=3)
    g.have("Badge", "Towel", "Clip", "ZeroGummiesBag", "Crank", "GlassOfSpaceCola", "Fungus")
    g.v.poke(OWNER["MessHall/GlassOfSpaceCola"], 1); g.v.poke(OWNER["MedicalBay/EmptyGlass"], 2)
    g.door(PA, "dj_on"); g.door(ST); g.door(C1)
    g.do("Rock2", "hand"); g.do("CraterActive", "RockCave2", tag="four"); g.shot("filled"); g.check(MOON_CRATER_FILLED=1)
    g.do("CraterFilled", "GlassOfSpaceCola", tag="no_aroma"); g.do("CraterFilled", "Fungus", tag="aroma")
    g.do("CraterFilled", "GlassOfSpaceCola", tag="infusion"); g.check(MOON_SAUNA_BLUR_ENABLED=1)
    time.sleep(1); g.shot("fog"); g.bar("Badge", "Towel", "Clip", "ZeroGummiesBag", "Crank")
    g.do("Rock", "hand"); time.sleep(2); g.shot("fog_rock"); g.bar("Badge", "Towel", "Clip", "ZeroGummiesBag", "Crank", "RockCave")


def slush(g):
    g.text(); g.flags("MOON_HAS_FOUND_NOTE", "MOON_TELEPORTER_BROKEN", "MOON_PASSAGE_OPEN", "MOON_FOUND_CRATER_CRACK",
                      "MOON_DJ_FIXED", "MOON_CRATER_ACTIVE", "MOON_CRATER_FILLED", "FUNGUS_IS_ON_CRATER",
                      "MOON_SAUNA_BLUR_ENABLED", "SEEN_" + PA, "SEEN_" + ST, "SEEN_" + C1, MOON_DJ_STATUS=3, SAUNA_ROCKS=4)
    g.have("Badge", "Towel", "Clip", "ZeroGummiesBag", "Crank")
    g.door(PA); g.door(ST); g.door(C1, "fog1"); g.door(C2, "high", keep=True); g.text(); g.shot("floating")
    g.do("LunolotlHigh", "hand", tag="high_hand")
    g.do("Puddle", "hand", tag="mum"); time.sleep(1.5); g.shot("frozen")
    g.v.click(80, g.v.peek(0x36)[0]); g.room(C2); g.text()
    g.do("Puddle", "Towel", tag="cool_towel"); g.shot("towel"); g.bar("Badge", "Clip", "ZeroGummiesBag", "Crank", "FrozenTowel")
    g.door(C1, "fog_back")


def home(g):
    g.text(); g.flags("MOON_HAS_FOUND_NOTE", "MOON_TELEPORTER_BROKEN", "SEEN_" + PA)
    g.have("Badge", "Clip", "ZeroGummiesBag", "Crank", "FrozenTowel")
    g.door(PA); g.door(TP, "dark"); g.do("TeleporterBroken", "hand", tag="broken")
    g.do("TeleporterBroken", "FrozenTowel", tag="cooled"); g.shot("works")
    g.check(MOON_HAS_FIXED_TELEPORTER=1, MOON_TELEPORTER_BROKEN=0); g.bar("Badge", "Clip", "ZeroGummiesBag", "Crank")
    g.do("TeleporterFunctional", "hand", tag="lets_go")
    time.sleep(5); g.shot("code"); g.v.fire()
    g.room("SpaceStationTeleporterRoom", "back"); g.text(); g.shot("station"); g.check(SAVE_POINT=6, RETURN_CODE_SHOWN=1)


def there(g):
    g.text(); g.flags("MOON_HAS_FOUND_NOTE", "MOON_HAS_FIXED_TELEPORTER", "RETURN_CODE_SHOWN", "HAS_SAID_BACK_FROM_MOON_MESSAGE")
    g.do("TeleporterFunctional", "hand"); g.room("SpaceStationTeleporterRoom"); g.text()
    g.flags(MOON_HAS_FOUND_NOTE=0, MOON_HAS_FIXED_TELEPORTER=0, MOON_CODE_SHOWN=0, SEEN_MoonTeleporter=0, SAVE_POINT=4)
    g.do("TeleporterOn", "hand", tag="here_i_come")
    time.sleep(5); g.shot("code"); g.v.fire()
    g.room(TP, "arrival"); g.text(); g.check(SAVE_POINT=5, MOON_CODE_SHOWN=1)


PARTS = {f.__name__: f for f in (note, crank, passage, fed, disco, cola, sauna, slush, home, there)}


if __name__ == "__main__":
    part = sys.argv[1]
    if part == "all":
        port = int(sys.argv[2])
        runs = [subprocess.Popen([sys.executable, __file__, p], env={**os.environ, "VICE_PORT": str(port + k)})
                for k, p in enumerate(PARTS)]
        sys.exit(max(abs(r.wait()) for r in runs))
    start, game = time.time(), Moon(part)
    PARTS[part](game)
    game.v.quit()
    print(f"{part}: done, {time.time() - start:.0f} s")
