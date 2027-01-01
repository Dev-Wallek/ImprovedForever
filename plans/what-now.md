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
Decided: The core gets one new file, ImprovedForever/ZoneMap.lua, listed in ImprovedForever.toc after GameData.lua, and it exposes IF.ZoneMap.
Decided: IF.ZoneMap.New(parent, width) returns an independent map object each time, with its own art frame and textures, its height following from the map's art; its Draw(map) draws a UiMap ID's base tiles and explored areas and returns false when the client has no art. Two maps of different widths can be shown at once.
Decided: IF.ZoneMap also holds UiMap(area), the player's area (PlayerArea), ZoneName(area) and Waypoint(spot), with spot = { area, x, y } in map percent; the code moves there from Wiki.lua and is not copied.
Decided: The Wiki's own map window (its frame, pad catcher, Esc, clusters, blue areas, pin and the book stepping aside) stays in WikiMap.lua and uses IF.ZoneMap for the art and the waypoint. What the Wiki shows and does stays the same.
Decided: ImprovedForever_Fishing/CollectionWindow.lua reads UiMap from IF.ZoneMap; the Wiki keeps no forwarding function that nobody calls any more.
Decided: A check in tools/loadcheck.lua covers IF.ZoneMap with the core alone, without the Wiki: UiMap, a waypoint set on the right map, and two maps of different width drawn side by side.
- [ ] Check: das Kartenbild und der Wegpunkt funktionieren ohne geladenes Wiki-Modul
- [ ] Check: die vorhandenen Wiki-Tests sind grün

Depends on: none

