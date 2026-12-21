# Auktionshaus: Kaufen ohne Warten, flüssig, mit eigener Statistik

Ziel: ein Kauf geht sofort, obwohl das angesehene Item laufend aktualisiert wird; Scans und Blättern ruckeln nicht; Einstellungen und die eigene Verkaufsstatistik liegen im Auktionsfenster.

## Befund (aus Code und Log vom 29.11., ohne einen einzigen Kauf darin)

- Eine Anfrage kostet rund 0,65 s: Antwort nach etwa 0,1 s, dann etwa 0,5 s Sperre. Ein Gebot darf in dieser Zeit in der Warteschlange stehen.
- Ein Gebot auf Ausrüstung gilt nur für die zuletzt gesuchte Auktion. Haussuche, Angebotsprüfung, Vorladen, eigene Auktionen und Listen-Suche verdrängen sie; dann meldet `BuyReady()` (`AuctionDetail.lua:363`) „Getting ready…“.
- Forevers API-Doku nennt höchstens 100 Suchen pro Minute. Der heutige Takt kommt allein auf bis zu rund 90.
- `BY.Render()` zeichnet bei jeder Bewegung und bei jedem `ITEM_KEY_ITEM_INFO_RECEIVED` das ganze Fenster neu. `FinishScan` läuft in einem Frame. Die gespeicherten Auktionsdaten sind 7,5 MB groß.

## Entschieden

- Die laufende Suche des fokussierten Items bleibt.
- Zeitbudget beim Scan etwa 4 ms je Frame, neu gezeichnet werden nur geänderte Zeilen.
- Preise aus dem letzten Scan gelten am offenen Auktionshaus; „üblich“ und Absatz kommen vom Sammler.
- Preis im Tooltip und im Wiki: erzielbarer Preis, Absatz pro Tag, Trend, Alter der Daten.
- Alle Einstellungen des Auktionshauses in einem eigenen Tab des Auktionsfensters. Im zentralen Fenster bleiben der Schalter und ein Verweis.
- Kein Auktionsfenster für unterwegs.
- Kein Halten beim Kaufen und Verkaufen; eine Einstellung dafür gibt es nicht. Mit der Maus genügt ein Klick, am Pad R2 halten + A. Die Menge wählt am Pad das Steuerkreuz aus den Stufen der Maus.
- Aussehen nach den Varianten in https://claude.ai/artifact/E4M2n7aF6fspsdzExeHEF6: Kaufen A (Knopfreihe), Verkaufen A (Knöpfe; L1 Menge, R1 Dauer, L2 nächster Abschnitt) mit der Rückfrage beim Abbrechen, Filter B (Leiste links statt der Kategorien, L3) und darüber C nur als Anzeige der aktiven Filter, Einstellungen A (Gruppen mit Erklärung), Meine Verkäufe A (Überblick).
- Ränder: jeder Inhalt endet mit gleichem Abstand innerhalb seines Rahmens, kein Fenster ragt über das Auktionsfenster hinaus, nichts scheint durch, Hinweiszeile und Knöpfe liegen nie auf einer Rahmenlinie. Gilt für S-257 bis S-259, S-221 und S-222.
- Mengenknöpfe je mit Gesamtpreis, ein Klick kauft: zuerst alle Stück zum günstigsten Preis, dann 1, 5, 10, 20 und eine eigene Menge.
- Keine Rückfrage nach Betrag. Nur wenn der Preis in den letzten 500 ms vor dem Druck gesprungen ist, fragt ein Fenster nach: sofort im Fokus, A ja, B nein, mit altem und neuem Preis.
- Ziel beim Kaufen sind Zehntelsekunden: der Druck wartet nur auf die Sperre des Servers, nie auf eine eigene Suche.
- Eigene Auktionen abbrechen: am Pad R2 halten + A, mit der Maus ein Klick mit kurzer Rückfrage (die Gebühr ist sonst verloren), S-258.

## Phase 1: Kaufen

### S-260 Kauftempo im Spiel prüfen
- [ ] Auf einem geöffneten Item 30 s bleiben: das Log (`/if ahprobe`) zeigt keine fremde Anfrage (S-212)
- [ ] 20 Käufe: „Getting ready…“ erscheint nicht; im Log geht nach einem neuen Angebot keine Suche vor dem Gebot raus, und es wird im selben Moment gesendet, in dem der Server wieder annimmt (S-213)
- [ ] Fünf gleiche Auktionen hintereinander, im Takt des Servers (rund 0,6 s je Gebot), keine geht verloren (S-214)

