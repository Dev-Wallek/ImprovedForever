# Flugkarte: Quest-Abgaben

Ziel: auf der Flugkarte stehen die Abgaben fertiger Quests als gelbes „?“ an der echten Stelle des Abgabe-NPCs; der Cursor auf einem „?“ oder einem Flugpunkt nennt die Quests.

Entschieden 20.12. (Artefakt „Hearthpad: Varianten 19.12.“, Seite „Flugkarte: Quest-Abgaben“: A, die Abgaben aber an ihrer echten Stelle statt als Zahl am Flugpunkt).

### S-315 „?“ an der echten Stelle
Beim Öffnen der Flugkarte: für jede fertige Quest im Questlog (Abgabe möglich) den Abgabe-NPC aus `IF.GameData`, umgerechnet nach S-314, als gelbes „?“ auf der Karte; mehrere am selben Ort ein Zeichen. Tooltip (Maus und Pad-Cursor): Quest, NPC. Flugpunkt-Tooltip ergänzt „N quests to hand in nearby“ mit den Quests, deren NPC höchstens ~400 m entfernt steht. Ohne Daten zum NPC kein Zeichen.
- [x] Check: eine fertige Quest mit bekanntem NPC zeigt ein „?“ an der Stelle, die die Rechnung aus S-314 ergibt; eine unfertige nicht
- [x] Check: der Tooltip des nächsten Flugpunkts nennt die Quest, ein Flugpunkt weiter als ~400 m nicht
- [x] Check: ohne Gamepad mit der Maus dieselben Tooltips; kein Taint beim Schließen: Karte und Tooltips im Spiel bestätigt (23.12.), keine blockierte Aktion im Log; ein Taint-Log wurde nicht aufgenommen

Decided (21.12.): GameData bekommt `GD.QuestFinisherNpc(questID)` (liest das schon geparste `finishedBy`). Zuerst ein Test im Spiel: zeigt `TAXIMAP_OPENED` TaxiFrame oder FlightMapFrame (Test in `outcomes/S-314.md`), und stimmen die Beispielzahlen (Dughan 0.4524/0.7215, 262/162 px); gebaut wird nur der Weg für das Fenster, das das Spiel zeigt.
Depends on: S-314
Befund (23.12., Test 296 in Kalimdor): das Spiel zeigt `TaxiFrame` (`system=1`), `InsetBg` 580 × 580, `GetTaxiMapID()` 1464 für Kalimdor; alle 22 Knoten liegen in beiden Listen gleich, also `a=1, b=0`; das Rechteck 1429 auf 1415 stimmt auf vier Stellen.
Befund: `GetMapPosFromWorldPos` rechnet auf 1464 wie auf 1415. `UiMapAssignment` von Forever (wago.tools, Produkt `wowf`) hat für 1464 ein Welt-Rechteck (X −11870 … 12470, Y −13370 … 10970), und die Weltkoordinaten aller 22 Knoten (`TaxiNodes`) ergeben damit die im Spiel gelesenen Positionen auf fünf Stellen; 1463 (Östliche Königreiche) hat ebenso eines. S-315 kann gebaut werden.
Gebaut (23.12., `ImprovedForever_Map/FlightMap.lua`): das „?“ deckt nie einen Flugpunkt zu. Steht der NPC näher als etwa 17 px an einem (400 Yards sind keine 10 px, also fast jede Stadt), rückt es auf den nächsten freien Platz daneben, wie das Spiel seine Flugpunkte auseinanderschiebt.
