# Nur der letzte niedrigste Preis

„usual“ und „now“ fallen überall weg; überall gilt nur der letzte niedrigste Preis, in Tooltips und außerhalb des Auktionshauses mit Datum und Uhrzeit, wenn er älter als eine Stunde ist. Die Korrektur gegen Lockangebote kommt später mit dem Sammler (`collector.md` S-254).

Decided (21.12., Nutzer): Schnäppchen sind Angebote mindestens 30 % unter dem nächstbilligeren desselben Items, bis der Sammler kommt; „now“ und die TSM-Rechnung fallen weg, alte Tage werden beim Login einmal gekürzt; der Zeitpunkt wird je Item gespeichert; „vs usual“ in My trades fällt weg, der Gewinn in den Tasks rechnet mit dem niedrigsten Preis, Verkaufen bietet nur Undercut, Match und Own price.

### S-333 Trend: woraus?
- [x] Entschieden

Decided (21.12., Nutzer): aus den Tageswerten des niedrigsten Preises, sonst wie heute (letzter Tag gegen den Median der Tage davor, unter 5 % grau); die überarbeitete Form kommt mit dem Sammler.
Depends on: none
Kind: decision

### S-334 Varianten: Preis im Tooltip und außerhalb des Auktionshauses
Tooltip, Wiki, Berufskarte und Tasks: der niedrigste Preis mit Datum und Uhrzeit, wenn älter als eine Stunde, und wie mehrere Häuser stehen. Varianten im Artefakt, der Nutzer wählt.
- [ ] Varianten im Artefakt gezeigt
- [ ] Wahl des Nutzers hier als `Decided:` eingetragen

Depends on: none
Kind: decision

### S-335 Speicher und Kern: nur der niedrigste Preis
Je Tag speichert das Auktionsmodul nur noch niedrigsten Preis und Menge, dazu je Item, wann der niedrigste Preis zuletzt gesehen wurde (eine Zahl pro Item). Die TSM-Rechnung (`A.Market`) und „few“ fallen weg, ebenso `A.MarketPrice`; `A.Price` und `A.UnitNet` liefern den niedrigsten Preis, `A.Price` dazu seinen Zeitpunkt. Wer heute `A.Market` für den Schnitt billiger Ausreißer nutzt (Verkaufen, Detail), nimmt das billigste Angebot. Alte Tageseinträge werden beim Login einmal gekürzt.
- [x] Check (`tools/loadcheck.lua`): ein Scan speichert je Tag „lowest:qty“ und je Item den Zeitpunkt
- [x] Check: ein alter Eintrag „lowest:now:qty:f“ wird beim Login zu „lowest:qty“ gekürzt
- [x] Check: `A.Price` gibt den niedrigsten Preis und seinen Zeitpunkt; `A.UnitNet` den niedrigsten Preis abzüglich Gebühr
- [x] `A.Market`, `A.MarketPrice` und „few“ kommen im Code nicht mehr vor

Depends on: none

### S-336 Schnäppchen: 30 % unter dem nächsten Angebot
Ein Schnäppchen ist ein Angebot mindestens 30 % unter dem nächstbilligeren desselben Items; ein Angebot allein ist nie eins (`ponytail:` bis zum Sammler). Die Vergleiche mit „usual“, „now“ und Trend fallen weg, „Below vendor price“ bleibt.
- [ ] Check: 30 % unter dem nächsten Angebot ist ein Schnäppchen, 29 % nicht
- [ ] Check: ein Item mit nur einem Angebot ist kein Schnäppchen

Question: schon in S-335 gebaut (297fb3b: Auction.lua Against/Bargain gegen das nächstteurere Angebot; Checks in tools/loadcheck.lua 30 %/29 %, ein Angebot allein). Als erledigt markieren?
Depends on: S-335

### S-337 Auktionshaus-Fenster ohne „usual“ und „now“
Verkaufen bietet nur Undercut, Match und Own price; Detail und Graph zeigen nur die Linie des niedrigsten Preises; die Merkliste den niedrigsten Preis; My trades ohne Spalte und Summe „vs usual“; die Texte in den Einstellungen passen dazu.
- [ ] Kein Text im Auktionsmodul nennt „usual“ oder „now“ als Preis
- [ ] Ränder und Abstände der geänderten Zeilen geprüft (keine Lücke, keine Überlappung)

Decided (21.12., Nutzer): ohne Varianten im Artefakt, da nur entfernt wird; was bleibt, rückt zusammen oder wird breiter, der Nutzer prüft im Spiel.
Depends on: S-335, S-336

### S-338 Preis im Tooltip, Wiki, Berufskarte und Tasks
Nach der Variante aus S-334; der Gewinn in den Tasks rechnet mit dem niedrigsten Preis.

Depends on: S-334, S-335

### S-339 Trend aus dem niedrigsten Preis
`A.TrendText` rechnet nach S-333 mit den Tageswerten des niedrigsten Preises.
- [ ] Check: steigende, fallende und gleiche Tageswerte des niedrigsten Preises geben „rising“, „falling“, „steady“

Question: schon in S-335 gebaut (297fb3b: A.TrendText nutzt days[i].lowest; Check in tools/loadcheck.lua rising/falling/steady). Als erledigt markieren?
Depends on: S-333, S-335

### S-340 Tests im Spiel eintragen
Tests für S-335 bis S-339 in `ForeverTestPad/tests/tests.md`, `next-tests.md` nachziehen, Generator laufen lassen.

Depends on: S-336, S-337, S-338, S-339