Depends on: S-212, S-213, S-214, S-215
Kind: human

## Phase 1b: Schnäppchen und Merkliste

Entwürfe: https://claude.ai/artifact/8tJt3ZgDa1skZnFPdYqsSH, gewählt Schnäppchen A und Merkliste A. „Below vendor price“, „Bargains“ und Merkliste kaufen nach einer Regel: alles bis zu einem Höchstpreis je Stück, höchstens die eingestellte Menge, höchstens was das Geld hergibt, immer nur einen Artikel je Druck. Nur der Höchstpreis unterscheidet sich. Merkliste für alle Charaktere, gesucht nur bei offenem Tab; ohne „Max buy-in“ zeigt ein Artikel nur Preise.

### S-266 Alle Artikel in einer Anfrage
`SearchForItemKeys` für die ganze Merkliste, nur wenn Test 232 (`/tp probe keys`) es bestätigt; die Einzelsuche bleibt für Treffer.

Depends on: S-265

## Phase 2: Tempo

### S-216 Messen
`/if perf` mit offenem Auktionshaus: Öffnen, Scan, Blättern, 30 s auf einem Item. Dazu der gemeldete Hänger beim Öffnen, und Schnäppchen samt Tooltips auf einem vollen Abbild: die Schnäppchen-Suche (je Item das nächstteurere Angebot) und `A.Latest`/`AcrossHouses` je Tooltip über alle behaltenen Tage. Die Zahlen entscheiden die Reihenfolge der nächsten Schritte.

Depends on: none
Kind: spike

### S-217 Scan im Zeitbudget
Lesen, Vergleichen und Abschluss (`FinishScan`, `RecordSales`) verteilt auf Frames zu je etwa 4 ms.

Depends on: S-216

### S-218 Nur geänderte Zeilen zeichnen
Bewegung, neue Item-Daten und Live-Antworten ändern nur ihre Zeilen statt des ganzen Fensters.

Depends on: S-216

### S-219 Speicher kürzen
Die lange eigene Preisgeschichte entfällt, sobald der Sammler sie liefert. Ohne Sammler bleibt ein kurzer Verlauf, damit das Addon für andere brauchbar ist.

Depends on: S-216, S-223

## Phase 3: Oberfläche

### S-223 Marktdaten des Sammlers lesen
Liest das Daten-Addon des Sammlers (`collector.md`) für Tooltip, Wiki und „üblich“. Fehlt es oder ist es alt, gelten die eigenen Scans, und der Tooltip nennt das Alter.

Depends on: ImprovedForever/plans/collector.md S-254

## Phase 4: Rückmeldungen 18. Dezember

### S-285 Sonde: Versionen von Ausrüstung
29 der 37 Schnäppchen am 18.12. sind Ausrüstung; „now“, „üblich“ und „now von heute“ mischen dort verschiedene Versionen eines Items (Zufallswerte, Stufen). Das Abbild und die Tagespreise speichern nur die itemID. Eine Sonde in ForeverTestPad (`/tp probe`) schreibt für etwa 20 Ausrüstungs-Auktionen weniger Items Link und itemKey (itemLevel, itemSuffix) ins Log.
- [x] Sonde gebaut und als Test in `ForeverTestPad/tests/tests.md` eingetragen (`/tp probe versions`, Test 265)
- [ ] Im Spiel gelaufen; Ergebnis hier: woran Forever Versionen trennt

Depends on: S-284
Kind: spike

### S-297 Ausrüstung: Versionen eines Items getrennt
Nur Items mit mehreren Versionen werden nach itemID:Suffix(:Stufe) getrennt, je nach Ergebnis von S-285; Speicherbedarf vorher messen.
- [ ] Check: zwei Versionen eines Items mit verschiedenen Preisen ergeben je einen eigenen niedrigsten Preis
- [ ] Speicherbedarf bei einem vollen Haus steht hier
- [ ] Die Preisstufen (`A.OfferSteps`, Balken in Kaufen und Verkaufen) je Version getrennt
- [ ] `A.Sold` und `A.SaleText` zählen Verkäufe je Version wie `A.Listed`; dann zeigt das Tempo auch bei Ausrüstung wieder die Zeit („yours in“, „one at the lowest price“), die S-273 dort bis dahin weglässt

