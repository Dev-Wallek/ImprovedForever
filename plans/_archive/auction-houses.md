# Auktionshäuser trennen und Absatz schätzen

Ziel: `ImprovedForever_Auction` führt Preise und eine geschätzte Verkaufsrate getrennt je Haus (Allianz, Horde, Neutral), über die Scans mehrerer Tage. Der Tooltip zeigt alle Häuser in einer Zeile, das AH-Fenster die Preise der anderen Häuser.

Grundlage: der Recherche-Bericht `reports/Auktionshaus Verkaufsrate und Fraktionspreise.md` im Arbeitsordner über diesem Repo. Arbeit auf Branch `feat/auction-houses` in einem Klon im Scratchpad, Merge nach `test/all`. Der Branch ist zugleich der PR aller Auction-Features: er baut auf `feat/auction-bargain-now` mit `feat/auction-buy-guard`, `feat/auction-now-price`, `feat/auction-tiers` und `feat/task-reagent-cost` gemergt, dazu 529e4e8 und 968310c aus `test/all`. Vor dem PR main mergen; die Konflikte (u. a. `Auction.lua`, `docs/appboost/features.md`) wie in `test/all` lösen, die Auction-Zeile von `features.md` aus `test/all` übernehmen (dort stehen die Doku-Commits 1dbfc39 und 8c0851a, die auf keinem Branch liegen).

## Annahmen

Begründet aus dem Quellcode anderer Addons und Fan-Guides; Tests im Spiel (`ForeverTestPad/tests/tests.md`) bestätigen sie nur, jeder im Schritt, der darauf baut.

- Haus: `UnitFactionGroup("npc")` bei `AUCTION_HOUSE_SHOW` liefert "Alliance" / "Horde" am Fraktions-AH, nil oder "Neutral" am neutralen (aux: `UnitFactionGroup'npc' and .05 or .25`). Ohne `npc`-Einheit gilt die Spielerfraktion.
- Quickcoin (NPC 258878, Handelslager): gilt wie sein `UnitFactionGroup("npc")`; eine Ausnahme nach Creature-ID erst, wenn ein Test das widerlegt.
- Gebühr: 5 % an Fraktions-AHs, 15 % am neutralen (Fan-Guides; Auctioneer `CUT_HOME`/`CUT_NEUTRAL`, `Auc-Advanced/CoreResources.lua:59`).
- Restzeit: `C_AuctionHouse.GetReplicateItemTimeLeft` gibt `Enum.AuctionHouseTimeLeftBand`, 0-basiert (0 kurz … 3 sehr lang; in Forevers Quellcode bestätigt, `AuctionHouseEnumsDocumentation.lua`). Die Grenzen der Bänder legt der Server fest; Retail nennt für „sehr lang“ über 12 h, dann ist die angenommene Mindestzeit 8 h nur vorsichtiger. Bei Laufzeiten von 2, 8 und 24 h (`A.Durations`) enden die Bänder bei 30 min, 2 h, 8 h und 24 h (Auctioneer `AucMaxTimes`, `Auc-Advanced/CoreConst.lua:161`); die garantierte Restzeit eines Bands ist das Ende des Bands darunter: 0, 30 min, 2 h, 8 h. Auctioneer selbst indexiert diese Tabellen 1-basiert mit dem 0-basierten Band (`CoreScan.lua:1673`, `StatPurchased.lua:140`) und ist damit um ein Band verschoben.
- `owner` ist in Vollscan-Zeilen meist gefüllt; Auctioneer setzt "" ein, wenn er fehlt (`CoreScan.lua:447`).
- Vollscan höchstens alle 15 min pro Konto, ab der Anfrage gezählt, auch über `/reload` (Auctioneer `CoreScan.lua:503`).
- Faction-Atlanten: `IF.HasAtlas` prüft sie schon zur Laufzeit (`ImprovedForever_Immersion/ZoneBanner.lua:64`); ohne sie stehen die Buchstaben A/H/N.

## Entscheidungen

