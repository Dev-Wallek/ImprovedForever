# Erledigt aus `new-features-nov.md`

### S-136 Erinnerung an XP-Boni: wann und was
Auslöser zur Wahl: Erholung voll (150 %), Ausloggen außerhalb von Gasthaus oder Stadt, Erholung aufgebraucht, Bonus aus S-135 abgelaufen oder in der Tasche ungenutzt. „Was tun“ (im Gasthaus oder in der Stadt ausloggen, Camp Tent aufstellen, Essen nutzen …) steht hinter einer Einstellung. Das Camp-Modul zeigt die Vorteile des Lagers schon an (`Scene.lua`): nicht doppelt melden. Ort: Hinweis am Panel-XP-Baustein (`Panel/XP.lua`), Meldung oder beides.
- [x] Auslöser, Texte und Ort entschieden

Entschieden (24.11.): Erholung voll (einmal je Sitzung) und Ausloggen außerhalb von Gasthaus oder Stadt, als Zeile im Chat; der XP-Baustein sagt „(full)“. „Was tun“ hinter „Rested tips“ (aus). Abgelaufene Essens- und XP-Buffs folgen, sobald S-135 ihre IDs kennt.
Depends on: S-135
Kind: decision

### S-145 Tests im Spiel eintragen
Tests zu S-137 bis S-144 in `ForeverTestPad/tests/tests.md`, `next-tests.md` nachziehen.
- [x] Tests 144–154 eingetragen (S-144 folgt mit seinem Bau), `TestData.lua` neu erzeugt
Depends on: S-138, S-140, S-142, S-143
