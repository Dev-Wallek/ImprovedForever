# Auktionshaus: Rückmeldungen 28. November (S-175 bis S-183)

Ziel: Suche mit der Tastatur des Chat-Moduls funktioniert im AH, Preise kommen schnell und stimmen in Kaufen, Verkaufen und Tooltip überein, das fokussierte Item bleibt live aktuell, Kauf mit einem Druck als Modus, „Below vendor price“ kauft direkt aus der Liste.

Arbeit auf Branch `feat/auction-houses` in einem Klon im Scratchpad, Merge nach `test/all`.

Stand: S-175 bis S-182, S-184, S-185 gebaut (1c242ee, in `test/all` caa43bd), dazu mehrere gleiche Auktionen nacheinander und nichts über Händlerpreis in „Below vendor price“ (205d452), „Below vendor price“/„Bargains“ zwischen Scans aus einem Browse des ganzen Hauses und neu nach jedem Scan (b947c3d, `test/all` 16c759d); Checks grün; Tests im Spiel 178–184 offen. Takt fest 0,66 s (Vorgabe des Nutzers), die Sonde misst trotzdem. S-183 (Leistung) wartet auf `/if perf` und die Sonde; schon drin: `Changed()` nur, wenn sich die Zahlen eines Items ändern. Offen nach Test 177: `buyoutAmount` eigener Auktionen Stück- oder Gesamtpreis (`UnitOf`), ob leere erste Ergebnisse vorkommen (`EMPTY_WAIT`), dann Sonde entfernen und `IF.db.ahLog` leeren. Eigene Zählungen von vor dem Fix sind zu hoch; ob sie gelöscht werden, entscheidet der Nutzer.

## Befunde (Code gelesen, im Spiel noch unbestätigt)

- Tastatur: `BY.Search` (`AuctionBuyClassic.lua:1806`) öffnet `CK.Edit`, der Fänger des AH-Fensters behält aber `EnableGamePadButton(true)`. Beide Rahmen liegen in Strata DIALOG; das AH-Fenster bekommt die Drücke, `BY.Press` verwirft sie bei offener Tastatur (`:2398`), die Tastatur bekommt nichts, auch Circle nicht.
- Suche liegt auf X (`:2455`); Navigator und Forevers Taschen suchen mit Select (`Navigator.lua:235`, PADBACK). `KEYS` (`:2307`) kennt PADBACK nicht.
- Eine Suche ersetzt die laufende (`Auction.lua:1020`): deren Rückruf kommt nie, auch nicht ihr Timeout (Token-Prüfung). Ein Aufrufer bleibt dann auf „Searching…“ / „Checking the auction house…“.
- „Checking“ dauert: `Send` wartet auf `IsThrottledMessageSystemReady`; beim Öffnen belegen Vollscan (`ReplicateItems`, nach 1 s) und `QueryOwnedAuctions` (nach 2 s) die Drossel. Ohne Antwort nach 8 s fragt der Verkaufen-Tab noch einmal (`AuctionSellClassic.lua:551`): bis 16 s, dann „No answer“.
- Antwort zu früh: `ItemResults`/`CommodityResults` nehmen das erste `*_SEARCH_RESULTS_UPDATED` und setzen `search = nil`; spätere `ADDED` gehen verloren. Ist das erste Ereignis leer (Liste geleert, Daten folgen), steht „0 for sale“ im Kaufen-Tab und `A.Record(itemID)` schreibt „none listed“ in den Tooltip. Ob Forever so feuert, klärt die Sonde.
- Auktionen nur mit Gebot fallen aus der Liste (`buyoutAmount > 0`, `Auction.lua:1084`): „none listed“, obwohl welche stehen.
- Verkaufen-Tab nutzt nur seinen eigenen `listingsCache` je Eintrag (`AuctionSellClassic.lua:584`), nie die Suche aus dem Kaufen-Tab (`searched` in `Auction.lua` hält nur Stückpreis und Anzahl, ohne `own`).
- Ergebnisse der Liste (`GetBrowseResults`: `minPrice`, `totalQuantity` je Item) werden nirgends gespeichert: im Kaufen-Tab gesehene Preise fehlen in Tooltip und Verkaufen-Tab.
- Jede Antwort ruft `Changed()` → `IF.ItemValue.Changed()`: leert den ganzen Urteils-Cache, Junk und Destroy bauen neu auf, der Verkaufen-Tab klassifiziert alle Taschen neu. Bei Dauer-Aktualisierung teuer.
- Kauf: Gegenstände über `PlaceBid` (nur auf Auktionen der letzten Suche, `SearchedElsewhere`), Waren über `StartCommoditiesPurchase` + Bestätigung; beides braucht einen Tastendruck (Hardware-Ereignis), das Loslassen von Cross ist einer. Der Tap-Weg existiert schon für „Below vendor price“ (`TapBuys`, `D.buyOnQuote`).
- Auctioneer (Forever-Port) fragt zusätzlich alle 0,25 s die Ergebnisse ab („some clients do not deliver the named search events“, `CoreBuy.lua:254`) und schickt nur, wenn die Drossel frei ist. Forevers eigenes Verkaufsfenster sucht mit `SendSellSearchQuery` auf den Schlüssel aus `GetItemKeyFromItem`, wir mit `MakeItemKey(itemID)`.
- „90 Mal in zwei Minuten“: keine Quelle gefunden; die Sonde misst, wie oft die Drossel eine Suche desselben Items zulässt.

