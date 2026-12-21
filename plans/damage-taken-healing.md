# Schaden erhalten und Heilung

Ziel: das Modul Schaden zeigt neben dem eigenen Schaden auch den erhaltenen (je Angreifer und Zauber) und die Heilung in drei Töpfen (selbst geheilt, andere geheilt, von anderen erhalten) mit Namen und Zaubern, dazu eine Übersicht über alle Kämpfe je Zauber und je Spieler/Monster, nach Stärke sortiert.

Entschieden 21.12. (Nutzer): Modul Schaden erweitern, keine neuen Module. Schaden erhalten je Angreifer und Zauber. Heilung in drei Töpfen mit Namen, Schilde (Absorbs) zählen mit. Speicher wie Schaden: einzelne Kämpfe 30 Tage, danach je Stufe und Gegnertyp verdichtet, die Reise 1–60 auch für die neuen Werte. Übersicht: Zeitraum 7 / 30 Tage und „Gesamt“ (die Verdichtung behält dafür die Top 10 Namen), sortierbar nach Summe oder pro Sekunde. Quelle: Forevers Schadensmesser (`C_DamageMeter`: DamageDone, DamageTaken, HealingDone, Absorbs, EnemyDamageTaken). Neue Felder ohne Übernahme alter Kämpfe.

### S-316 Was der Schadensmesser für Erhaltenes, Heilung und Ziele liefert
Sonde im Testpad, Log in die SavedVariables: nach je einem Kampf solo, einem in der Gruppe mit Heiler und einem mit Selbstheilung, Schild und Heiltrank alles aus DamageDone, DamageTaken, HealingDone, Absorbs und EnemyDamageTaken für den Spieler und die anderen Quellen, mit `combatSpells` und `combatSpellDetails`. Zu klären: Angreifer je Treffer (`creatureName` oder `unitName`), Ziel je Heilzauber, ob fremde Heiler den Spieler als Ziel zeigen, Überheilung, eigener Schaden je Ziel (in der Gruppe nur der eigene), ob Zeit je Zauber oder Name ablesbar ist (für pro Sekunde), welche Werte nach dem Kampf noch geheim sind, ob ein Kampf ohne eigenen Schaden eine Sitzung ist.
- [ ] Check: je Frage oben eine Antwort mit der Logzeile als Beleg
- [ ] Check: Weg benannt, wie „von anderen erhalten“, „selbst geheilt“ und der eigene Schaden je Ziel getrennt gezählt werden, oder warum es nicht geht
- [ ] Check: Sonde und Log-Tabelle danach entfernt

Kind: spike
Depends on: none

### S-317 Ansichten wählen
Varianten im Artefakt nach dem Befund von S-316, gleich gebaut wie das Fenster Schaden (Kampfliste links, Details rechts, Y zur Reise) und nach dem Pad-Modell von Auktionshaus und Einstellungen: Wechsel zwischen Gemacht / Erhalten / Heilung, die drei Töpfe mit Namen (wen, wer, du selbst hervorgehoben), die Übersicht (Gemacht / Erhalten / Heilung gemacht / Heilung erhalten, je Zauber oder je Name, Zeitraum, Sortierung) und die Reise mit den neuen Werten. Der Nutzer wählt.
- [ ] Check: die Wahl steht als `Decided:` in S-321 bis S-324

Wunsch (21.12., Nutzer): Gemacht, Erhalten und Heilung lassen sich gruppieren je Gegner, je Spielzeit und je Stufe, die wir hatten; die Varianten zeigen das mit.
Decided (21.12., Nutzer): Spielzeit als Tage und Wochen (aus der Kampfzeit, keine Sitzungen); je Gegner nach Name, der Gegnertyp (normal, Elite, Boss) als Filter. Gruppen je Gegner und Zeit gibt es nur für die ungefalteten Kämpfe (30 Tage), solange die Verdichtung Name und Zeit nicht behält.
Mitentscheiden (21.12.): wie Kämpfe ohne eigenen Schaden unter „Gemacht“ erscheinen (zeigen, ausblenden oder nur unter „Erhalten“); seit S-318 stehen sie in der Kampfliste als Zeile mit 0 und „No damage dealt.“.

Kind: decision
Decided (21.12., Nutzer): Variante A (Canvas „Hearthpad: Varianten 19.12.“, Seite „Schaden: Gruppieren“): die Kampfliste wird zur Gruppenliste, LT/RT wählt Kampf, Gegner, Tag, Woche oder Stufe; rechts Summe, Zauber und Kämpfe der Gruppe; LB/RB Gemacht, Erhalten, Heilung; X Gegnertyp; A die Kämpfe der Gruppe; Y Reise.
Depends on: S-316

### S-318 Erhaltenen Schaden je Kampf speichern
Der Kampf-String bekommt den erhaltenen Schaden aus DamageTaken je Angreifer (`combatSpellDetails.unitName`) und Zauber (Begleiter über `creatureName`, wie beim eigenen Schaden). Gespeichert wird auch ein Kampf mit erhaltenem, aber ohne eigenen Schaden. Alte Kämpfe ohne das neue Feld bleiben lesbar, keine Übernahme. Laut Forevers `Blizzard_DamageMeter/DamageMeterEntry.lua` trägt jeder Eintrag beim erhaltenen Schaden den Angreifer.
- [x] Check in `tools/loadcheck.lua`: ein Kampf mit Treffern zweier Gegner mit je zwei Zaubern landet je Angreifer und Zauber im Feld, Summen stimmen
- [x] Check: ein Kampf nur mit erhaltenem Schaden wird gespeichert; ein alter Kampf-String liest sich ohne Fehler

