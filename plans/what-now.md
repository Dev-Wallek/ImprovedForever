# „What now?“: welche Quest als nächste

Ein eigenes Fenster zeigt für die aktuelle Zone eine kurze Runde aus angenommenen und noch nicht angenommenen Quests, nummeriert in Liste und Karte.

Decided (01.01., Nutzer):
- Aktuelle Zone, dazu ein Hinweis auf die nächste passende Zone.
- Nahe beieinander liegende Quests zuerst; bei ähnlichem Weg entscheidet die Erfahrung. Abgaben sind Stationen. Graue Quests fehlen, Gruppen- und Dungeonquests stehen getrennt darunter.
- Liste links, Karte rechts mit denselben Nummern; Quests am selben Ort sind eine Station; die Erfahrung steht als Balken. A setzt den vorhandenen Pfeil, X zeigt Details, B schließt.
- Ein fehlender Erfahrungswert bleibt ohne Zahl. Ein Zeichen für Werte, die nur aus Classic stammen, gibt es nicht: QuestieDB mischt beide, im Spiel sind sie nicht zu unterscheiden.
- Das Fenster zeigt eine Zeile je Station; die gewählte Station klappt ihre Quests auf (Variante C).

Ohne das Addon QuestieDB zeigt das Fenster nur einen Hinweis darauf.

### S-381 Auswahl der Quests
Liefert die Quests der Zone mit Zustand (im Log, abgebbar, annehmbar), Ort und Erfahrung. Annehmbar heißt: Stufe, Klasse, Volk und Vorquests passen, und die Quest ist nicht erledigt. Die Prüfungen in `GameData.lua` werden benutzt, nicht nachgebaut.
Decided: This step is logic only, in ImprovedForever/GameData.lua, without a window; S-383 draws it.
Decided: A quest of the zone is one with a place there: an available quest by its starter, a quest in the log by its open objectives, a quest ready to hand in by its finisher. Places come from QuestieDB's spawns, each as zone area ID and map percent.
Decided: Every quest has one state: in the log, ready to hand in, or available.
Decided: All quests of preQuestGroup must be done; one done quest of preQuestSingle is enough; when a quest has both fields, both conditions hold. This is fixed in the existing Available check, so GD.QuestNpc follows it too.
Decided: Available also needs requiredSkill, requiredMinRep, requiredMaxRep and requiredMaxLevel to fit, each only when the quest has it.
Decided: Repeatable quests (specialFlags 1), daily, weekly and monthly quests (questFlags 4096, 32768, 65536) and quests whose zoneOrSort is one of QuestieDB's holiday or event sort keys are never listed as available; a quest already in the log stays listed.
Decided: A quest is grey when GetQuestDifficultyColor(questLevel) is the colour QuestDifficultyColors.trivial; grey quests are left out, also those in the log. A quest whose level is unknown or not above 0 is never grey.
Decided: A dungeon quest is one whose zoneOrSort is a dungeon or one of its alternative areas in QuestieDB's ZoneDB.private.dungeons.
Decided: A group quest is one for which C_QuestLog.GetSuggestedGroupSize gives more than 1 or C_QuestLog.GetQuestTagInfo says isElite or tagID 1 (group); a quest the game says nothing about counts as a normal one.
Decided: A quest is not offered any more once the next one in its chain, or the one a breadcrumb leads to, is taken or done.
Decided: Group and dungeon quests come back in a list of their own, apart from the normal ones.
Decided: Experience is QuestieDB's Support.Get("QuestXP").db[id][2]; a missing value is nil, never 0. Values known only from Classic get no mark.
Decided: Without QuestieDB the function returns nil and raises no error.
- [x] Check: graue und erledigte Quests und solche mit offener Vorquest fehlen
- [x] Check: Gruppen- und Dungeonquests kommen getrennt zurück
- [x] Check: ein fehlender Erfahrungswert ist keine Null

Depends on: ImprovedForever/plans/data-sync.md S-376, ImprovedForever/plans/hearthpad-fork.md S-280