- Bargains und Unter-Händlerpreis werden nicht mehr gespeichert, sondern aus dem Scan-Abbild und dem üblichen Preis abgeleitet.
- Das letzte Scan-Abbild je Haus liegt in den SavedVariables, damit Besuche über Tage verglichen werden; Verkäufernamen einmal je Haus in einer Liste.
- R3 im AH-Fenster schaltet den Tooltip „aus → kompakt → Details“; im Taschenfenster X; sonst eine Einstellung. Das Pad hat keine Modifier-Taste.

### S-164 Haus erkennen, Gebühr je Haus

`A.House()` gibt beim Öffnen des AH `A`, `H` oder `N` aus `UnitFactionGroup("npc")`, ohne `npc`-Einheit die Spielerfraktion. `A.Cut()` (`Auction.lua:111`) gibt die Gebühr des offenen Hauses; `A.UnitNet` (`Auction.lua:345`) und die Untergrenze über Händlerpreis (`Auction.lua:779`) lesen `AH_CUT` heute direkt und werden auf `A.Cut()` umgestellt. Damit folgen `ItemValue` (über `A.UnitNet`) und die Gewinnzeile im Verkaufen-Fenster (`AuctionSellClassic.lua:811`).

- [x] Check in `tools/loadcheck.lua` („auction house and cut“): "Alliance" → A, nil → N, keine `npc`-Einheit → Spielerfraktion, `A.UnitNet` und `A.Floor` am neutralen Haus mit 15 %; schlägt mit 5 % für N fehl (`feat/auction-houses` 25a9f15, in `test/all` f23ccbc)
- [ ] Im Spiel: Test 169
- [x] `luajit -bl`, Globals-Suche, `luajit tools/loadcheck.lua each`
- [x] `docs/appboost/features.md` nennt die Gebühr je Haus; README nennt keine Gebühr, CHANGELOG entsteht beim Release

Depends on: none

### S-165 Speicher je Haus

`realms[r].items`, `scannedAt` und `myPrices` wandern nach `realms[r].houses[h]`; `replicateAt` (Drossel pro Konto) auf die oberste Ebene der Datenbank. Beim ersten Laden gehen die vorhandenen Daten ins Haus der Spielerfraktion. Das zuletzt besuchte Haus steht in `realms[r].lastHouse`. Alle Leser lesen das offene Haus, außerhalb des AH das zuletzt besuchte: `A.MarketPrice`, Tooltip, Chart, Kaufen, Verkaufen, `IF.Auction.Price` und die Berufskarte (`ImprovedForever_Professions/Card.lua:65, 142`).

- [x] `A.Prune`, `A.Clear` und `A.Stats` arbeiten je Haus; der Auction-Tab nennt das Haus, „Clear this house's prices“
- [x] `Adopt` führt die Häuser des Realms ohne Namen in den benannten zusammen; Migration erst, wenn die Spielerfraktion bekannt ist
- [x] Checks in `tools/loadcheck.lua` („auction realm and day“, „auction house and cut“): alte Form migriert, Felder weg, `replicateAt` oben; Preise des einen Hauses fehlen im anderen; schlägt fehl, wenn `Store` das Haus übergeht (a977ea2, in `test/all` 3a3f538)
- [ ] Im Spiel: Test 169 (der frühere Test 170 ist gestrichen)
- [x] Checks wie S-164

Depends on: S-164

Stand: S-166 bis S-174 auf `feat/auction-houses` (352fa2e bis e557816, Doku 651d0bb, Review-Fixes 3c34aac), Checks in `tools/loadcheck.lua` grün, in `test/all` 239c872; offen sind nur die Tests im Spiel 169 bis 175. Review-Befund ohne Änderung: X ist im Taschenfenster immer belegt, auch ohne Auction-Tooltips (vorher tat X dort nichts Eigenes). Abweichungen: `sold` liegt in `houses[h].sold[itemID][day]` plus `watched[day]` statt im Tages-String; S-169 zählt über die eigene Auktionsliste (Sold-Status, verschwunden vor/nach Ende) statt über Rechnungen; `scan.house` entfiel (`A.house` bleibt bis zum nächsten AH). Im Spiel zu bestätigen: Bänder von `GetReplicateItemTimeLeft` 0–3 (171), eigene Auktionen je Haus (175), Ladezeit der Kategorien Bargains/Below vendor price (174).