Decided (21.12., Nutzer): vor dem Befund von S-316 bauen, Angreifer aus `unitName`, Begleiter über `creatureName`; zeigt S-316 etwas anderes, wird das Format nachgezogen.

Depends on: none

### S-326 Heilung und Ziele je Kampf speichern
Der Kampf-String bekommt die Heilung (HealingDone, Absorbs) je Topf mit Namen und Zaubern und den eigenen Schaden je Ziel (Format nach S-316). Gespeichert wird auch ein Kampf nur mit Heilung, wenn der Schadensmesser ihn als Sitzung führt.
- [ ] Check in `tools/loadcheck.lua`: ein Kampf mit Selbstheilung, Heilung auf einen anderen und Heilung durch einen anderen landet je in seinem Topf, Summen stimmen
- [ ] Check: ein Kampf nur mit Heilung wird gespeichert, soweit S-316 ihn als Sitzung belegt
- [ ] Check in `tools/loadcheck.lua`: alte Kampf-Strings mit 8 und mit 9 Feldern lesen sich weiter; für das 10. Feld steigt die Grenze in `D.Parse` (`#p < 8`) und `Line` schreibt es

Depends on: S-316, S-318

### S-319 Neue Werte verdichten
`D.Compact` verdichtet nach 30 Tagen auch Erhaltenes und Heilung je Stufe und Gegnertyp (Summen, Anteile je Zauber und Topf) und behält je Stufe, Gegnertyp und Art die Top 10 Namen. Die Reise liest die neuen Werte je Stufe.
- [ ] Check in `tools/loadcheck.lua`: ein verdichteter Kampf behält Summen von Erhaltenem und Heilung je Topf und seine Namen unter den Top 10
- [ ] Check: Speicher eines Charakters 1–60 mit Testdaten gemessen, Zuwachs genannt (Schätzung 30–50 KB)
- [ ] Check: `D.Compact` faltet wieder auch Kämpfe mit erhaltenem Schaden; bis dahin bleiben sie ganz (seit 21.12., `da84682`)

Depends on: S-326

### S-320 Summen über alle Kämpfe
Lesefunktion für Zeitraum (7 / 30 Tage / Gesamt) und Art (Gemacht, Erhalten, Heilung gemacht, Heilung erhalten): Listen je Zauber und je Name mit Summe, Anteil, pro Sekunde und Zahl der Kämpfe, sortiert nach Summe oder pro Sekunde; „Gesamt“ nimmt die verdichteten Daten dazu.
- [ ] Check in `tools/loadcheck.lua`: gleiche Summen wie die einzelnen Kämpfe; beide Sortierungen stimmen
- [ ] Check: „Gesamt“ enthält einen verdichteten Kampf

Depends on: S-319

### S-321 Ansicht Schaden erhalten
Nach der Wahl aus S-317: Angreifer und Zauber eines Kampfes.

Decided (21.12., Nutzer): Variante A (Canvas „Hearthpad: Varianten 19.12.“, Seite „Schaden: Gruppieren“): die Kampfliste wird zur Gruppenliste, LT/RT wählt Kampf, Gegner, Tag, Woche oder Stufe; rechts Summe, Zauber und Kämpfe der Gruppe; LB/RB Gemacht, Erhalten, Heilung; X Gegnertyp; A die Kämpfe der Gruppe; Y Reise.
Depends on: S-317, S-318

### S-322 Ansicht Heilung
Nach der Wahl aus S-317: drei Töpfe, Namen und Zauber, Selbstheilung erkennbar.

Decided (21.12., Nutzer): Variante A (Canvas „Hearthpad: Varianten 19.12.“, Seite „Schaden: Gruppieren“): die Kampfliste wird zur Gruppenliste, LT/RT wählt Kampf, Gegner, Tag, Woche oder Stufe; rechts Summe, Zauber und Kämpfe der Gruppe; LB/RB Gemacht, Erhalten, Heilung; X Gegnertyp; A die Kämpfe der Gruppe; Y Reise.
Depends on: S-317, S-326

### S-323 Ansicht Übersicht
Nach der Wahl aus S-317: rechts Zeitraum, eine Taste schaltet Summe / pro Sekunde, du selbst in den Namen hervorgehoben.

Decided (21.12., Nutzer): Variante A (Canvas „Hearthpad: Varianten 19.12.“, Seite „Schaden: Gruppieren“): die Kampfliste wird zur Gruppenliste, LT/RT wählt Kampf, Gegner, Tag, Woche oder Stufe; rechts Summe, Zauber und Kämpfe der Gruppe; LB/RB Gemacht, Erhalten, Heilung; X Gegnertyp; A die Kämpfe der Gruppe; Y Reise.
Depends on: S-317, S-320

### S-324 Reise mit Erhaltenem und Heilung
Nach der Wahl aus S-317.

Decided (21.12., Nutzer): Variante A (Canvas „Hearthpad: Varianten 19.12.“, Seite „Schaden: Gruppieren“): die Kampfliste wird zur Gruppenliste, LT/RT wählt Kampf, Gegner, Tag, Woche oder Stufe; rechts Summe, Zauber und Kämpfe der Gruppe; LB/RB Gemacht, Erhalten, Heilung; X Gegnertyp; A die Kämpfe der Gruppe; Y Reise.
Depends on: S-317, S-319

### S-325 Tests im Spiel eintragen
Tests für S-318 bis S-324 und S-326 in `ForeverTestPad/tests/tests.md`, `next-tests.md` angepasst.

Depends on: S-321, S-322, S-323, S-324
