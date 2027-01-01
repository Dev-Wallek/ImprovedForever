# „What now?“: welche Quest als nächste

Ein eigenes Fenster zeigt für die aktuelle Zone eine kurze Runde aus angenommenen und noch nicht angenommenen Quests, nummeriert in Liste und Karte.

Decided (01.01., Nutzer):
- Aktuelle Zone, dazu ein Hinweis auf die nächste passende Zone.
- Nahe beieinander liegende Quests zuerst; bei ähnlichem Weg entscheidet die Erfahrung. Abgaben sind Stationen. Graue Quests fehlen, Gruppen- und Dungeonquests stehen getrennt darunter.
- Liste links, Karte rechts mit denselben Nummern; Quests am selben Ort sind eine Station; die Erfahrung steht als Balken. A setzt den vorhandenen Pfeil, X zeigt Details, B schließt.
- „~“ steht nur vor Erfahrungswerten, die allein aus Classic bekannt sind.

Ohne das Addon QuestieDB zeigt das Fenster nur einen Hinweis darauf.

### S-381 Auswahl der Quests
Liefert die Quests der Zone mit Zustand (im Log, abgebbar, annehmbar), Ort und Erfahrung. Annehmbar heißt: Stufe, Klasse, Volk und Vorquests passen, und die Quest ist nicht erledigt. Die Prüfungen in `GameData.lua` werden benutzt, nicht nachgebaut.
- [ ] Check: graue und erledigte Quests und solche mit offener Vorquest fehlen
- [ ] Check: Gruppen- und Dungeonquests kommen getrennt zurück
- [ ] Check: ein nur aus Classic bekannter Erfahrungswert ist als solcher markiert, ein fehlender Wert ist keine Null

Depends on: ImprovedForever/plans/data-sync.md S-376, ImprovedForever/plans/hearthpad-fork.md S-280

### S-382 Runde
Bündelt die Orte zu Stationen und ordnet sie, beginnend beim Spieler.
- [ ] Check: zwei Quests am selben Ort sind eine Station
- [ ] Check: bei ähnlichem Weg kommt die Station mit mehr Erfahrung zuerst
- [ ] Check: eine Abgabe steht nie vor dem Ziel ihrer Quest
- [ ] Rechenzeit in der vollsten Zone steht hier

Depends on: S-381

### S-383 Fenster
Eigenes Modul, geöffnet über Rad, Taste und `/if`. Karte, Pfeil und Pad-Steuerung aus dem Bestand.

Depends on: S-382

### S-384 Nächste passende Zone
Eine Zeile unten im Fenster, wenn die Zone wenig bietet.

Depends on: S-383

### S-385 Tests im Spiel
Tests in `ForeverTestPad/tests/tests.md` und `next-tests.md`.

Depends on: S-384
