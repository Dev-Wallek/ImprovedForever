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
`SearchForItemKeys` für die ganze Merkliste; die Einzelsuche bleibt für Treffer. Die Sonde (01.01.2027) bestätigt es: 1, 10, 50 und 100 Artikel kommen je in einer Anfrage vollständig, meist in 0,2 bis 0,9 s (einmal 3,35 s); 99 Anfragen hintereinander, keine verloren.
Decided: The watchlist asks for the prices of all its stackable goods (commodities) with one C_AuctionHouse.SearchForItemKeys call, at most 100 item keys per call; with more goods the calls take turns.
Decided: Gear (not a commodity) keeps the single search as today and is never in the bulk request.
Decided: Each bulk request counts as one search against the minute limit (SEARCH_LIMIT with SEARCH_RESERVE), and none is sent when A.SearchesInMinute() says the limit is reached.
Decided: The bulk answer is read from AUCTION_HOUSE_BROWSE_RESULTS_UPDATED and C_AuctionHouse.GetBrowseResults() (minPrice, totalQuantity), only while the watchlist waits for its own request.
Decided: A good whose price in the bulk answer is at or under the player's max price, and whose price or quantity differs from the last answer, gets a single search at once; while it stays at or under the max unchanged, a single search at most every 10 seconds.
Decided: The watchlist's sound plays only after the single search confirmed the price, never from the bulk answer alone.
Decided: An item missing from the bulk answer counts as not listed for the watchlist only.
Decided: The Buy tab never reads the watchlist's bulk answer as its own: A.BrowseHouse, BY.Swept and ResultsIn leave it alone, so no other good is counted as gone.
Decided: A Buy list that was still incomplete when the watchlist sent its request is loaded again when the player switches back to the Buy tab.
Decided: Buying stays as it is: only on the last single search's auction, by the player's press.
Decided: No window, text or layout changes.
Decided: tools/loadcheck.lua has checks for: 101 goods make two requests in turn, gear is left out, a hit triggers one single search, an unchanged hit none within 10 seconds, no sound before the single search, and a watchlist answer does not change the Buy tab's list or the kept house prices.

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
- [ ] Im Spiel gelaufen; Ergebnis hier: woran Forever Versionen trennt, getrennt für Vollscan und Liste im Kaufen-Tab

Depends on: S-284
Kind: spike

### S-297 Ausrüstung: Versionen eines Items getrennt
Nur Items mit mehreren Versionen werden nach itemID:Suffix(:Stufe) getrennt, je nach Ergebnis von S-285; Speicherbedarf vorher messen. Getrennt werden Abbild des Scans, Tagespreise und Verkäufe, damit Bargains (S-367) darauf rechnen kann. Ausgangswert am 31.12.: 327.900 Auktionen, davon 121.958 auf 3.693 Ausrüstungen ab grüner Qualität; das Abbild belegt 5,5 MB.
- [x] Check: zwei Versionen eines Items mit verschiedenen Preisen ergeben je einen eigenen niedrigsten Preis
- [x] Speicherbedarf bei einem vollen Haus steht hier
- [x] Die Preisstufen (`A.OfferSteps`, Balken in Kaufen und Verkaufen) je Version getrennt
- [x] `A.Sold` und `A.SaleText` zählen Verkäufe je Version wie `A.Listed`; dann zeigt das Tempo auch bei Ausrüstung wieder die Zeit („yours in“, „one at the lowest price“), die S-273 dort bis dahin weglässt

Befund (31.12., Bonus-IDs aus gespeicherten Item-Links; Lauf im Spiel offen, Test 265): die Version steht als Bonus-ID im Link, `A.Version` liest sie dort. Tagespreis und Verkäufe je Version liegen gepackt in `versions[itemID][Version]`, 14 Tage lang.
Befund (31.12., gespeicherter Vollscan mit 327.900 Auktionen nachgespielt, die Versionen dabei zufällig verteilt, also eine Schätzung): bei bis zu 8 Versionen je Item 24.700 Reihen, nach 14 Tagen etwa 2,5 MB; bei bis zu 30 Versionen 58.100 Reihen und etwa 5,9 MB. Das Abbild wächst von 5,6 auf 6,0 bis 6,5 MB.
Offen: der Preisgraph mischt die Versionen eines Items weiter, und in den normalen Kategorien trägt Ausrüstung mit Versionen kein Schnäppchen-Abzeichen, weil die Zeile dort keine Version kennt.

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
- [x] Check: die drei Tests stehen so in `tests.md`, `TestData.lua` ist neu erzeugt, `live_check` grün

