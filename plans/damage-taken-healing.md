# Schaden erhalten und Heilung

Ziel: das Modul Schaden zeigt neben dem eigenen Schaden auch den erhaltenen (je Angreifer und Zauber) und die eigene Heilung je Zauber, dazu eine Übersicht über alle Kämpfe je Zauber und je Spieler/Monster, nach Stärke sortiert.

Entschieden 21.12. (Nutzer): Modul Schaden erweitern, keine neuen Module. Schaden erhalten je Angreifer und Zauber. Heilung als ein Topf, alles, was der Spieler heilt, je Zauber und ohne Namen (22.12.: der Schadensmesser nennt kein Ziel, S-316); Schilde (Absorbs) zählen mit. Speicher wie Schaden: einzelne Kämpfe 30 Tage, danach je Stufe und Gegnertyp verdichtet, die Reise 1–60 auch für die neuen Werte. Übersicht: Zeitraum 7 / 30 Tage und „Gesamt“ (die Verdichtung behält dafür alle Namen), sortierbar nach Summe oder pro Sekunde. Quelle: Forevers Schadensmesser (`C_DamageMeter`: DamageDone, DamageTaken, HealingDone, Absorbs, EnemyDamageTaken). Neue Felder ohne Übernahme alter Kämpfe.

### S-316 Was der Schadensmesser für Erhaltenes, Heilung und Ziele liefert
Sonde im Testpad, Log in die SavedVariables: nach je einem Kampf solo, einem in der Gruppe mit Heiler und einem mit Selbstheilung, Schild und Heiltrank alles aus DamageDone, DamageTaken, HealingDone, Absorbs und EnemyDamageTaken für den Spieler und die anderen Quellen, mit `combatSpells` und `combatSpellDetails`. Zu klären: Angreifer je Treffer (`creatureName` oder `unitName`), Ziel je Heilzauber, ob fremde Heiler den Spieler als Ziel zeigen, Überheilung, eigener Schaden je Ziel (in der Gruppe nur der eigene), ob Zeit je Zauber oder Name ablesbar ist (für pro Sekunde), welche Werte nach dem Kampf noch geheim sind, ob ein Kampf ohne eigenen Schaden eine Sitzung ist.
- [x] Check: je Frage oben eine Antwort mit der Logzeile als Beleg, oder als offen genannt
- [x] Check: Weg benannt, wie „von anderen erhalten“, „selbst geheilt“ und der eigene Schaden je Ziel getrennt gezählt werden, oder warum es nicht geht

Decided (22.12., Nutzer): kein Gruppenkampf mit fremdem Heiler; Namen anderer Spieler sind nicht wichtig. Die Sonde bleibt bis S-325 (Schild prüfen, zwei Gegner verschiedenen Namens).

Befund (22.12., Priester solo gegen Rasselnde Skorpide, drei Kämpfe; Druide, der ohne Gruppe einen anderen Spieler heilt):
- `combatSpellDetails` ist eine einzelne Struktur, keine Liste (API-Doku `DamageMeterDocumentation.lua`, `DamageMeterEntry.lua:629`). `Taken` in `Damage.lua` läuft mit `ipairs` darüber und findet nie etwas: S-318 speichert im Spiel keinen erhaltenen Schaden; die Attrappe in `tools/loadcheck.lua` ist eine Liste und verdeckt das.
- Erhalten: Angreifer in `unitName` („spell 6603 Angreifen amount=295“, „detail unit=Rasselnder Skorpid … amount=148“). Die Summe steht in `totalAmount` des Zaubers, `amount` der Details kann kleiner sein (hier zwei Skorpide gleichen Namens, zusammen ein Eintrag). Offen: ob zwei verschieden benannte Gegner mit demselben Zauber zwei Einträge ergeben.
- Heilung: Zauber und Summe ja, Ziel nein („spell 439 Heiltrank amount=68“, „detail unit= … amount=0“). Auch bei der Heilung eines anderen Spielers bleibt es leer („spell 5186 Heilende Berührung amount=103“, „detail unit= … amount=0“): selbst und andere geheilt sind nicht trennbar, Heilung von anderen auf den Spieler ist nicht lesbar. `UNIT_COMBAT` und `COMBAT_TEXT_UPDATE` melden sie zwar, ihre Beträge sind laut API-Doku immer geheim. Kein Feld für Überheilung.
- Schild: „type Absorbs=4 sources=0“ in allen Kämpfen, es war aber kein Schild gewirkt: ungeprüft.
- Eigener Schaden je Ziel: `EnemyDamageTaken` je Gegner, der Verursacher in `unitName`, die Summe in `totalAmount` („spell 0 nil amount=238“, „detail unit=Toller Troll … amount=0“); in der Gruppe ungeprüft.
- Pro Sekunde: `amountPerSecond` je Zauber rechnet über die ganze Kampfdauer, keine eigene Zeit je Zauber oder Name.
- Nach dem Kampf war solo nichts geheim. Ein Kampf ohne eigenen Schaden ist eine Sitzung („type DamageDone=0 sources=0“, „type DamageTaken=7 … total=18“), einer nur mit Heilung auch („type HealingDone=2 sources=1 total=103“, kein Gegner, Name der Sitzung leer).