Non-goal: eigene Verkäufe (`A.Own`, „you sold for … last …“, die großen Punkte im Graphen über `A.OwnSoldDays`) bleiben je itemID gemischt, solange das Geldbuch nur die itemID bucht.

Depends on: S-285

### S-306 Eigene Auktionen aus dem Geldbuch
Das Auktionsmodul zählt eigene Verkäufe, Käufe und Verluste selbst (`AuctionOwn.lua`: `own`, `mineSold`, `mineBought`, `mineLost`, `mine`), geschätzt aus der Liste am Auktionshaus, die Offline-Verkäufe verpasst; das Geldbuch bucht dieselben Ausgänge seit S-231 aus der Post. „My trades“ (`A.Sales`, `A.Spend`) und die Zahlen je Item (`A.Own`, `A.OwnSoldDays`; Preisvorschlag in `Auction.lua`, eigene Verkäufe im Graphen `AuctionChart.lua`) lesen künftig aus `IF.Ledger` (Auktionsquellen, je Haus).
Decided (20.12.): Empfehlung übernommen, auch die Zahlen je Item kommen aus dem Geldbuch. Die bisherigen Zählerdaten werden einmal ins Geldbuch übernommen (je Tag, Item und Haus, wie S-303), danach fallen die eigenen Zähler weg; Tage, die das Geldbuch schon selbst gebucht hat, werden nicht überschrieben.
Decided (20.12., Nutzer: alte Daten dürfen weg, wenn die Übernahme Aufwand macht): die alten Zähler (`own`, `mineSold`, `mineBought`, `mineLost`, `mine`) werden nicht übernommen, sondern beim Login gelöscht; „My trades“ und `A.Own` lesen nur noch das Geldbuch.
- [x] Check: „My trades“ und `A.Own` stimmen mit `IF.Ledger.Sum` über die Auktionsquellen überein, für ein Haus und alle Charaktere
- [x] Check: nach dem Login sind die alten Zähler leer; „My trades“ zeigt nur Geldbuch-Buchungen
- [x] Check: ein offline verkauftes Angebot zählt als verkauft, nicht als abgelaufen

Decided (21.12., Nutzer): der letzte Verkaufspreis in `A.Own` kommt aus der neuesten `ahsale`-Buchung des Items (Preis durch Menge); nach der Verdichtung (90 Tage) aus der Tagessumme durch Menge.

Depends on: ImprovedForever/plans/finances-diary-damage.md S-231

### S-332 Tests im Spiel für S-306 eintragen
In `ForeverTestPad/tests/tests.md`: Test 175 anpassen („sold“ steigt erst, wenn das Geld aus der Post genommen ist, „expired“ erst bei vollständig angezeigtem Postfach, nicht mehr beim Öffnen des Auktionshauses); bei Test 228 vermerken, dass die alten Zähler nach dem Login weg sind und nur Geldbuch-Buchungen zählen; ein neuer Test für einen Offline-Verkauf (zählt als verkauft, nicht als abgelaufen); `next-tests.md` nachziehen und den Generator laufen lassen.
- [ ] Check: die drei Tests stehen so in `tests.md`, `TestData.lua` ist neu erzeugt, `live_check` grün

Depends on: S-306

### S-307 Lokal nur die Scans von heute
Sobald Hearthmarket die Preisdaten liefert (`collector.md` S-254: Preis, Absatz pro Tag, Trend je Item und Haus als Lua-Datei), speichert das Auktionsmodul keine eigene Preisgeschichte mehr, nur die Scans des laufenden Tages; Graph, Verkaufstempo und Preisvorschlag lesen die Tage davor aus der Datei von Hearthmarket. Das hält `ImprovedForever_Auction.lua` klein, auch fürs Sync-Repo (`sync-deck.md`).
- [ ] Check: nach einem Tageswechsel liegen nur noch die Scans des neuen Tages im Speicher
- [ ] Check: Graph, Verkaufstempo und Preisvorschlag nennen dieselben Werte wie vorher, wenn die Datei die Tage davor enthält; ohne Datei zeigen sie nur heute, ohne Fehler

Depends on: ImprovedForever/plans/collector.md S-254
