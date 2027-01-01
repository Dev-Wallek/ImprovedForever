# Wochenansicht im Tagebuch

Eine zweite Ansicht im Diary-Fenster fasst eine Kalenderwoche zusammen und vergleicht sie mit der davor.

Decided (01.01., Nutzer): Montag bis Sonntag, blätterbar. Gezeigt wird der aktuelle Charakter, ein Schalter „all“ gilt nur für Finanzen und Loot. Fehlt ein Modul, fehlt nur sein Abschnitt. A auf einem Tag öffnet ihn im Tagebuch.

Entwurf (Werte sind Beispiele):
```
┌ Diary ─ Days [Week] ───────── ◄ 21.–27. Dec ► ────┐
│ Level 21→23 │ Quests 34 ▲8 │ Deaths 3 │ Gold +2g  │
│ GOLD    Mo▂ Tu▅ We  Th▇ Fr▃ Sa█ Su▆               │
│ LOOT    Mo▃ Tu▂ We  Th▅ Fr▂ Sa█ Su▃               │
│ DAMAGE  Mo▅ Tu▅ We  Th▆ Fr▆ Sa▇ Su█  per second   │
│ Best: Sat · Ring of ... · longest fight 1:42      │
└───────────────────────────────────────────────────┘
```

### S-392 Zahlen einer Woche
Sammelt aus Tagebuch, Finanzen, Loot und Schaden je Tag und für die Woche davor; die vorhandenen Auswertungen (`F.Data`, `F.Bars`, `Lo.Data`, `D.Totals`) werden benutzt. Loot reicht 90 Tage zurück, einzelne Kämpfe 30.
- [ ] Check: Wochen über den Jahreswechsel und die Zeitumstellung haben sieben Tage
- [ ] Check: ohne Loot-Modul kommen die übrigen Werte weiter
- [ ] Check: ein Tag ohne Daten ist leer, nicht null; reicht eine Quelle nicht so weit zurück, fehlt ihr Vergleich

Depends on: ImprovedForever/plans/full-name-keys.md S-374

### S-393 Ansicht im Fenster
Nach dem Entwurf. LB/RB scrollen heute im Tagebuch und brauchen für Ansicht und Woche eine Belegung, die zu den anderen Fenstern passt: Varianten zeigen, der Nutzer wählt.

Depends on: S-392

### S-394 Tests im Spiel
Tests in `ForeverTestPad/tests/tests.md` und `next-tests.md`.

Depends on: S-393