Kind: spike
Depends on: none

### S-317 Ansichten wählen
Varianten im Artefakt nach dem Befund von S-316, gleich gebaut wie das Fenster Schaden (Kampfliste links, Details rechts, Y zur Reise) und nach dem Pad-Modell von Auktionshaus und Einstellungen: Wechsel zwischen Gemacht / Erhalten / Heilung, die drei Töpfe mit Namen (wen, wer, du selbst hervorgehoben), die Übersicht (Gemacht / Erhalten / Heilung gemacht / Heilung erhalten, je Zauber oder je Name, Zeitraum, Sortierung) und die Reise mit den neuen Werten. Der Nutzer wählt.
- [x] Check: die Wahl steht als `Decided:` in S-321 bis S-324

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

### S-342 Erhaltener Schaden kommt im Spiel an
`Taken` in `Damage.lua` liest `combatSpellDetails` als Liste; Forever liefert eine einzelne Struktur je Zauber (S-316), der erhaltene Schaden bleibt darum immer leer. Angreifer ist `combatSpellDetails.unitName`, die Summe `totalAmount` des Zaubers (nicht `amount` der Details). Die Attrappe in `tools/loadcheck.lua` bekommt die echte Form.
Decided: Each combatSpells entry counts its totalAmount under the attacker combatSpellDetails.unitName; entries with the same spell and attacker are added up.
- [x] Check in `tools/loadcheck.lua`: mit einer Struktur statt einer Liste landen zwei Angreifer mit je zwei Zaubern richtig, Summen stimmen; der Test schlägt mit dem Code davor fehl
- [x] Check: ein Zauber mit `totalAmount` 295 und `amount` 148 zählt 295
- [x] Check: ein geheimer Name oder Betrag lässt nur den erhaltenen Teil weg, der Kampf bleibt

Depends on: S-316

### S-326 Heilung und Ziele je Kampf speichern
Der Kampf-String bekommt die eigene Heilung (HealingDone, Absorbs) je Zauber als einen Topf und den eigenen Schaden je Ziel (`EnemyDamageTaken` je Gegner, die Einträge, deren `unitName` der Name des Spielers im Schadensmesser ist, Summe `totalAmount`). Gespeichert wird auch ein Kampf nur mit Heilung.
Decided: The player's own damage per target is keyed by the enemy's name (Plain), enemies with the same name are added up.
Decided: The player's name to match combatSpellDetails.unitName against is read from the meter itself (the combat source with isLocalPlayer), not from UnitName.
Decided: A spell that is in both HealingDone and Absorbs counts once, with the HealingDone amount.
Decided: Until S-319 a fight with healing stays whole past 30 days, like one with damage taken.
Decided: A hidden value in the healing or target part leaves only that part out, the fight is kept.
- [x] Check in `tools/loadcheck.lua`: ein Kampf mit zwei Heilzaubern und einem Schild landet je Zauber im Topf, Summe stimmt; steht der Schild auch in HealingDone, zählt er einmal
- [x] Check in `tools/loadcheck.lua`: der eigene Schaden je Ziel zählt den Schaden eines Gruppenmitglieds nicht mit
- [ ] Check: ein Kampf nur mit Heilung wird gespeichert
- [x] Check in `tools/loadcheck.lua`: alte Kampf-Strings mit 8 und mit 9 Feldern lesen sich weiter; für die neuen Felder steigt die Grenze in `D.Parse` (`#p < 8`) und `Line` schreibt sie

