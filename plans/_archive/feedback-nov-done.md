# Erledigt aus `feedback-nov.md`

### S-121 Händler-Kaufpreise für alle Items
`RecipeData.buy` hat Kaufpreise nur für Reagenzien (6,3 KB; Generator `tools/make_library.py` in `feat/prof-data`). Der Generator nimmt `BuyPrice` aus den Itemdaten für jedes Item mit Händlern in `WorldData.lua` (`vendors`, von `tools/make_library_data.py`); ob ein Händler es verkauft, prüft zur Laufzeit weiter `GD.SoldByVendor`. Gemessen: `WorldData.lua` nennt Händler für 2 517 Items (eine erste Zählung über die ganze Datei ergab fälschlich 13 600), die Tabelle wird damit etwa 33 KB groß. Vom Nutzer freigegeben.
Generator gebaut in `feat/vendor-buy-prices` (auf `feat/prof-data`), in `test/all`: `make_library.py` `vendor_items()`; `sync_forever_data.py` baut die Rezepte nach `WorldData.lua` noch einmal, damit neue Händler gleich ihren Preis haben. Die Daten selbst fehlen noch: die Sandbox erreicht wago.tools nicht, der Nutzer startet den Generator.
- [x] Größe der neuen Tabelle gemessen
- [x] Größe mit dem Nutzer abgestimmt
- [x] `RecipeData.lua` neu erzeugt (Nutzer), committet: 2 759 Preise, 36 KB, in `test/all`
- [x] loadcheck grün
- [ ] Stichprobe: drei bekannte Händler-Items mit richtigem Preis (im Spiel, Test 187; die Tabelle hat je Stück: Grober Faden 10c, Pfeile 0,05c, Wasser und Brot je 5c, also Stapelpreis durch `VendorStackCount`)
Depends on: none
