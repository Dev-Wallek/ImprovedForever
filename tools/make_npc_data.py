"""Build NpcData.lua (core): the creatures' looks (for their portraits) and the
trainers of the recipes, which neither QuestieDB nor the client has.

Row formats:
    displays[npcID] = displayID              (the creature's look, for its portrait)
    trainerSets[n]  = "npcID,npcID,..."      (trainers, a list shared by recipes)
    trainers[spellID] = n                    (the trainers who teach a recipe)
    professionTrainers[skillLine] = n        (a profession's trainers: its first
                                              recipes come with the profession)
    trainerSkill[spellID] = rank             (the skill a trainer asks to teach it)
    trainerLevel[spellID] = level            (the level a trainer asks, when it does)
    starters[spellID] = 1                    (recipes learnt with the profession:
                                              SkillLineAbility's AcquireMethod 1)

The creatures' display ids and the trainers come from cMaNGOS's Classic
database (github.com/cmangos/classic-db, GPL-3.0): creature_template's
ModelId1-4, kept only when the client's own CreatureDisplayInfo table has
them, and npc_trainer / npc_trainer_template (through TrainerTemplateId). A
trainer teaches a spell that teaches the recipe (the client's SpellEffect,
LEARN_SPELL); the recipes are RecipeData.lua's. Recipes Forever adds
(none of cMaNGOS's trainers teach them) that no recipe item teaches and that
don't come with the profession are put down to the profession's trainers, at
the skill rank Forever's SkillLineAbility gives. Client tables from wago.tools,
Forever's own build (make_library.py's forever_build).

Usage:
    python tools/make_npc_data.py
"""
import csv
import gzip
import io
import json
import re
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "ImprovedForever" / "NpcData.lua"
CMANGOS_DUMP = "https://raw.githubusercontent.com/cmangos/classic-db/master/Full_DB/ClassicDB_1_12_1_z2815.sql.gz"
WAGO = "https://wago.tools"

# ---------------------------------------------------------------------------
# Creatures' looks: cMaNGOS's creature_template (Entry, ..., ModelId1-4 are
# its 1st and 6th-9th columns), checked against the client's display table
# ---------------------------------------------------------------------------
def fetch(url):
    req = urllib.request.Request(url, headers={"User-Agent": "ImprovedForever-tools"})
    with urllib.request.urlopen(req, timeout=300) as r:
        return r.read()


def sql_rows(statement):
    """The value tuples of one INSERT statement, as lists of raw strings."""
    rows, row, field, quoted, i = [], None, [], False, statement.index("VALUES") + 6
    while i < len(statement):
        c = statement[i]
        if quoted:
            if c == "\\":
                field.append(statement[i + 1])
                i += 1
            elif c == "'":
                quoted = False
            else:
                field.append(c)
        elif c == "'":
            quoted = True
        elif c == "(":
            row, field = [], []
        elif c in ",)" and row is not None:
            row.append("".join(field).strip())
            field = []
            if c == ")":
                rows.append(row)
                row = None
        elif row is not None:
            field.append(c)
        i += 1
    return rows


_builds = {}


def wago_table(name, era=False):
    """A client table from Forever's build; era: from the latest Classic Era
    build (the vanilla spells cMaNGOS's trainers teach, gone from Forever's)"""
    key = "era" if era else "forever"
    if key not in _builds:
        if era:
            _builds[key] = json.loads(fetch(f"{WAGO}/api/builds"))["wow_classic_era"][0]["version"]
        else:
            from make_library import forever_build
            _builds[key] = forever_build()
        print(f"client tables ({key}): build {_builds[key]}")
    build = _builds[key]
    return list(csv.DictReader(io.StringIO(fetch(f"{WAGO}/db2/{name}/csv?build={build}").decode("utf-8"))))


def cmangos():
    """creature_template (entry -> row, its column names) and the trainers'
    rows, from the dump read once."""
    text = gzip.decompress(fetch(CMANGOS_DUMP)).decode("utf-8", errors="replace")
    create = re.search(r"CREATE TABLE `creature_template` \((.*?)\n\)", text, re.S).group(1)
    columns = re.findall(r"^\s+`(\w+)`", create, re.M)
    tables = {"creature_template": [], "npc_trainer": [], "npc_trainer_template": []}
    for line in text.splitlines():
        m = re.match(r"INSERT INTO `(\w+)`", line)
        if m and m.group(1) in tables:
            tables[m.group(1)] += sql_rows(line)
    creatures = {int(r[0]): r for r in tables["creature_template"]}
    return creatures, columns, tables["npc_trainer"], tables["npc_trainer_template"]


def displays(creatures):
    known = {int(r["ID"]) for r in wago_table("CreatureDisplayInfo")}
    found = {}
    for entry, row in creatures.items():
        for model in row[5:9]:
            model = int(float(model or 0))
            if model > 0 and model in known:
                found[entry] = model
                break
    return found