Depends on: S-316, S-318, S-342

### S-319 Neue Werte verdichten
`D.Compact` verdichtet nach 30 Tagen auch Erhaltenes und Heilung je Stufe und Gegnertyp (Summen, Anteile je Zauber) und behält je Stufe und Gegnertyp alle Namen der Ziele und der Angreifer. Die Reise liest die neuen Werte je Stufe.
Decided (22.12., Nutzer): alle Namen statt der Top 10 (ein gestrichener Name verlor seine Summe), jede Liste als ein Text gepackt.
Decided: The folded sums hold damage taken per spell and per attacker name separately, not per spell and attacker pair.
Decided: For every folded spell and name the seconds and the number of the fights it occurred in are kept, so S-320 can give a rate and a fight count.
- [x] Check in `tools/loadcheck.lua`: ein verdichteter Kampf behält die Summen von Erhaltenem und Heilung und alle Namen
- [x] Check: Speicher eines Charakters 1–60 mit Testdaten gemessen, Zuwachs genannt: 9000 Kämpfe, 25 Gegnernamen je Stufe: 272 KB, davon rund 200 KB Zuwachs (12 Namen: 130 KB, 40 Namen: 270 KB)
- [x] Check: `D.Compact` faltet wieder auch Kämpfe mit erhaltenem Schaden; bis dahin bleiben sie ganz (seit 21.12., `da84682`)

Depends on: S-326

### S-320 Summen über alle Kämpfe
Lesefunktion für Zeitraum (7 / 30 Tage / Gesamt) und Art (Gemacht, Erhalten, Heilung): Listen je Zauber und, außer bei Heilung, je Name mit Summe, Anteil, pro Sekunde und Zahl der Kämpfe, sortiert nach Summe oder pro Sekunde; „Gesamt“ nimmt die verdichteten Daten dazu.
Decided: The amount per second of a spell or name is its sum divided by the seconds of the fights it occurred in, not of all fights in the period.
Decided: The kinds are done, taken and healing; healing has a list per spell only, no names.
- [x] Check in `tools/loadcheck.lua`: gleiche Summen wie die einzelnen Kämpfe; beide Sortierungen stimmen
- [x] Check: „Gesamt“ enthält einen verdichteten Kampf

Depends on: S-319

### S-321 Ansicht Schaden erhalten
Das Fenster Schaden bekommt rechts oben die Ansichten „Done“ und „Taken“, je Kampf: „Taken“ zeigt Summe, Angreifer und Zauber des erhaltenen Schadens. Die Gruppenliste kommt mit S-343, „Healing“ mit S-322.

Decided (22.12., Nutzer): LB/RB (Maus: Klick) wechselt zwischen „Done“ und „Taken“; die Zauberliste scrollt mit dem rechten Stick, das Mausrad bleibt; LT/RT bleibt der Fensterwechsel, Y die Reise. Ein Kampf ohne eigenen Schaden steht nur unter „Taken“, einer ohne erhaltenen nur unter „Done“.
Decided (22.12., Nutzer): unter „Taken“ steht jeder Angreifer als Überschrift mit seiner Summe, seine Zauber eingerückt darunter; Namen werden nicht nach Zeichenzahl gekürzt.
Decided: Only the views Done and Taken for a single fight are built; no group list (S-343) and no Healing tab (S-322).
Decided: LB/RB switches between Done and Taken, a mouse click on the tab does too; LT/RT stays the window switch, Y the journey.
Decided: The right stick scrolls the spell list, the mouse wheel still does.
Decided: A fight without own damage is listed under Taken only, a fight without damage taken under Done only.
Decided: The tabs and rows keep the panel's padding and overlap nothing, also with long enemy and spell names.
Decided (22.12., Nutzer): alles in einer Ansicht, das ersetzt „Done“ und „Taken“ als Ansichten (auch in S-343): rechts scrollen die Abschnitte „Done“ (blau), „Taken“ (rot), „Healing“ (grün) und „Fights“ untereinander, leere fehlen, LB/RB springt zwischen ihnen. Die Liste links zeigt jeden Kampf, je Zeile die drei Werte pro Sekunde und einen Balken für den eigenen Schaden. Der Vergleich mit dem besten Kampf steht golden in der Summenzeile von „Done“.
- [x] Check in `tools/loadcheck.lua`: jeder Kampf ist gelistet, ein leerer Abschnitt fehlt, die Zeilen nennen Angreifer, Zauber und Summe
- [x] Check in `tools/loadcheck.lua`: LB/RB springt zwischen den Abschnitten
- [ ] Ränder und Abstände im Spiel geprüft, mit langen Namen

