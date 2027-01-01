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
- [ ] Check: graue und erledigte Quests und solche mit offener Vorquest fehlen
- [ ] Check: Gruppen- und Dungeonquests kommen getrennt zurück
- [ ] Check: ein fehlender Erfahrungswert ist keine Null

Depends on: ImprovedForever/plans/data-sync.md S-376, ImprovedForever/plans/hearthpad-fork.md S-280

### S-382 Runde
Bündelt die Orte zu Stationen und ordnet sie, beginnend beim Spieler.
- [ ] Check: zwei Quests am selben Ort sind eine Station
- [ ] Check: bei ähnlichem Weg kommt die Station mit mehr Erfahrung zuerst
- [ ] Check: eine Abgabe steht nie vor dem Ziel ihrer Quest
- [ ] Rechenzeit in der vollsten Zone steht hier

Depends on: S-381

### S-402 Kartenbild und Wegpunkt für alle Module
Das Zeichnen der Zonenkarte (`WikiMap.lua`) und das Setzen des Wegpunkts (`LB.Waypoint`, `LB.UiMap` in `Wiki.lua`) ziehen in den Kern; die Wiki benutzt sie von dort. Am Verhalten der Wiki ändert sich nichts.
- [ ] Check: das Kartenbild und der Wegpunkt funktionieren ohne geladenes Wiki-Modul
- [ ] Check: die vorhandenen Wiki-Tests sind grün

Depends on: none

### S-383 Fenster
Eigenes Modul, geöffnet über Rad, Taste und `/if`. Karte und Wegpunkt aus S-402, Pad-Steuerung wie im Auktionshaus. Die Taste ist anfangs nicht belegt.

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

Depends on: S-382, S-402

### S-384 Nächste passende Zone
Eine Zeile unten im Fenster, wenn die Zone wenig bietet.

Depends on: S-383

### S-385 Tests im Spiel
Tests in `ForeverTestPad/tests/tests.md` und `next-tests.md`.

Depends on: S-384
