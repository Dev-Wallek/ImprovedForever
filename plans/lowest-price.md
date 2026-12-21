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
- [x] Varianten im Artefakt gezeigt
- [x] Wahl des Nutzers hier als `Decided:` eingetragen

Decided (21.12., Nutzer): Variante A (Canvas „Hearthpad: Varianten 19.12.“, Seite „Preis: niedrigster mit Zeit“): unter „Auction: lowest“ je Haus eine Zeile, das offene (oder zuletzt offene) zuerst, jeder Preis mit seiner Zeit: unter einer Stunde „18 min“, älter „20.12. 18:40“ (grau). Wiki: „Its lowest price was … at the Alliance house (18 min ago) and … (20.12. 18:40)“. Berufskarte: Zeit nach dem Gewinn. Tasks: je Zutat „auction · <Zeit>“. „Auction: lately“ bleibt.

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
- [x] Check: 30 % unter dem nächsten Angebot ist ein Schnäppchen, 29 % nicht
- [x] Check: ein Item mit nur einem Angebot ist kein Schnäppchen

Decided (21.12., Nutzer): mit S-335 gebaut (297fb3b), erledigt.
Depends on: S-335

### S-337 Auktionshaus-Fenster ohne „usual“ und „now“
Verkaufen bietet nur Undercut, Match und Own price; Detail und Graph zeigen nur die Linie des niedrigsten Preises; die Merkliste den niedrigsten Preis; My trades ohne Spalte und Summe „vs usual“; die Texte in den Einstellungen passen dazu. Dazu die Warnung beim Verkaufen in `A.Suggest` („Lowest is N% under its usual price“: fällt weg) und eine gespeicherte Einstellung `pricing = "market"` (wird zu „undercut“), sowie `Deal()` im Kaufen-Tab („against its usual price“).
- [x] Check (`tools/loadcheck.lua`): eine gespeicherte Einstellung `pricing = "market"` wird zu „undercut“
- [x] Kein Text im Auktionsmodul nennt „usual“ oder „now“ als Preis
- [ ] Ränder und Abstände der geänderten Zeilen geprüft (keine Lücke, keine Überlappung)

Decided (21.12., Nutzer): ohne Varianten im Artefakt, da nur entfernt wird; was bleibt, rückt zusammen oder wird breiter, der Nutzer prüft im Spiel (der Kasten „Ränder und Abstände“ bleibt für diese Prüfung offen; S-340 nimmt ihn auf).
Depends on: S-335, S-336

### S-338 Preis im Tooltip, Wiki, Berufskarte und Tasks
Nach der Variante aus S-334; der Gewinn in den Tasks rechnet mit dem niedrigsten Preis (`usualCost` in `TaskCraft.lua` fällt weg). Auch `ImprovedForever/ItemValue.lua`: die Kommentare zur Junk-Entscheidung nennen den niedrigsten Preis.

Depends on: S-334, S-335

### S-339 Trend aus dem niedrigsten Preis
`A.TrendText` rechnet nach S-333 mit den Tageswerten des niedrigsten Preises.
- [x] Check: steigende, fallende und gleiche Tageswerte des niedrigsten Preises geben „rising“, „falling“, „steady“

Decided (21.12., Nutzer): mit S-335 gebaut (297fb3b), erledigt.
Depends on: S-333, S-335

### S-340 Tests im Spiel eintragen
Tests für S-335 bis S-339 in `ForeverTestPad/tests/tests.md` eintragen und die veralteten umschreiben oder streichen (86, 160, 161, 172, 187, 224, 228, 270, 281: „usual“, „now“, „few“); 224 (Verkaufen) und 228 (My trades Bought) prüfen die Ränder mit den längsten Beträgen (vierstelliges Gold), dazu der Hinweis, dass der Zustand in My auctions leer bleibt, wenn eine Auktion weder verkauft noch unterboten ist, `next-tests.md` nachziehen, Generator laufen lassen.

Entscheidung: „none listed“ steht im Tooltip nicht im Kopf, sondern in der Zeile des offenen Hauses („none listed · last <Preis> <Zeit>“, ohne behaltenen Preis als eigene Zeile); der Test im Spiel sucht es dort.

Depends on: S-336, S-337, S-338, S-339