### S-406 Daten für das Fenster
`GD.ZoneRound` liefert alles, was das Fenster zeichnet, in einem Durchlauf: die Runde, die Gruppen- und Dungeonquests, den Ortsnamen je Station, Zustand und Erfahrung je Quest.
Decided: This step is logic only, in ImprovedForever/GameData.lua, without a window.
Decided: GD.ZoneRound(area) makes one GD.ZoneQuests pass and returns the stations as its list part as before, plus the fields group and dungeon with ZoneQuests' lists and count, the number of normal quests in the zone.
Decided: Without the player's place or the zone's map it returns nil as before, and nil without QuestieDB.
Decided: Each step of a station also carries state ("log", "ready" or "available"), level and xp of its quest; an unknown xp stays nil.
Decided: Each station also carries its place as a spot { area, x, y } in map percent for the waypoint and the map pin, beside the existing world yards.
Decided: A station's name is the area name from C_MapExplorationInfo.GetExploredAreaIDsAtPosition(uiMapID, CreateVector2D(x, y)) (fractions; returns a list of area IDs or nil) and C_Map.GetAreaInfo(areaID); when the game gives none, it is the name of the station's first quest.
Decided: The existing tests for the round, including the 50 ms limit, stay green.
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
Decided: The module is the folder ImprovedForever_WhatNow with Module.lua and WhatNowWindow.lua, key "whatnow", label "What now?", Dependencies only ImprovedForever, built after the pattern of ImprovedForever_Diary (UI.Window, UI.PadControls, IF.InputLegend, IF.Focus.Switch, Dock, EscapeClose). Every list in the repo that names all modules, such as release or check tools and the README, names it too.
Decided: Its icon is the game's own Interface\Icons\INV_Misc_Map_01; no new texture is added.
Decided: It opens by an action in ImprovedForever/Actions.lua like the Diary's, with a button ImprovedForeverWhatNowToggle, so a wheel slot or a key can run it, and by /if whatnow. No key and no wheel slot is set by default.
Decided: The layout is the draft in the step (variant C): the list on the left, the map on the right with the same numbers as the list, one row per station with its name, its number of quests and its experience as a bar relative to the round's best station; only the picked station shows its quests.
Decided: A quest row shows the game's ? for a turn-in, ! for a pick-up and a dot for an objective, the quest's name and its experience; an unknown experience shows no number.
Decided: Up and down on the D-pad go row by row through stations and the open station's quests; reaching another station opens it and closes the one before. LB and RB jump to the previous and next station. LT and RT pass the pad to the game's window through IF.Focus.Switch as in the Diary.
Decided: After the stations stands one row "Group & dungeon (n)" when there are any; it opens like a station, without a number, a bar or a pin.
Decided: A on a station sets the waypoint at its spot, A on a quest row of a station at the same spot, A on a group or dungeon quest at the quest's first spot; then the window closes. When the waypoint cannot be set, a chat line says so and the window stays open.
Decided: X on a quest row opens the quest's page in the Wiki; on a station row it takes its first quest. Without the Wiki module X does nothing and is not in the legend. B and Esc close.
Decided: The window's size is fixed; the list scrolls and keeps the picked row visible. A test checks with a station of 41 quests and with ten stations that no row stands outside the list's frame, and that list and map do not overlap.
Decided: The picked station's number on the map is lit; numbers are centred on the station's place.
Decided: Mouse: a click on a station opens it, a click on a quest row picks it, the wheel scrolls, the legend's buttons do A and X.
Decided: The round is worked out on opening and, while the window is shown, at most once a second after QUEST_LOG_UPDATE, QUEST_TURNED_IN or ZONE_CHANGED_NEW_AREA; never in OnUpdate. The picked station stays picked when it is still there.
Decided: In combat the window does not open (the Diary's chat line) and closes when combat starts.
Decided: Instead of the list it shows one line: that the QuestieDB addon is needed when it is missing; that the map does not know this place when there is no player position or zone map; that there are no quests here when the zone has none.
Decided: Names too long for their column are cut by the game's own ellipsis, never wrapped.
- [ ] Check: D-Pad geht Zeile für Zeile und klappt die erreichte Station auf, LB/RB springt zur nächsten Station
- [ ] Check: eine Station mit 41 Quests scrollt innerhalb des Rahmens, die Fensterhöhe bleibt gleich
- [ ] Check: A setzt den Pfeil und schließt, X öffnet die Wiki-Seite der Quest und fehlt ohne Wiki-Modul
- [ ] Check: ohne QuestieDB, ohne Quests und ohne Position steht ein Hinweis statt der Liste

Depends on: S-406, S-402

### S-384 Nächste passende Zone
Eine anwählbare letzte Zeile der Liste („Next: Ashenvale   12 quests“), wenn die Zone wenig bietet. A setzt den Pfeil dorthin.
Decided: The zone offers little when it has fewer than 3 normal quests, whatever their state.
Decided: The suggested zone is the nearest other one on the player's continent with at least 5 normal quests the character can take now: not grey, available by the existing check, not group or dungeon, counted by the starters' spawns.
Decided: Nearest is the distance in world yards from the player to the zone's closest such starter; the continent is the first value of C_Map.GetWorldPosFromMapPos. Dungeon areas and areas without a world map do not count.
Decided: GameData.lua gets one function for it that makes a single pass over all quests, not one GD.ZoneQuests call per zone, and it runs only when the zone offers little.
Decided: It is the last row of the list, "Next: <zone>   <n> quests", picked like any other row, without a number, bar or pin. A sets the waypoint at the zone's closest such starter and closes the window; X does nothing on it.
Decided: When the zone has no quests at all, the line that says so stands above the row, and the row can still be picked.
Decided: Without a zone that fits, the row is not there.
- [ ] Check: bei weniger als 3 Quests in der Zone steht die Zeile da, ab 3 fehlt sie
- [ ] Check: genannt wird die nächstgelegene Zone desselben Kontinents mit mindestens 5 annehmbaren Quests, ohne eine solche fehlt die Zeile

Depends on: S-383

### S-385 Tests im Spiel
Tests in `ForeverTestPad/tests/tests.md` und `next-tests.md`.

Depends on: S-384
