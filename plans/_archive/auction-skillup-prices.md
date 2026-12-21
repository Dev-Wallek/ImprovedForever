# Auktionspreise für andere Module und Schnäppchen unter Händlerpreis

Ziel: `IF.Auction.Price` gibt anderen Modulen (zuerst dem Berufe-Modul, `professions.md`) einen belastbaren Einkaufspreis und den Marktpreis, nur aus den eigenen Daten. Der Kaufen-Tab findet Angebote, die billiger sind, als ein Händler für sie zahlt. Der Dateiname beginnt mit „auction“, damit `/plan-step` diesen Plan vor den anderen nimmt.

Stand: `IF.Auction` scannt selbst (`C_AuctionHouse.ReplicateItems`, laut Server höchstens alle 15 Minuten) und hält je Item und Tag den niedrigsten Preis, den Marktpreis (Schnitt des billigsten Viertels) und die Menge (`A.Record`, `A.Latest`, `A.MarketPrice`). Branch `feat/auction-auctionator` (in `test/all` gemergt) startet zusätzlich Auctionators Scan und füllt `Price` aus dessen API; Auctionator ist nicht mehr installiert.

### S-69 `IF.Auction.Price` ohne Auctionator

- Raus: `AuctionatorScan`, der Auctionator-Zweig in `A.Price`, die Auctionator-Sätze in Kopfkommentar, README und `docs/appboost/features.md`. Bleibt: ein Vollscan eines anderen Addons wird mitgelesen, wenn in 15 Minuten keiner lief.
- Neuer Tageswert „Einkauf“: der Schnitt der fünf billigsten Einheiten (nach Stückzahl gewichtet: ein Angebot mit 20 Stück zum Tiefstpreis ergibt den Tiefstpreis). Gespeichert als viertes Feld im Tageseintrag (`lowest:market:qty:buy5`), wie der Marktpreis zuletzt gesehen; alte Einträge ohne das Feld nehmen den niedrigsten Preis. Unterbieten, Tooltip und Sell-Tab bleiben beim echten niedrigsten Preis.
- `IF.Auction.Price(itemID)` gibt `buy5, market, days`: `buy5` des letzten Tags, `market` aus `A.MarketPrice` (Median über die Diagramm-Tage), `days` seit dem letzten Tag; `nil`, wenn nie gesehen.
- „Auction window“ (`buy`) wählt nur noch das Fenster (unseres oder das des Spiels). Scan, Tooltip-Preise, Junk-Urteil und `Price` hängen nur an ihren eigenen Einstellungen (`scan`, `tooltip`, `destroy`): `Auction.lua` (`Price`, `UseAuction`, `TooltipPrices`, Scan beim Öffnen, Mitlesen fremder Scans) ohne `buy`; `AuctionBuyClassic.lua:2577` behält es. Tooltip-Text der Einstellung (Pad und Maus) ohne „every auction feature off“.

- [x] Branch `feat/auction-auctionator` umbenennen in `feat/auction-price`; Arbeit in einem Klon im Scratchpad, nicht im Arbeitsbaum, den das Spiel lädt; in `test/all` mergen (8692c80)
- [x] Wegwerf-Check mit Stub-Client: 5 Einheiten aus 1×10 + 1×20 + 3×30 ergeben 24; ein Angebot mit 20 Stück ergibt dessen Preis; alter Eintrag ohne Feld gibt den niedrigsten
- [ ] Im Spiel: `/dump ImprovedForever.Auction.Price(<itemID>)` gibt drei Zahlen; mit „Auction window“ aus öffnet das Spielfenster, Scan, Tooltip-Preise und dieselben drei Zahlen bleiben (Tests 86 und 88)
- [x] `luajit -bl`, Globals-Suche, `luajit tools/loadcheck.lua each`; README-Abschnitt Development nennt die neue Rückgabe

Depends on: none

### S-90 Kaufen: Angebote unter Händlerpreis

