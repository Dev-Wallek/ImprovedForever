# Erledigt aus `panel.md`

### S-92 Modul und Leiste

- [x] `ImprovedForever_Panel` mit `IF.AddModule`, `P.Add(def)`, Leiste aus eigenen Rahmen, Bausteine nebeneinander (Leiste) oder untereinander (Streifen, Block, Minikarte)
Decided (18.12.): keine Ortswahl, die Leiste sitzt oben (Test 97). Platz und Aussehen legen die Varianten in S-238 fest.
- [x] Maus: Tooltip je Baustein beim Überfahren; Pad: nichts zu bedienen
- [x] `luajit -bl`, Globals-Suche, `luajit tools/loadcheck.lua each` (neues Modul in der Liste); Wegwerf-Check für Reihenfolge, Verschieben, Ausblenden

Depends on: none

### S-93 Bausteine Erfahrung und Geld

- [x] Erfahrung: Stufe, Prozent, Rest bis zur nächsten Stufe, Erholung; auf Höchststufe ausgeblendet (`GameRulesUtil.CanShowExperienceBar`). Tooltip: genaue Zahlen
- [x] Geld: Stand in Gold/Silber/Kupfer wie im Spiel; Einstellung „Gewinn dieser Sitzung“ (ab Login, negativ rot)
- [ ] Im Spiel: Werte stimmen nach Kill, Quest, Kauf, Verkauf, Stufenaufstieg

Depends on: S-92