## Schritte

### ~~S-175 Sonde: Suchereignisse und Drossel~~

Abgelöst: die Befunde der Sonde liegen vor und sind in S-210 und S-211 (`auction-rebuild.md`) umgesetzt.

### S-176 Tastatur und Select im AH

Solange `IF.ChatKeyboard.IsOpen()`, gibt das AH-Fenster das Pad ab (Fänger aus, Glow aus) und nimmt es nach dem Schließen zurück. Suche auf Select (PADBACK), Legende „Select Search“, X ist im Listenblick frei.

Depends on: none

### S-177 Suche: eine Warteschlange, Antwort erst vollständig

Eine neue Suche beendet die alte mit `fn(nil)` statt sie zu verschlucken. Antwort erst, wenn die Ergebnisse vollständig sind (Regel nach S-175: leeres erstes `UPDATED` überspringen oder kurz nachwarten); falls Ereignisse fehlen, Abfrage im Takt wie Auctioneer. Auktionen nur mit Gebot zählen als gelistet (ohne Sofortkauf, nicht kaufbar per Tap). Timeout und zweiter Versuch nach den gemessenen Zeiten.

Depends on: S-175

### S-178 Ein Stand je Item für alle Ansichten

`A.Listed(itemID)`: die letzten vollständigen Angebote dieses Besuchs (mit `own`), von Kaufen und Verkaufen geteilt. Listenergebnisse (`minPrice`, `totalQuantity`) zählen als niedrigster Preis für Tooltip und Verkaufen-Tab, nie als „none listed“.

Depends on: S-177

### S-179 Verkaufen: wer sonst anbietet

Unter dem Preis: Anzahl Angebote und Stück, die günstigsten Stufen („12 × 1g · 3 × 1g 2s“, wie `Tiers()` im Kaufen-Tab, dorthin gemeinsam verschoben), eigene markiert.

Depends on: S-178

### S-180 Live-Aktualisierung des fokussierten Items

Item unter Pad-Fokus oder Maus (Kaufen-Liste, Item-Ansicht, Verkaufen-Tab): Suche neu, sobald die Drossel frei ist, höchstens im gemessenen Takt (S-175); Stopp bei Wechsel, Schließen, laufendem Kauf. Preisänderungen ohne Rundum-`Changed()`: nur das Item neu bewerten.

Depends on: S-175, S-177

### S-181 Modus: Kauf mit einem Druck

Einstellung „Buy with one press“ (Standard: halten). Gegenstand: Loslassen kauft; Ware: Preis anfragen, bei gleichem Preis wie geplant sofort bestätigen (vorhandener `buyOnQuote`-Weg), teurer nie. Geld- und Mengenprüfung bleiben.

Depends on: S-177

### S-182 Below vendor price: Kauf aus der Liste, Filter „Affordable“

Cross in der Liste „Below vendor price“ kauft die günstigste Auktion (Ware: 1 Stück), wenn sie unter dem Händlerpreis liegt und das Geld reicht; ist die Vorschau noch nicht geladen, „Loading… press again“. Filter „Affordable only“ (L3-Menü, alle Listen): `minPrice` ≤ Geld.

Depends on: S-177

### S-184 Tooltip: eigene Auktionen klar benannt, mit Erlös

Heute: „Auction: yours here — 3 of 6 sold, 2 expired“ (`Auction.lua:1376`). Gezählt sind Stück, nicht Auktionen, und alle Ausgänge (eingestellt, verkauft, abgelaufen, abgebrochen); „verkauft“ ist geschätzt (vor Ablauf verschwunden, ohne eigenen Abbruch). Neu: „Your auctions here: 6 posted · 3 sold · 2 expired · 1 cancelled (units)“ und eine Zeile „Sold for“: Durchschnitt je Stück und der letzte Preis. Der Preis kommt aus `OwnedAuctionInfo.buyoutAmount` (bei Geboten `bidAmount`), gemerkt in `mine[auctionID]` beim Einstellen; beim Verkauf in `own[itemID]` aufsummiert (Kupfer, Stück, letzter Stückpreis). Ob `buyoutAmount` dort Stück- oder Gesamtpreis ist, zeigt die Sonde S-175 (eigene Auktionen mitloggen).

Depends on: S-175

### S-185 Graph: Linie der erfolgreichen Verkäufe

Im Graph (`AuctionChart.lua`, Verkaufen-Tab und Item-Ansicht) eine kräftige, farbig abgesetzte Linie: je Tag der durchschnittliche Stückpreis, zu dem verkauft wurde. Quelle offen (Frage an den Nutzer): Marktverkäufe aus dem Scan-Vergleich (`SoldBetween` kennt den Stückpreis jeder verschwundenen Auktion; bisher nur Stück je Tag gespeichert) und/oder eigene Verkäufe (S-184). Gespeichert als Kupfer und Stück je Tag neben `sold[itemID][day]`.

Depends on: S-184

### ~~S-183 Leistung~~

Abgelöst durch S-216 bis S-219 in `auction-rebuild.md`.