def trainers(creatures, columns, own, shared):
    """recipe spell -> trainer npc ids, profession skill line -> trainer npc ids,
    recipe spell -> the skill rank trainers ask for it (the lowest), recipe spell ->
    the level they ask (the lowest)"""
    recipes = {}
    for spell, skill in re.findall(r"^\[(\d+)\]=\{(\d+),", (ROOT / "ImprovedForever" / "RecipeData.lua").read_text(), re.M):
        recipes[int(spell)] = int(skill)
    teaches = {}
    # (cMaNGOS's trainers teach vanilla's teaching spells: Classic Era's link
    # from them to the recipe, and Forever's own where it has one)
    for row in wago_table("SpellEffect", era=True) + wago_table("SpellEffect"):
        if row["Effect"] == "36" and int(row["EffectTriggerSpell"]) > 0:
            teaches.setdefault(int(row["SpellID"]), []).append(int(row["EffectTriggerSpell"]))
    templates = {}
    for row in shared:
        templates.setdefault(int(row[0]), []).append((int(row[1]), int(row[4] or 0), int(row[5] or 0)))
    template_col = columns.index("TrainerTemplateId")
    taught = {}
    for row in own:
        taught.setdefault(int(row[0]), []).append((int(row[1]), int(row[4] or 0), int(row[5] or 0)))
    for entry, row in creatures.items():
        template = int(row[template_col] or 0)
        if template in templates:
            taught.setdefault(entry, []).extend(templates[template])
    by_recipe, by_skill, rank, level = {}, {}, {}, {}
    for npc, spells in taught.items():
        for spell, needs, minimum in spells:
            for recipe in [spell] + teaches.get(spell, []):
                if recipe in recipes:
                    by_recipe.setdefault(recipe, set()).add(npc)
                    by_skill.setdefault(recipes[recipe], set()).add(npc)
                    rank[recipe] = min(rank.get(recipe, needs), needs)
                    level[recipe] = min(level.get(recipe, minimum), minimum)
    return by_recipe, by_skill, rank, level


def main():
    creatures, columns, own, shared = cmangos()
    by_recipe, by_skill, ranks, levels = trainers(creatures, columns, own, shared)
    abilities = wago_table("SkillLineAbility")
    starter_spells = {int(r["Spell"]) for r in abilities if r["AcquireMethod"] == "1"}
    # (Forever's own recipes: its trainers, by the profession)
    added = 0
    by_item = {int(m[0]): (int(m[1]), int(m[2])) for m in re.findall(
        r"^\[(\d+)\]=\{(\d+),\d+,\d+,(\d+)", (ROOT / "ImprovedForever" / "RecipeData.lua").read_text(), re.M)}
    for r in abilities:
        spell = int(r["Spell"])
        recipe = by_item.get(spell)
        if not recipe or spell in by_recipe or spell in starter_spells or recipe[1] or r["AcquireMethod"] != "0":
            continue
        npcs_ = by_skill.get(recipe[0])
        if not npcs_:
            continue
        by_recipe[spell] = set(npcs_)
        rank = int(r["MinSkillLineRank"] or 0)
        if rank > 0:
            ranks[spell] = rank
        added += 1
    print(f"{added} recipes put down to their profession's trainers")
    looks = displays(creatures)
    # (a list kept once, shared)
    sets, set_index = [], {}
    def shared_set(npcs_):
        key = ",".join(str(n) for n in sorted(npcs_))
        if key not in set_index:
            sets.append(key)
            set_index[key] = len(sets)
        return set_index[key]
    recipe_trainers = {r: shared_set(n) for r, n in by_recipe.items()}
    skill_trainers = {k: shared_set(n) for k, n in by_skill.items()}
    def table(rows):
        return ",".join(f"[{k}]={v}" for k, v in sorted(rows.items()) if v)
    looks_lua = ",".join(f"[{k}]={looks[k]}" for k in sorted(looks))
    OUT.write_text(
        "-- GENERATED by tools/make_npc_data.py: creatures' display ids and the recipes'\n"
        "-- trainers, from cMaNGOS's Classic database (github.com/cmangos/classic-db,\n"
        "-- GPL-3.0) and Forever's client tables (wago.tools). Do not edit by hand.\n"
        "local IF = ImprovedForever\n"
        + f"IF.NpcData = {{\ndisplays = {{ {looks_lua} }},\n"
        + "trainerSets = {\n" + "\n".join(f'"{x}",' for x in sets) + "\n},\n"
        + f"trainers = {{ {table(recipe_trainers)} }},\n"
        + f"professionTrainers = {{ {table(skill_trainers)} }},\n"
        + f"trainerSkill = {{ {table(ranks)} }},\n"
        + f"trainerLevel = {{ {table(levels)} }},\n"
        + "starters = { " + ",".join(f"[{k}]=1" for k in sorted(starter_spells)) + " },\n}\n",
        encoding="utf-8",
    )
    print(f"{len(looks)} looks, {len(recipe_trainers)} recipes with trainers ({len(sets)} trainer lists)"
          f" -> {OUT.name} ({OUT.stat().st_size / 1e3:.0f} KB)")


if __name__ == "__main__":
    main()