### S-166 Scan-Abbild je Haus

Der Leser (`Auction.lua:612`) erfasst zusätzlich owner, Mindestgebot und Band (`GetReplicateItemTimeLeft`), auch Auktionen ohne Sofortkauf. Das Haus steht beim Start des Scans in `scan.house`, damit ein nach dem Schließen fertig gelesener Scan richtig landet. Nach dem Vollscan: `houses[h].image = { at, owners = { … }, items = { [itemID] = "o,c,b,bo,t;…" } }` (Verkäufer-Nr., Menge, Mindestgebot, Sofortkauf, Band). Einzelsuchen ändern das Abbild nicht. Größe der SavedVariables vor und nach messen.

Depends on: S-165

### S-167 Verkäufe aus dem Vergleich

Beim nächsten Vollscan zählt eine verschwundene Auktion als verkauft, wenn `jetzt - at` unter der garantierten Restzeit ihres Bands liegt. Gleiche Auktionen werden als Multimenge gezählt, mit Verkäufer im Schlüssel; ein leerer Verkäufer passt auf jeden. Ein Neueinstellen desselben Verkäufers zu niedrigerem Preis gilt als Abbruch. `sold` kommt als letztes Feld in den Tages-String (nach einem `f`) und wird in `A.Record` aufaddiert, nicht ersetzt (`Auction.lua:198-212`). Im Spiel bestätigen: Werte von `GetReplicateItemTimeLeft`, Anteil leerer `owner`.

Depends on: S-166

### S-168 Bargains und Unter-Händlerpreis aus dem Abbild

`A.Bargains`, `A.BargainAgainst` und `A.BelowVendor` rechnen aus `image` und üblichem Preis; `realm.bargains` und `realm.belowVendor` fallen weg. Eine Einzelsuche legt ihre Angebote nur im Speicher über das Abbild des Items. Die Tests in `tools/loadcheck.lua` (bargains) folgen.

Depends on: S-166

### S-169 Eigene Verkaufsquote

Zähler eingestellt, verkauft, abgelaufen, abgebrochen je Item und Haus (`houses[h].own`), aus dem Einstellen, `OWNED_AUCTIONS_UPDATED`, `AUCTION_CANCELED` und `GetInboxInvoiceInfo`.

Depends on: S-165

### S-170 Tooltip: eine Zeile für alle Häuser

Icon (sonst A/H/N) und üblicher Preis je Haus, das aktuelle zuerst, alte Werte gedimmt mit Alter.

Depends on: S-165

### S-172 Tooltip: Details per R3 und Einstellung

R3 im AH-Fenster: aus (CVar `GamepadDisableTooltips`, wie heute, `AuctionBuyClassic.lua:1309`) → kompakt → Details; R3 halten bleibt das Wiki. Die Details zeigen je Haus jetzt, niedrigster Preis, Alter, „sold a day“ (`A.SaleText`) und die eigene Quote („You: 4/6 sold“). Mit der Maus schaltet der Legendeneintrag (ohne `pad = true`) kompakt ↔ Details. Außerhalb des AH die Einstellung „Tooltip: kompakt / alle Häuser“ in `AuctionEditor.lua`.

Depends on: S-169, S-170

### S-173 Taschenfenster: X schaltet die Details

Im Fenster von ImprovedForever_Bags ist X frei (`ImprovedForever_Bags/Window.lua:293`); mit der Maus gilt dort die Einstellung „Tooltip details“ (das Fenster zeigt mit der Maus keine Legende).

Depends on: S-172

### S-174 Im AH: Zeile „Elsewhere“

Unter `dInfo` (Kaufen) und `left.info` (Verkaufen) je anderem Haus der Preis nach dessen Gebühr und das Alter, die Abweichung grün oder rot wie `Deal()`.

Depends on: S-165
