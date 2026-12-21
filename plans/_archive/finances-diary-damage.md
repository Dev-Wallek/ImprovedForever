# Finanzen, Tagebuch und Schaden statt Journal

Ziel: drei getrennte Module mit eigenem Fenster, Schalter und passender Darstellung. Die Buchoptik entfällt.

## Entschieden

- **Finanzen:** Übersicht (Gewinn heute, 7 und 30 Tage, nach Quelle), Verlauf (jede Buchung, filterbar), Items (gekauft, verkauft, Gewinn). Umschaltbar zwischen diesem und allen Charakteren.
- **Tagebuch:** Zeitleiste je Tag mit Quests, Stufen, Orten, Toden und besonderer Beute. Kein Geld, keine erzählten Texte.
- **Schaden:** Liste der Kämpfe, darin Schaden je Zauber und der Vergleich mit dem besten eigenen Kampf.
- Eine Buchungsliste für alles Geld, im Kern. Finanzen und die Statistik im Auktionshaus lesen dieselbe und funktionieren einzeln.

## Phase 1: Geldbuch im Kern

### S-227 Was ist heute gespeichert?
Liest `Ledger.lua`, `Damage.lua`, `Journal.lua`, die eigenen Auktionen und echte SavedVariables: was wird je Tag, Charakter und Auktion gespeichert, wie groß ist es, was davon lässt sich in Buchungen überführen?
- [x] Liste der Quellen von Einnahmen und Ausgaben mit dem Ereignis, an dem jede erkannt wird, und den Lücken (Post, Handel, Einstellgebühr, Reparatur)
- [x] Größe der heutigen Daten und geschätzte Größe von Buchungen für ein Jahr

Depends on: none
Ergebnis: `outcomes/S-227.md`, bestätigt 2026-12-18
Kind: research

### S-228 Form der Buchungen
Offen: Felder einer Buchung (Zeit, Charakter, Quelle, Betrag, Item, Menge, Auktion), wann alte Buchungen zu Tagessummen werden, was mit den bisherigen Tagen geschieht. Vorschlag: einzelne Buchungen 90 Tage, danach Summen je Tag, Quelle und Item.
Decided (18.12.): eine Buchung ist eine Zeichenkette (Zeit, Charakter, Quelle, Betrag, Item, Menge); Münzen von Gegnern je Tag und Ort summiert; Einzelbuchungen 90 Tage, danach Summen je Tag, Quelle und Item; die alten 24 Tage als Tagessummen je Quelle, der Rest als „ungeklärt“ (`outcomes/S-227.md`).
- [x] Form, Aufbewahrung und Übernahme der alten Tage stehen hier

Depends on: S-227
Kind: decision

### S-229 Geldbuch schreiben und lesen
`IF.Ledger` im Kern mit kleiner Schnittstelle: buchen, und Summen je Zeitraum, Quelle, Item und Charakter lesen. Kontoweit gespeichert, damit „alle Charaktere“ geht.
- [x] Check in `tools/loadcheck.lua`: Buchungen über mehrere Tage und Charaktere ergeben die erwarteten Summen, auch nach dem Verdichten
- [x] Kontostand vorher plus Buchungen ergibt den Kontostand nachher; eine Abweichung wird als „ungeklärt“ gebucht, nicht verschluckt

Depends on: S-228

### S-230 Alle Geldquellen anschließen
Beute, Quest, Händler, Reparatur, Post, Handel und die übrigen Quellen aus S-227 buchen ins Geldbuch.
Decided (20.12.): Geld zwischen eigenen Charakteren (Post, Handel) ist eine eigene Quelle „transfer“, beim Sender minus, beim Empfänger plus; über alle Charaktere hebt es sich auf. Rückkauf wird gegen den Verkauf gebucht. Was S-227 nur im Spiel klären kann (Flug, Gildenbank, Friseur), bucht der Run mit der wahrscheinlichsten Erkennung und schreibt sie ins Log; Test im Spiel klärt es.
- [x] Je Quelle ein Check mit nachgestellten Ereignissen
- [ ] Im Spiel: ein Abend, „ungeklärt“ liegt unter 1 % der Bewegungen

Depends on: S-229

