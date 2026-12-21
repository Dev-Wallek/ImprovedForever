# Radialmenü „Buffs abbrechen“

Ziel: eine neue Wheel-Art in `ImprovedForever_Wheel`, die eigene Buffs per Pad abbricht (Gestalt, Verstohlenheit, Gottesschild, Eisblock, Aspekt des Geparden …), auch im Kampf. Vorbild ist ControllerPlus' Liste je Klasse; unsere Art füllt sich zusätzlich selbst aus den Buffs, die gerade aktiv sind.

Stand: Wheel-Einträge mit `type = "macro"` laufen als sichere Makros (`Ring.lua`, `macrotext`); eine Art meldet sich mit `Add({ key, order, label, name, max, available, info, about, build })` in `WheelKinds.lua` an, Totems ist das Muster einer Art, die sich selbst füllt. Sichere Attribute lassen sich im Kampf nicht ändern: was der Kreis im Kampf zeigt, steht bei Kampfbeginn fest.

### S-72 Wheel-Art „Cancel buffs“

- Einträge: `/cancelaura <Name>` je Eintrag. Feste Liste je Klasse (Zauber-IDs aus ControllerPlus: Paladin 642, 1022, 498; Magier 11958; Druide 5487, 768, 783; Schamane 2645; Priester 15473; Schurke 1784; Jäger 5118), gegen Forevers Daten geprüft (`python3 tools/sync_forever_data.py --check`), Name aus `GetSpellInfo`; dazu außerhalb des Kampfs die abbrechbaren eigenen Buffs, die gerade aktiv sind.
- Neu gebaut außerhalb des Kampfs bei `UNIT_AURA` des Spielers (gedrosselt) und beim Öffnen; im Kampf bleibt der letzte Stand, ein Eintrag für einen nicht aktiven Buff tut nichts.
- Nicht aktive Einträge der festen Liste grau, aktive hell.

Umgesetzt (Branch `feat/wheel-cancel-buffs`, in `test/all`): beides, Seite „Class“ mit der festen Liste (nur gelernte Zauber, nicht aktive grau), Seite „On you“ mit allen übrigen Buffs. Neu gebaut bei `UNIT_AURA` des Spielers, wenn sich die Buff-Namen geändert haben; im Kampf erst nach dem Kampf (der Ring baut dann neu). Ein Wheel der Art legst du im Wheels-Tab an, eine feste R3-Kombination gibt es nicht. Jede Klasse darf die Art anlegen, auch ohne feste Liste.

- [ ] Außerhalb des Kampfs: Buff wählen bricht ihn ab, der Kreis zeigt ihn danach grau bzw. nicht mehr (Test 90)
- [ ] Im Kampf: Gestalt bzw. Verstohlenheit abbrechen geht ohne `ADDON_ACTION_BLOCKED` (Test 91)
- [x] `luajit -bl`, Globals-Suche, `luajit tools/loadcheck.lua each`
- [x] IDs gegen Forevers SpellName (wago.tools, 1.60.1.71037) geprüft; Ice Block ist dort 11958, nicht 45438 (das Skript prüft Wheel-IDs nicht)
- [x] README, `docs/appboost/features.md`; CHANGELOG beim Release

- [ ] Aus dem Review: „On you“ nimmt jede hilfreiche Aura, auch nicht abbrechbare; prüfen, ob Forever den Filter `"HELPFUL|CANCELABLE"` kennt, dann nur diese
- [ ] Aus dem Review: Druide hat nur Bär, Katze, Reise; Terrorbär (9634), Wassergestalt, Mondkin gegen Forevers Daten prüfen (ersetzt Terrorbär den Bären im Zauberbuch, fällt Bär aus „Class“)
- [ ] Test 91 nennt: eine im Kampf angenommene Gestalt bleibt grau, ihr Eintrag wirkt trotzdem

Depends on: none
