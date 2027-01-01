"""Sync the addon's game data with WoW Forever, and check what's hardcoded.

1. RecipeData.lua (core) and WikiItems.lua (the Wiki's search) rebuilt from
   Forever's own client tables on wago.tools
   (tools/make_library.py: the newest 1.16+ build, whatever product it's
   listed under).
2. NpcData.lua (core) rebuilt: trainers and portraits (tools/make_npc_data.py).
3. The spells written into the code checked against Forever's data: the
   weapon proficiencies, the gamepad bar's drinks.
4. The Lua checks: syntax of the data files, tools/loadcheck.lua.

Usage:
    python tools/sync_forever_data.py            # everything
    python tools/sync_forever_data.py --check    # only the checks (step 3, 4)
"""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOOLS = ROOT / "tools"

sys.path.insert(0, str(TOOLS))


def step(text):
    print(f"\n== {text}", flush=True)


def run(cmd):
    print("$ " + " ".join(str(c) for c in cmd), flush=True)
    done = subprocess.run(cmd, cwd=ROOT)
    if done.returncode != 0:
        raise SystemExit(f"failed: {' '.join(str(c) for c in cmd)}")


# ---------------------------------------------------------------------------
# The checks: what the code names, against Forever's data
# ---------------------------------------------------------------------------
def forever_spell_names():
    import make_library
    build = make_library.forever_build()
    rows = make_library.table("SpellName", build)
    return build, {int(r["ID"]): r["Name_lang"] for r in rows}


def check_code():
    problems = []
    build, names = forever_spell_names()

    # Upgrades: the weapon proficiency spells (type -> spell), by their English names
    src = (ROOT / "ImprovedForever" / "Upgrades.lua").read_text()
    m = re.search(r"WEAPON_SPELLS = \{(.*?)\n\}", src, re.S)
    proficiency = {196: "One-Handed Axes", 197: "Two-Handed Axes", 264: "Bows", 266: "Guns", 198: "One-Handed Maces",
                   199: "Two-Handed Maces", 200: "Polearms", 201: "One-Handed Swords", 202: "Two-Handed Swords",
                   227: "Staves", 15590: "Fist Weapons", 1180: "Daggers", 2567: "Thrown", 5011: "Crossbows", 5009: "Wands"}
    found = {int(sid) for sid in re.findall(r"=\s*(\d+)", m.group(1))} if m else set()
    if found != set(proficiency):
        problems.append(f"Upgrades.lua WEAPON_SPELLS: spells {sorted(found)}, not {sorted(proficiency)}")
    for sid, want_name in proficiency.items():
        if names.get(sid) != want_name:
            problems.append(f"Upgrades.lua WEAPON_SPELLS: spell {sid} is {names.get(sid)!r}, not {want_name!r} ({build})")

    # The gamepad bar: the spells a drink is told by, by their English names
    src = (ROOT / "ImprovedForever_Immersion" / "GamepadBar.lua").read_text()
    m = re.search(r"DRINKS = \{(.*?)\}", src)
    drinks = {430: "Drink", 1249906: "Nutritious Drink"}
    found = {int(sid) for sid in re.findall(r"\d+", m.group(1))} if m else set()
    if found != set(drinks):
        problems.append(f"GamepadBar.lua DRINKS: spells {sorted(found)}, not {sorted(drinks)}")
    for sid, want_name in drinks.items():
        if names.get(sid) != want_name:
            problems.append(f"GamepadBar.lua DRINKS: spell {sid} is {names.get(sid)!r}, not {want_name!r} ({build})")

    return problems


def check_lua():
    for f in ("ImprovedForever/RecipeData.lua", "ImprovedForever/NpcData.lua", "ImprovedForever_Wiki/WikiItems.lua"):
        run(["luajit", "-bl", f, "/dev/null"])
    run(["luajit", "tools/loadcheck.lua", "each"])


def main():
    if "--check" not in sys.argv[1:]:
        step("Recipes: Forever's client tables")
        run([sys.executable, "tools/make_library.py"])
        step("Trainers, portraits")
        run([sys.executable, "tools/make_npc_data.py"])
    step("Hardcoded data against Forever's")
    problems = check_code()
    for p in problems:
        print("  ! " + p)
    print(f"{len(problems)} to look at" if problems else "all found in Forever's data")
    step("Lua checks")
    check_lua()
    step("Changed")
    run(["git", "status", "--short", "--", "ImprovedForever/RecipeData.lua", "ImprovedForever/NpcData.lua",
         "ImprovedForever_Wiki/WikiItems.lua"])
    if problems:
        sys.exit(2)


if __name__ == "__main__":
    main()