Depends on: S-306

### S-307 Lokal nur die Scans von heute
Sobald Hearthmarket die Preisdaten liefert (`collector.md` S-254: Preis, Absatz pro Tag, Trend je Item und Haus als Lua-Datei), speichert das Auktionsmodul keine eigene Preisgeschichte mehr, nur die Scans des laufenden Tages; Graph, Verkaufstempo und Preisvorschlag lesen die Tage davor aus der Datei von Hearthmarket. Das hält `ImprovedForever_Auction.lua` klein, auch fürs Sync-Repo (`sync-deck.md`).
- [ ] Check: nach einem Tageswechsel liegen nur noch die Scans des neuen Tages im Speicher
- [ ] Check: Graph, Verkaufstempo und Preisvorschlag nennen dieselben Werte wie vorher, wenn die Datei die Tage davor enthält; ohne Datei zeigen sie nur heute, ohne Fehler

Depends on: ImprovedForever/plans/collector.md S-254

## Phase 5: Bargains je Version (Zufallswerte)

Ziel: Bargains findet Ausrüstung, deren Version („of the Monkey“) unter ihrem eigenen Preis steht, und ordnet nach dem Gewinn, der wirklich zu erwarten ist. Bargains wird erweitert, kein eigener Tab.

Non-goal: Preis aus Item-Durchschnitt mal Faktor je Suffix, Beobachtung stapelbarer Ware unter einem Marktpreis, Kapitalanzeige, Kaufen per Mausrad. Der Entzauberwert wartet auf `collector.md` S-350.

### S-366 Neu eingestellt ist nicht verkauft
Am 31.12. nennt der Vollscan bei 4 von 327.900 Auktionen einen Verkäufer. `SoldBetween` erkennt Abbrechen und Neueinstellen nur am Verkäufer, zählt es hier also als Verkauf: 8.000 bis 14.000 verkaufte Ausrüstungen pro Stunde bei 122.000 angebotenen. Ohne Verkäufer gilt eine verschwundene Auktion als neu eingestellt, wenn zugleich eine neue derselben Version und Menge auftaucht; jede neue deckt genau eine verschwundene. Dieselbe Regel nutzt hearthmarket (`replacements` in `internal/market/book.go`).
Decided (31.12.): Das ist die Näherung, solange der Sammler keine Verkäufe je Version liefert (`collector.md` S-371, gelesen in S-372). Der Vollscan kennt keine feste Auktionsnummer, deshalb bleibt sie ungenauer: ein echter Verkauf fällt weg, wenn jemand anderes gerade das Gleiche einstellt.
- [x] Check: verschwunden und dieselbe Version zu anderem Preis neu ergibt keinen Verkauf; verschwunden ohne neue ergibt einen
- [x] Check: zwei verschwundene und eine neue ergeben einen Verkauf; eine neue einer anderen Version zählt nicht als Ersatz
- [x] Die nach der alten Regel gezählten Verkäufe sind gelöscht
- [ ] Verkaufte Ausrüstungen pro Stunde vorher und nachher stehen hier

Befund: vorher 8.200 bis 14.400 pro Stunde; nachher braucht zwei echte Vollscans (Test 331).

Depends on: S-297

### S-367 Bargains je Version
`Bargain` rechnet üblichen Preis, Verkäufe und nächstes Angebot je Version statt je Item; die Zeile nennt das Suffix.
Decided (31.12., Nutzer): Eine Version mit zu wenig Daten (unter 3 Tagen Preise oder 5 Verkäufen) erscheint nicht. Der Durchschnitt des Items ist kein Ersatz.
Fehlt das Suffix nach S-285 in der Liste des Kaufen-Tabs, entstehen Treffer nur aus dem Vollscan (alle 15 Minuten), und die Zeile nennt ihr Alter.
- [x] Check: eine billige Version unter dem Preis einer teuren, aber nicht unter ihrem eigenen, ist kein Schnäppchen
- [x] Check: Kauf und Limit gelten nur für die gezeigte Version, auch wenn eine andere billiger ist
- [x] Check: Items mit nur einer Version und stapelbare Ware ergeben dieselben Schnäppchen wie vorher

