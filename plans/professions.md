# Berufe leveln mit dem Controller

Ziel: drei Dinge zum Rezept, das das Berufsfenster gerade zeigt, in einer Karte daneben (wie SkillUps Tooltip, eigener Code): wie oft herstellen, bis es grau wird, was die Reagenzien kosten (Händler oder Auktion), was der Verkauf bringt (Händler und Auktion). Die Karte nimmt den Controller nicht; das Spielfenster behält ihn.

Vorbild sind Mastercrafts Ideen, nicht sein Code: Mastercraft ist „All rights reserved“, Code und Daten dürfen weder kopiert noch verändert werden. Alle Daten kommen aus unseren Quellen: Forevers Client-Tabellen (wago.tools, `tools/make_library.py`), QuestieDB und unsere Auktionspreise (`IF.Auction.Price`). Aus SkillUp Forever (GPL-3) kommen ebenfalls nur Ideen, kein Code: GPL-Code im MIT-lizenzierten ImprovedForever verhinderte den Upstream zu MarkG. SkillUps Erfahrung, dass Sortieren im Berufsfenster des Spiels mit dem Controller blockiert, bestätigt die Regel unten.

Was es schon gibt und genutzt wird:

- `IF.RecipeData` (`ImprovedForever/RecipeData.lua`): jedes Rezept Forevers mit Beruf, Ergebnis, Rezeptgegenstand und Reagenzien.
- `IF.Tasks`: „N mal herstellen“ wird zur Einkaufsliste (Händler oder Auktionshaus), der Auktions-Tab und der Händler kaufen sie; `TK.Craft` öffnet das Rezept im Spielfenster mit der Anzahl, hergestellt wird mit dessen Knopf.
- `IF.TaskCraft`: ein Fenster neben dem Berufsfenster, das das Pad nimmt; Vorbild für Andocken, L2/R2 und Legende.
- Lehrer: `WorldData.lua` (`trainers`, `trainerSets`, `professionTrainers`) und die Wiki-Seite „was ein Lehrer lehrt“. Die Lehrer stammen aus cMaNGOS (Classic), nicht aus Forever; S-75 prüft sie.
- Preise: `IF.Auction.Price(itemID)` (S-69), Händlerpreise aus `ItemSparse`.

Nicht übernommen: Handwerker-Netz und Gildensuche, Handelschat-Brett, Webseite, Stile, Item-Tracker (die Aufgaben decken ihn ab), Twinks (BagSync), Gewinnseite über alle Berufe (nur pro Rezept, S-76), Sammelberufe (die Minimap mit Beschriftungen und Alarmen deckt sie ab), SkillUps Reiter für hergestellte Ausrüstung und Buffs, die Schätzung für „Working Overtime“.

Regeln: das Berufsfenster des Spiels wird nur gelesen (`IF.Recipes.Shown`), nie verändert; unser Fenster dockt wie `TaskCraft.lua` mit `IF.Focus.Dock(win)` an (das Berufsfenster steht in der oberen Reihe) und wechselt mit `IF.Focus.Switch`; Maus und Tastatur gehen überall mit (CLAUDE.md).

### S-75 Daten: Farben der Rezepte

`SkillLineAbility` hat je Rezept `TrivialSkillLineRankLow` (gelb) und `TrivialSkillLineRankHigh` (grau); grün beginnt in der Mitte dazwischen. Wo orange beginnt (ab welchem Skill ein Rezept lernbar ist), steht dort nicht verlässlich: `MinSkillLineRank` ist bei 2318 von 2590 Rezepten 1 oder 0 (Spell 2330: 1 / 55 / 95). Das kommt aus `WorldData.trainerSkill` (Lehrer, schon generiert) und `RequiredSkillRank` des Rezeptgegenstands (`ItemSparse`). `NumSkillUps` (nur 0 oder 1) und `AcquireMethod` braucht es nicht: Startrezepte stehen in `WorldData.starters`, der Rezeptgegenstand in Feld 4 jeder Zeile.

- [x] `tools/make_library.py` schreibt eine eigene Tabelle `IF.RecipeData.trivial = { [spell] = { gelb, grau } }` und die Lernschwelle der Rezeptgegenstände (`learnRank`); die Zeilen von `recipes` bleiben, wie sie sind (Wiki und `GameData.lua` lesen ihre Reagenzien ab Feld 5)
- [x] Neu erzeugt aus dem aktuellen Build 1.60.1.71037
- [x] Händler-Kaufpreis je Stück (`BuyPrice / VendorStackCount`) aller Reagenzien in `buy`; ob ein Händler es verkauft, sagt QuestieDB (`GameData` vendors)
- [x] Chance auf einen Punkt (`Skill.lua` `PR.Color`, Selbsttest „profession colours“ in `tools/loadcheck.lua`): gelb und grün `(grau − Skill) / (grau − gelb)`, orange 1, grau 0. Sonderfälle: grau = 0 (109 Rezepte) heißt „unbekannt“, gelb über grau (z. B. Spell 22434) wird wie orange bis grau behandelt; beides im Selbsttest
- [x] Ein gesehenes Rezept nimmt seine Farbe aus dem Spiel (`GetRecipeInfo().relativeDifficulty`, laut Forevers API-Doku vorhanden), die Tabellenwerte gelten nur für ungesehene; `/if prof audit` schreibt Abweichungen nach `IF.db.profAudit`
- [ ] Im Spiel: `/if prof audit` in einem Beruf mit gelben und grünen Rezepten (bei Skill 5 war alles orange, 0 Abweichungen), `/reload`, Log lesen; das Log nennt künftig auch die Zahl geprüfter Rezepte
- [ ] `python3 tools/sync_forever_data.py --no-pull` (WorldData zu den 14 geänderten Rezepten, Prüfungen); die Karte braucht WorldData nur für die Lernschwelle (Balkenanfang)

Depends on: none

### S-76 Karte neben dem Berufsfenster

- [x] Rezepte lesen im Kern (`IF.Recipes`: Read, Shown, Craftable), Tasks, TaskCraft und Wiki nutzen es
- [x] `Card.lua`: Farbbalken mit Schwellen und „You: N“, Chance, „about N crafts“ bis grau (`PR.CraftsToGrey`, Selbsttest), „You can make“, Reagenzien mit Preis und Quelle, Summe, Verkauf an Händler und im Auktionshaus mit Gewinn; „?“ ohne Preis
- [x] Öffnet und schließt mit dem Berufsfenster, neu bei Rezeptwahl (`SelectRecipe`-Hook), Taschen, Skill
- [ ] Modul-Icon (`tools/draw_module_icons.py`)
- [ ] Im Spiel: Lage neben dem Fenster, Werte an drei Rezepten (orange, gelb, grau), ohne Auktionsmodul, Taint-Log

Depends on: S-75

## Offene Fragen

- Herstellen bleibt im Spielfenster (dessen Knopf, per Pad bedienbar). Ein eigener Knopf „Herstellen“ bräuchte `C_TradeSkillUI.CraftRecipe` aus Addon-Code; erst mit Taint-Log prüfen, falls gewünscht.
