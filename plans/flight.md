# Flugkarte: Quest-Abgaben

Ziel: auf der Flugkarte stehen die Abgaben fertiger Quests als gelbes „?“ an der echten Stelle des Abgabe-NPCs; der Cursor auf einem „?“ oder einem Flugpunkt nennt die Quests.

Entschieden 20.12. (Artefakt „Hearthpad: Varianten 19.12.“, Seite „Flugkarte: Quest-Abgaben“: A, die Abgaben aber an ihrer echten Stelle statt als Zahl am Flugpunkt).

### S-315 „?“ an der echten Stelle
Beim Öffnen der Flugkarte: für jede fertige Quest im Questlog (Abgabe möglich) den Abgabe-NPC aus `IF.GameData`, umgerechnet nach S-314, als gelbes „?“ auf der Karte; mehrere am selben Ort ein Zeichen. Tooltip (Maus und Pad-Cursor): Quest, NPC. Flugpunkt-Tooltip ergänzt „N quests to hand in nearby“ mit den Quests, deren NPC höchstens ~400 m entfernt steht. Ohne Daten zum NPC kein Zeichen.
- [ ] Check: eine fertige Quest mit bekanntem NPC zeigt ein „?“ an der Stelle, die die Rechnung aus S-314 ergibt; eine unfertige nicht
- [ ] Check: der Tooltip des nächsten Flugpunkts nennt die Quest, ein Flugpunkt weiter als ~400 m nicht
- [ ] Check: ohne Gamepad mit der Maus dieselben Tooltips; kein Taint beim Schließen (Taint-Log)

Decided (21.12.): GameData bekommt `GD.QuestFinisherNpc(questID)` (liest das schon geparste `finishedBy`). Zuerst ein Test im Spiel: zeigt `TAXIMAP_OPENED` TaxiFrame oder FlightMapFrame (Test in `outcomes/S-314.md`), und stimmen die Beispielzahlen (Dughan 0.4524/0.7215, 262/162 px); gebaut wird nur der Weg für das Fenster, das das Spiel zeigt.
Depends on: S-314
Question: wartet auf den Test im Spiel (Sonde im Testpad, Test aus `outcomes/S-314.md`): welches Fenster, ob `a=1, b=0` gilt, ob die Zahlen für Dughan stimmen.