### S-231 Auktionen anschließen
Einstellgebühr, Verkauf, Ablauf, Abbruch und Kauf je Auktion, mit Menge und Haus.
Decided (20.12.): der Ausgang einer Verkaufsauktion kommt aus der Post (`GetInboxInvoiceInfo`: Preis, Anteil des Hauses, zurückgegebene Gebühr, Menge), zugeordnet über Item, Menge und Preis, weil die Liste am Auktionshaus Offline-Verkäufe verpasst; die Liste am Auktionshaus bleibt nur für Ablauf und Abbruch.
Decided (20.12., Rückfrage des Runs): (1) ein optionales 7. Feld `house` (A/H/N) nur an Auktionsbuchungen, Teil des Tagesschlüssels beim Verdichten, dazu `filter.house` in `L.Sum`; (2) die grobe Quelle `auction` aus S-230 wird aufgeteilt in `ahdeposit`, `ahsale` (Preis), `ahcut` (Anteil des Hauses, negativ), `ahrefund` (zurückgegebene Gebühr), `ahbuy`, `ahcancel` (Kosten) und `ahexpired` als Buchung über 0 Kupfer mit Item und Menge, so endet jede eingestellte Auktion in genau einem Ausgang; (3) offene Auktionen in `IF.db.ledger.a[auctionID] = "char;house;item;qty;unitPrice;deposit;endsAt"` bis zu ihrem Ausgang, der Verkaufsbrief wird über Itemname, Menge und Preis zugeordnet. Alte `auction`-Buchungen (S-230, aus S-303 übernommene Tage) bleiben als Altquelle und zählen in Finanzen und AH-Statistik zur Gruppe Auktion; der Rechnungsbrief-Pfad aus S-230 (`LedgerSources.lua`) wird durch die neuen Ausgangsbuchungen ersetzt, damit keine Rechnung doppelt gebucht wird.
- [x] Check: eine eingestellte Auktion endet in genau einem Ausgang, auch wenn sie offline verkauft wurde
- [x] Teilverkäufe einer Ware zählen mit ihrer Menge

Depends on: S-229

## Phase 2: Fenster

### S-303 Alte Journal-Tage ins Geldbuch übernehmen
Die 24 alten Tage als Tagessummen je Quelle in `IF.db.ledger.d`, der Rest als „ungeklärt“ (Entscheidung zu S-228, `outcomes/S-227.md`).
Decided (20.12.): die Fixture kommt aus den echten SavedVariables (`wow_addons/../../WTF/Account/*/93/*/SavedVariables/ImprovedForever.lua`, nur lesen), gekürzt auf die nötigen Felder, Charakter- und Spielernamen durch Platzhalter ersetzt; dasselbe gilt für S-305.
- [x] Check in `tools/loadcheck.lua` mit echten Journal-Daten als Fixture: Summe je Tag gleich wie im Journal

Depends on: S-229

### S-232 Varianten für die drei Fenster
Mehrere Varianten je Fenster als Artefakt, mit Pad- und Mausbedienung.
Decided (19.12.): Finanzen C (wie „My trades“: Filter, Summenkopf, Balken je Tag, Liste nach Quelle; A auf einer Quelle zeigt ihre Buchungen), Tagebuch A (Tage links mit Kurzinfo, Zeitleiste rechts), Schaden A (Kämpfe links, Zauber rechts, bester eigener Kampf gegen denselben Gegner als goldene Marke). Artefakt „Hearthpad: Varianten 19.12.“, Seiten S-232. Jedes Fenster ein eigenes Modul mit Schalter, geöffnet über einen Eintrag im IF-Rad und `/if finances`, `/if diary`, `/if damage`.
- [x] Varianten gewählt

Depends on: none
Kind: decision

### S-233 Modul Finanzen
Aufbau wie „My trades“ (S-232 C): Filter All · Earned · Spent, Summenkopf, Balken je Tag, Liste nach Quelle; A auf einer Quelle zeigt ihre Buchungen; ◀▶ 7 Tage, 30 Tage, alles; X schaltet zwischen diesem und allen Charakteren. `IF.Ledger` bekommt dafür einen Leser für einzelne Buchungen (`Entries(from, to, filter)`) für den Verlauf.
- [x] Check: Summenkopf und Liste stimmen mit `IF.Ledger.Sum` überein, für einen und alle Charaktere
- [x] Check: A auf einer Quelle listet genau ihre Buchungen im Zeitraum
- [ ] Längste Quellenliste: nichts ragt über den Rahmen

