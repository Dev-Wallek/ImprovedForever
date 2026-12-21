# Review Auktionshaus-Logik, 2026-11-30

Stand: `test/all` 9fed69c. Gelesen: `ImprovedForever_Auction/Auction.lua` ganz, Nutzer von Preis/Cut in allen Modulen. Nicht gelesen: Buy/Sell/Detail/Tasks-UI im Einzelnen.

## Befunde

1. **mittel, Leistung: `probe` doppelt deklariert** (`Auction.lua:1180` Zustand der `/if ahprobe`, `Auction.lua:1781` Realm-Probe-Frame). Der Event-Handler ab Zeile 1795 sieht den Frame, `if probe then` ist immer wahr: bei jedem `OWNED_AUCTIONS_UPDATED` alle eigenen Auktionen mit `GetItemKeyInfo` durchlaufen, bei jedem Suchergebnis `GetNum…/HasFull…` aufgerufen, nur damit `Log` (alter `probe`, nil) nichts schreibt. `probe.replicated` landet auf dem Frame und bleibt für immer gesetzt. Fix: Frame umbenennen (oder mit Befund 2 löschen).
2. **mittel, Speicher: Realm-Probe läuft noch und wächst unbegrenzt** (`Auction.lua:1768-1785`). Die Login-Zeile wird vor der 100er-Grenze angehängt; im Account-SavedVariables stehen 138 Zeilen. Laut CLAUDE.md gehört eine fertige Probe entfernt und ihr Log geleert. Fix: Probe löschen, `IF.db.realmLog = nil` in `A.Settings()`.
3. **mittel, Korrektheit: volle Scans löschen veraltete Tageswerte nicht** (`FinishScan`, `Auction.lua:1100-1123`). Nur Items im neuen Scan bekommen einen Tageseintrag. Ein Item, das morgens gelistet war und abends nicht mehr, behält den Morgen-Eintrag von heute: Tooltip, `A.Latest`, Ledger-Wert zeigen Preise, obwohl nichts mehr drin ist. Fix: nach einem Scan mit `read > 0` Items mit heutigem Eintrag, die weder in `byItem` noch im Image stehen, als `NONE` aufzeichnen (Items mit nur Geboten stehen im Image und bleiben).
4. **mittel, Uneinheitlich: zwei Definitionen von „AH-Wert“.** Überall (`A.UnitNet`: Bag-Urteil `ItemValue`, Sell-Tab, Professions, TaskCraft) gilt der übliche Preis (Median von „now“ über 14 Tage). Das Ledger (`Ledger.lua:43-45`) nimmt das „now“ des letzten Tages. Dasselbe Item kann im Bag-Urteil „Händler“ sein und im Ledger mit AH-Preis zählen, und umgekehrt. Fix: Ledger nimmt `A.UnitNet`, fällt auf „now“ zurück, wenn kein üblicher Preis da ist.
5. **mittel, Leistung: Sell-Tab sortiert mit teurem Vergleich** (`AuctionSellClassic.lua:130-139`). `Worth` ruft je Vergleich zweimal `A.UnitNet` → `A.MarketPrice` → `A.History` (Tabelle bauen und sortieren) → `Store` → `Realm()`. Bei n Einträgen O(n log n) solcher Aufrufe. Fix: Wert einmal je Eintrag vor dem Sortieren berechnen.
6. **niedrig, Korrektheit: Händler-Untergrenze durch Runden unterschritten** (`A.Suggest`, `Auction.lua:1612/1629` mit `A.Round`). Ohne Kupfer-Gebote rundet `A.Round` auf ganze Silber, auch abwärts: Untergrenze 1234 → 1200, unter dem, was der Händler nach Cut zahlt. Fix: wo `A.Floor` greift, aufrunden.
7. **niedrig, Uneinheitlich: „Your last price“ umgeht Untergrenze und Runden** (`Auction.lua:1619-1622`). Die anderen Vorschläge laufen durch `A.Round(math.max(…, A.Floor(vendor)))`, `mine` nicht.
8. **niedrig, Uneinheitlich: Bargains brauchen ein Image, „Below vendor price“ nicht** (`Bargained`, `Auction.lua:855-857` gegen `A.BelowVendor` mit `NO_IMAGE`). Nur mit Browse oder Suchen, ohne vollen Scan, bleibt Bargains leer, obwohl `ImageItems` die Items liefert.
9. **niedrig, Lücke: `A.Clear` lässt Browse-Daten stehen** (`Auction.lua:630-634`). `browsed`/`browsedAll`, `myPrices`, eigene Verkäufe bleiben; „Below vendor price“ zeigt danach weiter alte Browse-Treffer.
10. **niedrig, Uneinheitlich: AH-Tage in UTC, Journal-Tage lokal** (`Today()` = `floor(time()/86400)`). Ein AH-Tag beginnt um 01:00 MEZ; Verkäufe und Preise kurz nach Mitternacht zählen zum Vortag.
11. **niedrig, Stil:** `Auction.lua:1549` `end    if changed then Changed() end` auf einer Zeile.

## Stand

- Behoben (uncommitted): 1 (Frame heißt `realmProbe`), 2 nur die Grenze (Login-Zeile unter 100), 5, 6 und 7 (`Ask` in `A.Suggest`; Test „auction price over the vendor floor“ in `tools/loadcheck.lua`, scheitert ohne Fix mit 1200), 11.
- Realm-Log ausgewertet: der Name ist bei allen 98 Einträgen leer (Login, Weltbetreten, AH-Öffnen, Scan). Die Probe hat ihre Antwort; Vorschlag: entfernen, Log leeren.
- Behoben (uncommitted): 3 (`A.NoneListed` auch bei Fehlen im heutigen Scan, Preise bleiben), 4 (Ledger nimmt `A.UnitNet`, sonst „now“), 8 (Bargains ohne Image), 9 (`A.Clear` leert Browse, Suchen, Caches); Test „auction none listed and bargains without a scan“.
- 10: ins Todo (Kleinere).
- 2 (Probe entfernen) zurückgestellt: Test 156 wartet noch auf die Daten vom Steam Deck.

## Geprüft, ohne Befund

- `A.Market`: keine Division durch 0 (gleiche Preise: Streuung exakt 0, alle behalten; sonst liegt mindestens ein Wert innerhalb 1,5 σ).
- Suche/Watch-Reihenfolge, Timeout, Drosselung: Watch läuft nur ohne laufende Suche.
- Cache-Invalidierung von Bargains/Below-vendor bei Suche, Browse und neuem Image.
- `SoldBetween`/`RecordSales`: Logik schlüssig (Obergrenze durch Cancels ist dokumentiert).