### S-382 Runde
Bündelt die Orte zu Stationen und ordnet sie, beginnend beim Spieler.
Decided: This step is logic only, beside S-381's selection, without a window.
Decided: Places up to 50 yards apart are one station, measured in world yards, not map percent; a place joins a station by its distance to the station's first place.
Decided: A round has at most 10 stations.
Decided: The round starts at the player's position and always looks at the distance from the last station.
Decided: Among the stations that may come next, those up to 25 percent farther away than the nearest one count as a similar way; the one with the most experience of them comes first, at equal experience the nearer one.
Decided: A station's experience is the sum of the known experience of its quests, each quest counted once per station.
Decided: An open item objective takes the places of the NPCs and objects that drop the item, a place to reach its own place.
Decided: An available quest is a pick-up only: its objectives and its turn-in are not in the round until it is accepted.
Decided: A turn-in never stands before its quest's objectives: a quest in the log with open objectives adds its objectives and, after all of them, its turn-in when the finisher is in the zone.
Decided: An objective or finisher with several places takes the one nearest to the point the round has reached, and appears once.
Decided: Only the normal quests are in the round; group and dungeon quests keep their own list.
Decided: A test builds a round from 150 quests with 20 places each and fails above 50 ms; the measured time is not written into the plan by the builder but reported.
- [x] Check: zwei Quests am selben Ort sind eine Station
- [x] Check: bei ähnlichem Weg kommt die Station mit mehr Erfahrung zuerst
- [x] Check: eine Abgabe steht nie vor dem Ziel ihrer Quest
- [x] Rechenzeit in der vollsten Zone steht hier: Undercity mit 66 Quests auf Stufe 60, rund 55 ms je Aufruf von `GD.ZoneRound` oder `GD.ZoneQuests`, gemessen mit den echten QuestieDB-Daten in LuaJIT am PC, nicht im Spiel

Depends on: S-381

### S-402 Kartenbild und Wegpunkt für alle Module
Das Zeichnen der Zonenkarte (`WikiMap.lua`) und das Setzen des Wegpunkts (`LB.Waypoint`, `LB.UiMap` in `Wiki.lua`) ziehen in den Kern; die Wiki benutzt sie von dort. Am Verhalten der Wiki ändert sich nichts.
- [ ] Check: das Kartenbild und der Wegpunkt funktionieren ohne geladenes Wiki-Modul
- [ ] Check: die vorhandenen Wiki-Tests sind grün

Depends on: none

### S-406 Daten für das Fenster
`GD.ZoneRound` liefert alles, was das Fenster zeichnet, in einem Durchlauf: die Runde, die Gruppen- und Dungeonquests, den Ortsnamen je Station, Zustand und Erfahrung je Quest.
- [ ] Check: die Runde und die Gruppen- und Dungeonquests kommen aus einem einzigen Durchlauf über die Quests
- [ ] Check: eine Station trägt den Gebietsnamen, an einem nicht erkundeten Ort den Namen ihrer ersten Quest
- [ ] Check: jede Quest einer Station hat Zustand und Erfahrung, eine unbekannte Erfahrung bleibt leer

Depends on: S-382

### S-383 Fenster
Eigenes Modul, geöffnet über Rad, Taste und `/if`. Karte und Wegpunkt aus S-402, Daten aus S-406, Pad-Steuerung wie im Diary. Die Taste ist anfangs nicht belegt.

```
┌ What now? – Westfall ─────────────────────────┐
│ 1 Sentinel Hill            ▓▓▓▓▓░ │  ┌──────┐ │
│    ? Turn in  The Militia    980  │  │ 2  1 │ │
│    ! New      Red Bandanas   910  │  │   3  │ │
│ 2 Moonbrook      1 quest   ▓▓░░░░ │  └──────┘ │
│ 3 Jangolode      2 quests  ▓▓▓░░░ │           │
│ Group & dungeon (2)               │           │
└───────────────────────────────────────────────┘
```
- [ ] Check: D-Pad geht Zeile für Zeile und klappt die erreichte Station auf, LB/RB springt zur nächsten Station
- [ ] Check: eine Station mit 41 Quests scrollt innerhalb des Rahmens, die Fensterhöhe bleibt gleich
- [ ] Check: A setzt den Pfeil und schließt, X öffnet die Wiki-Seite der Quest und fehlt ohne Wiki-Modul
- [ ] Check: ohne QuestieDB, ohne Quests und ohne Position steht ein Hinweis statt der Liste

Depends on: S-406, S-402

### S-384 Nächste passende Zone
Eine anwählbare letzte Zeile der Liste („Next: Ashenvale   12 quests“), wenn die Zone wenig bietet. A setzt den Pfeil dorthin.
- [ ] Check: bei weniger als 3 Quests in der Zone steht die Zeile da, ab 3 fehlt sie
- [ ] Check: genannt wird die nächstgelegene Zone desselben Kontinents mit mindestens 5 annehmbaren Quests, ohne eine solche fehlt die Zeile

Depends on: S-383

### S-385 Tests im Spiel
Tests in `ForeverTestPad/tests/tests.md` und `next-tests.md`.

Depends on: S-384