Depends on: S-230, S-231, S-232

### S-234 Modul Schaden
Ein Kampf = eine Sitzung von Forevers Schadensmesser; gespeichert werden Zeit, Gegner, Dauer, Schaden je Zauber und die Stufe. Die ganze Reise von Stufe 1 bis 60 bleibt sichtbar.
Decided (19.12.): einzelne Kämpfe 30 Tage, danach verdichtet je Stufe und Gegnertyp (Schaden pro Sekunde, Zauber-Anteile, bester Kampf), rund 50 KB je Charakter bis 60. Dazu eine Ansicht „Reise“: Schaden pro Sekunde über die Stufen 1–60.
- [x] Check: ein Kampf älter als 30 Tage landet in der Summe seiner Stufe und seines Gegnertyps, der beste bleibt erhalten
- [x] Check: die Reise zeigt je Stufe einen Wert, auch nach dem Verdichten

Depends on: S-232

### S-235 Modul Tagebuch
Zeitleiste je Tag mit Quests, Stufen, Orten, Toden und Beute ab Qualität „selten“. Liest die Tage aus `IF.charDB.journal`; alte Tage bleiben lesbar, soweit S-227 es hergibt. Aufbau nach S-232 A: Tage links mit Kurzinfo, Zeitleiste rechts.
- [x] Check: ein Tag mit Stufe, Quest, Ort, Tod und blauer Beute zeigt genau diese fünf Einträge in Zeitfolge; graue und grüne Beute fehlen
- [ ] Längster Tag: die Zeitleiste blättert, nichts ragt über den Rahmen

Depends on: S-232

### S-305 Journal-Tage in Tagebuch und Schaden übernehmen
Die Tage aus `IF.charDB.journal` wandern in die Speicher der Module Tagebuch (S-235: Quests, Stufen, Orte, Tode, Beute ab „selten“) und Schaden (S-234: Kämpfe mit Gegner, Dauer, Schaden je Zauber, Stufe; ältere als 30 Tage gleich verdichtet), einmal je Charakter beim Laden, wie S-303 fürs Geld. Das Journal-Feld bleibt bis S-236 unangetastet, damit ein Fehler nichts verliert.
- [x] Check in `tools/loadcheck.lua` mit echten Journal-Daten als Fixture: je Tag gleich viele Einträge je Art im Tagebuch wie im Journal, gleich viele Kämpfe und gleicher Gesamtschaden im Schaden-Speicher
- [x] Ein zweites Laden übernimmt nichts doppelt

Depends on: S-234, S-235

### S-236 Journal und Buchoptik entfernen
`Book.lua` zeichnet heute auch für Wiki, Fishing, Minimap und die Questanzeige. Was sie brauchen, wandert vorher in den Fensterbaukasten des Kerns. `LICENSE-SocialDiary.md` fällt mit dem letzten Code daraus weg.

Vorher wandern die Journal-Tage in die Speicher von Tagebuch und Schaden (S-305, wie S-303 fürs Geld), damit nichts verloren geht.

Mit dem Journal fallen auch `L.Import`, `JOURNAL_SRC`, `JournalDay` und ihr Aufruf beim Login in `ImprovedForever/Ledger.lua` weg, dazu ihr Check und `tools/fixtures/journal-money.lua`, ebenso die Journal-Tests 199–205 und 218–223 in `ForeverTestPad/tests/tests.md` und ihre Zeile in `next-tests.md`.
Decided (20.12.): die Übernahme fällt mit dem Journal weg, auch wenn ein Charakter bis dahin nicht eingeloggt war.
Decided (20.12., Nutzer): die Buchoptik (`Book.lua`) bleibt fürs Wiki vorerst; kein Umzug in den Fensterbaukasten.
Decided (20.12., Nutzer): alte Daten müssen nicht bleiben; das Journal und seine Tage gehen ohne Übernahme (S-305 lief nie im Spiel, sein Import ist mit entfernt). In `test/all` e04cde6. Offen, klein: die Immersion-TOC-Abhängigkeit hat keinen Check; Retarget sticht die alte Touchpad-Migration (LT unten links Journal → Berufe) aus.

Depends on: S-233, S-234, S-235, S-303, S-305