Befund (31.12.): mit den gespeicherten Daten findet die neue Rechnung ohne Verkaufschance dieselben 300 Bargains wie die alte. Ausrüstung mit Versionen erscheint erst wieder, wenn 3 Tage Preise und 5 Verkäufe je Version gesammelt sind. Ob die Zeile ein Alter braucht, entscheidet Test 265.

Depends on: S-297, S-366

### S-368 Erwarteter Gewinn mit Verkaufschance und Einstellgebühr
Erwartet = Chance × Verkaufspreis × (1 − Anteil des Hauses) − (1 − Chance) × Einstellgebühr − Kaufpreis. Danach ordnet Bargains.
Decided (31.12., Nutzer): Die Reihenfolge gilt für alle Bargains, nicht nur für Ausrüstung.
Startwert der Chance, nicht gemessen: Verkäufe in 24 beobachteten Stunden durch diese Verkäufe plus das heutige Angebot. S-369 prüft ihn.
Zuerst klären: wie hoch die Einstellgebühr für ein Item ist, das noch nicht in der Tasche liegt (`CalculateItemDeposit` braucht den Platz in der Tasche; das Geldbuch kennt gezahlte Gebühren).
- [x] Darstellung in der Zeile als ASCII-Varianten gezeigt, Nutzer hat gewählt
- [x] Check: ein Item mit hohem Gewinn und seltenen Verkäufen steht hinter einem mit kleinerem Gewinn und sicherem Absatz
- [x] Check: ein erwarteter Verlust erscheint nicht

Decided (31.12., Nutzer): rechts der erwartete Gewinn, darunter Chance als Prozent und Balken; in der Textzeile der Gewinn, wenn alles verkauft wird. Fehlt der Platz, fallen in der Textzeile die letzten Angaben weg; alle Zahlen stehen im Tooltip.

Befund (31.12.): die Einstellgebühr beträgt im Geldbuch 20 % des Händlerpreises (5 Items, kürzeste Laufzeit), so rechnet `Expected`. Längere Laufzeiten sind nicht gemessen. Mit den gespeicherten Daten bleiben 220 von 300 Bargains, bei 80 ist ein Verlust zu erwarten.

Depends on: S-367

### S-369 Trefferquote im Spiel prüfen
20 Treffer mit erwartetem Preis und Chance notieren, kaufen und einstellen; nach 48 Stunden mit den Verkäufen im Geldbuch vergleichen.
- [x] Test steht in `ForeverTestPad/tests/tests.md` und `next-tests.md`
- [ ] Ergebnis steht hier: Anteil verkauft gegen erwartete Chance, erzielter gegen erwarteten Preis

Depends on: S-368
Kind: human

### S-370 Hinweise gegen Ladenhüter
Zwei Hinweise: In Bargains, wenn die Version schon in der Tasche liegt oder eingestellt ist, mit Anzahl. Bei den eigenen Auktionen, wenn eine unterboten ist, der neue Preis aber unter dem Mindestpreis läge: behalten statt abbrechen.
Decided (31.12., Nutzer): in Bargains „you have 2“ in der Textzeile (`A.Mine`: Taschen und eigene Auktionen, ohne Seelengebundenes und Post); bei den eigenen Auktionen „Keep: … is under vendor“ statt „Undercut“, und die Auktion zählt oben nicht als unterboten.
Mindestpreis: `A.Floor` (Händlerpreis plus Anteil des Hauses, Schalter `vendorFloor`), wie beim Preisvorschlag im Verkaufen-Tab. Der Kaufpreis taugt nicht, das Geldbuch bucht ihn nur je itemID und nicht je Version.
- [x] Beide Hinweise als ASCII-Varianten gezeigt, Nutzer hat gewählt
- [x] Check: der Hinweis in Bargains zählt nur dieselbe Version
- [x] Check: unterboten über dem Mindestpreis zeigt weiter „Undercut“, darunter den Hinweis zum Behalten

Depends on: S-367

### S-372 Bargains mit Verkäufen des Sammlers
Bargains nimmt Preis, Absatz und Verkaufschance je Version aus dem Daten-Addon statt aus den eigenen Scans. Die Angebote selbst kommen weiter aus Scan und Liste.
- [ ] Check: Werte des Sammlers gelten, wenn sie da und aktuell sind, sonst die eigenen Scans
- [ ] Check: ohne Daten-Addon kein Fehler

Depends on: S-223, S-368, ImprovedForever/plans/collector.md S-371
