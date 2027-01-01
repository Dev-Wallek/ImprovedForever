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
Decided: A week is Monday to Sunday in local time.
Decided: The running week is compared with the same weekdays of the week before; a finished week with the whole week before.
Decided: A source whose data does not reach back to the start of the week before gives no comparison.
Decided: Damage per day is damage dealt per second over that day's fights.
Decided: Best day is the day with the highest loot value; without the Loot module the day with the most gold earned.
Decided: Best item is the one of the highest quality, then of the highest value; longest fight is the longest single fight of the week.
Decided: The numbers are for the current character; "all" covers only finances and loot.
- [ ] Check: Wochen über den Jahreswechsel und die Zeitumstellung haben sieben Tage
- [ ] Check: ohne Loot-Modul kommen die übrigen Werte weiter
- [ ] Check: ein Tag ohne Daten ist leer, nicht null; reicht eine Quelle nicht so weit zurück, fehlt ihr Vergleich

Depends on: ImprovedForever/plans/full-name-keys.md S-374

### S-393 Ansicht im Fenster
Nach dem Entwurf. LB/RB scrollen heute im Tagebuch und brauchen für Ansicht und Woche eine Belegung, die zu den anderen Fenstern passt: Varianten zeigen, der Nutzer wählt.
Decided: The layout is the plan's draft (Entwurf).
Decided: Week view keys: D-pad left/right selects the day, LB/RB changes the week, A opens the selected day in the day view, X switches "all characters" on and off, Y goes to the day view, B closes.
Decided: Day view: Y goes to the week view; LB/RB keep paging and all other keys stay as they are.
Decided: Mouse: clicking a day opens it, arrows change the week, tabs switch Days and Week.
Decided: Money is shown with the game's coin icons; the legend names buttons as the addon does elsewhere.
Decided: Nothing overlaps or leaves the frame; the height is computed from the content.
Question: Welche Variante (A, B oder C) soll gebaut werden? Empfehlung: C, weil sie zum Finanzfenster passt und die Belegung aus dem Entwurf unverändert lässt.

Depends on: S-392

### S-394 Tests im Spiel
Tests in `ForeverTestPad/tests/tests.md` und `next-tests.md`.

Depends on: S-393