- Nach jedem Vollscan: je Item mit Händlerpreis (`C_Item.GetItemInfo`, Feld 11, nur wenn im Cache) die Einheiten, die billiger als dieser angeboten sind, und der Gewinn (Summe aus Händlerpreis minus Preis mal Stück). Gehalten in `Realm().belowVendor` mit der Scanzeit (klein, übersteht `/reload`).
- Im Kaufen-Tab eine eigene Hauptkategorie „Unter Händlerpreis“ oben in der linken Liste, nach Gewinn sortiert, jede Zeile mit Abzeichen „+X Gewinn“. Auswählen startet die normale Suche des Items (Live-Preise), Kaufen wie gewohnt; danach rechnet die Zeile mit den Live-Angeboten neu, ohne Gewinn verschwindet sie.
- In allen anderen Kategorien bekommt eine Zeile, deren Tiefstpreis unter dem Händlerpreis liegt, dasselbe Abzeichen (ein Vergleich je Zeile, aus den Browse-Ergebnissen).
- ponytail: Items ohne Cache-Eintrag fehlen in der Liste; Nachladen per `RequestLoadItemDataByID`, wenn sie im Spiel spürbar fehlen.

- [x] Code in `AuctionBuyClassic.lua` und `Auction.lua`, Maus-Weg wie die anderen Kategorien (`feat/auction-below-vendor` baf13bb; die Kategorie steht als letzte, einen Stick-Schritt über der ersten, damit das Fenster weiter in der ersten öffnet; Filter und Suchfeld wirken dort nicht)
- [ ] Im Spiel: nach einem Scan zeigt die Kategorie Treffer oder „keine“; ein gekauftes Schnäppchen verschwindet; Abzeichen in „Alle“
- [x] `luajit -bl`, Globals-Suche, `luajit tools/loadcheck.lua each`; README, `docs/appboost/features.md`

Depends on: S-69

### S-97 Kaufen: Schnäppchen

- [x] Kategorie „Bargains“ (zwei Stick-Schritte über der ersten): was beim letzten Scan mindestens X % unter dem üblichen Preis stand (Median der Marktpreise, mindestens 3 Tage bekannt), nach Ersparnis sortiert, Abzeichen „-45%“ auch in den anderen Kategorien; Einstellung „Bargains at“ 20/30/50 % (Standard 30); Wegwerf-Check (`feat/auction-bargains` 2c030f6)
- [ ] Im Spiel: Test 161 (erst nach 3 Tagen Scans mit gelöschten alten Preisen)

Depends on: S-90

### S-91 Schwellen für „lieber versteigern“ als Einstellung

Ein Item gilt als besser im Auktionshaus, wenn es dort nach Gebühr mindestens X % mehr bringt als beim Händler und mindestens Y mehr. Bisher fest: 25 % (`IV.PROFIT_SHARE`) und `max(1 Silber, 2 × Stufe²)` (`IV.MinProfit`). Graue Items fallen schon unter dieselbe Regel (`fix/grey-auction`, bbea42f).

- Zwei Einstellungen im Auction-Tab (Gruppe „Sell“): „Min. % over vendor“ (Standard 25) und „Min. gain“ (Standard 0, in Kupfer/Silber wählbar wie die Unterbieten-Einstellung). `ItemValue.lua` liest sie über die schon bestehende `UseAuction`-Schnittstelle; ohne Auction-Modul gelten die Standards.

- [x] Code (`ItemValue.lua`, `AuctionEditor.lua`, `Auction.lua`), Wegwerf-Check: Zerbrochener Fangzahn (Händler 6, AH 77) landet bei den Standards unter „Auction“ (`feat/auction-thresholds` d689f88, auf `fix/grey-auction`)
- [ ] Im Spiel: Sell-Tab ordnet um, sobald eine Schwelle geändert wird
- [x] `luajit -bl`, Globals-Suche, `luajit tools/loadcheck.lua each`; `docs/appboost/features.md` (README nennt keine Einzel-Einstellungen)

Depends on: none