Depends on: S-317, S-318, S-342

### S-343 Kämpfe gruppieren
Statt einer langen Liste einzelner Kämpfe zeigt die Liste links Gruppen: je Gegner, Tag, Woche oder Stufe, oder die einzelnen Kämpfe; rechts Summe, Zauber und Kämpfe der Gruppe, A öffnet die Kämpfe der Gruppe, X filtert den Gegnertyp (normal, Elite, Boss). Gilt für jede Ansicht (Gemacht, Erhalten, Heilung).

Decided (21.12., Nutzer): Variante A (Canvas „Hearthpad: Varianten 19.12.“, Seite „Schaden: Gruppieren“): die Kampfliste wird zur Gruppenliste, LT/RT wählt Kampf, Gegner, Tag, Woche oder Stufe; rechts Summe, Zauber und Kämpfe der Gruppe; LB/RB Gemacht, Erhalten, Heilung; X Gegnertyp; A die Kämpfe der Gruppe; Y Reise.
Decided (22.12., Nutzer): Steuerkreuz links/rechts wählt die Gruppe, nicht LT/RT; LT/RT bleibt der Fensterwechsel.
Decided (22.12., Empfehlung übernommen): das Fenster öffnet nach Gegner und merkt sich danach die gewählte Gruppierung; B geht aus einer geöffneten Gruppe zurück zur Gruppenliste und schließt erst dort das Fenster. Der Gegnertyp steht bei jedem Öffnen wieder auf allen.
Decided (22.12.): verdichtete Kämpfe (älter als 30 Tage) zählen nur bei den Stufen mit, ihr erhaltener Schaden steht unter „Older fights“, weil die Verdichtung Angreifer und Zauber getrennt hält.
- [x] Check in `tools/loadcheck.lua`: Summen je Gegner, Tag, Woche und Stufe, nach Ansicht und Gegnertyp, mit verdichteten Kämpfen
- [x] Check in `tools/loadcheck.lua`: Steuerkreuz links/rechts, A, B und X am Fenster
- [ ] Ränder und Abstände im Spiel geprüft, mit langen Namen, mit Pad und Maus

Depends on: S-317, S-320, S-321, S-326

### S-322 Ansicht Heilung
Nach der Wahl aus S-317: ein Topf, die eigene Heilung je Zauber, ohne Namen.

Decided (22.12., Nutzer): keine eigene Ansicht, sondern der grüne Abschnitt „Healing“ in der gemeinsamen Ansicht (siehe S-321).
- [x] Check in `tools/loadcheck.lua`: Heilung je Zauber für einen Kampf, in den Gruppen auch die verdichtete
- [ ] Ränder und Abstände im Spiel geprüft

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
Tests für S-318 bis S-324, S-326, S-342 und S-343 in `ForeverTestPad/tests/tests.md`, `next-tests.md` angepasst. Mit der Sonde aus S-316 noch zu prüfen: ein Kampf mit Schild (steht er in Absorbs, in HealingDone oder in beiden?) und einer gegen zwei Gegner verschiedenen Namens; danach Sonde und Log-Tabelle entfernen.

Depends on: S-321, S-322, S-323, S-324, S-343
