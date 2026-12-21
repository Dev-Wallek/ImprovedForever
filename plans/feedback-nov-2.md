# Rückmeldungen November, Teil 2: Kampf, Bedrohung, Texteingabe, Auktionshaus

Aus der Rückmeldung vom 26.11. und der Befragung danach. Marktregeln nach TSMs AuctionDB Market Value (günstigste 15–30 %, Abbruch beim Sprung ≥ 20 % nach 15 %, Ausreißer über 1,5 σ weg, Mittel; TSMs Beispiel ergibt 14,5, der Selbsttest prüft es) und robuster Statistik (Median und MAD). Das Auktionshaus zeigt nur Angebote, keine Verkäufe: es zählen nur die günstigsten.

Branches: der Auktionscode in `test/all` ist aus vielen Branches gemergt, keiner davon trägt ihn ganz; ein Cherry-Pick auf einen davon kollidiert immer. Darum zweigen die Branches dieses Plans von `test/all` ab (gestapelt, wo einer auf dem anderen aufbaut), gebaut im Scratchpad-Klon, je einzeln nach `test/all` gemergt. Vor einem PR auf `main` auf ihre Basis umsetzen.

### S-149 Einstellungsfenster öffnet nach dem Kampf nicht mehr: Ursache finden
Öffnen mit Menü×2. Ein Kampf schließt es (`Menu.lua` `PLAYER_REGEN_DISABLED` → `menu.Close`), danach öffnet Menü×2 es nicht mehr, ohne Chatzeile; `/reload` hilft. `Build()` kehrt nach dem ersten Öffnen sofort zurück, eine fehlschlagende Seite im `pcall` gäbe eine Chatzeile: wahrscheinlich kommt `menu.Open` gar nicht an. Test 155 trennt den Menü×2-Wächter (`Menu.lua` `menuKey`, `IsKeyDown("PADFORWARD")`) von `menu.Open`: nach dem Kampf auch `/if` und die Taste „Toggle Improved Forever panel“ probieren, mit `/console scriptErrors 1`.
- [ ] Test 155 (Nutzer)
- [ ] Ursache im Plan, S-150 angepasst
Depends on: none
Kind: research

### S-150 Einstellungsfenster nach dem Kampf beheben
Branch `fix/menu-after-combat`.
- [ ] Kampf schließt es weiter, danach öffnet Menü×2 es wieder
- [ ] loadcheck grün
Depends on: S-149

### S-151 Rad: Texteingabe bekommt mit dem Pad keinen Fokus: Sonde
Name eines Rads und „/say“-Satz (`WheelEditor.lua` `edit:SetFocus()`): mit dem Pad hat das Feld keinen Fokus, erst die Maus setzt ihn. Sonde (Commit `c38190c`, nur in `test/all`): `W:ProbeFocus` schreibt nach `SetFocus()` 20 Mal je 50 ms `HasFocus()`, `GetCurrentKeyBoardFocus()`, Sichtbarkeit und Tastatur nach `IF.db.wheelFocusLog`, dazu `OnEditFocusGained`/`Lost` mit Aufrufer. Erst danach entscheiden: eigener Fix oder die Chat-Tastatur (`CK.Edit`; das Rad hängt nicht vom Chat-Modul ab, ohne es oder mit ausgeschalteter Tastatur bleibt das Feld wie in `AuctionBuyClassic.lua` `BY.Search`).
- [x] Sonde gebaut
- [ ] Test 164 (Nutzer), Log gelesen
- [ ] Ursache im Plan, Fix-Schritt angelegt
- [ ] Sonde und ihr Log wieder weg (`IF.db.wheelFocusLog = nil`)
Depends on: none
Kind: research

### S-152 Auktionshaus: Realm-Name nie leer
Branch `fix/auction-store` (mit S-153, gemergt). `Auction.lua` `Realm`: ein nicht leerer `GetNormalizedRealmName()` wird als `ImprovedForeverAuctionDB.lastRealm` gemerkt; leer: unter `lastRealm`, sonst dem zuletzt gescannten benannten Realm, einmal je Sitzung eine Chatmeldung. `A.Adopt`: sobald ein Name feststeht, gehen die Eimer `""` und `"?"` im Realm auf (je Tag gewinnt der Eimer mit dem neueren `scannedAt`, `myPrices` zusammengelegt, `belowVendor`/`bargains` verworfen), auf jedem Rechner für seine SavedVariables. Sonde `ProbeRealm` loggt beide API-Namen bei Login, Weltbetritt, Auktionshaus und Scan nach `IF.db.realmLog` (höchstens 100 Zeilen).
- [x] kein Eintrag unter `""` mehr, Meldung bei leerem Namen; Übernahme ohne Tagverlust (Selbsttest „auction realm and day“)
- [ ] Test 156 (Nutzer, PC und Deck): Sonde zeigt, wann der Name leer ist
- [ ] Sonde und ihr Log wieder weg (`IF.db.realmLog = nil`)
- [x] loadcheck grün
Depends on: none

### S-163 Tests, Neuigkeiten, Doku
Tests 156–167 in `ForeverTestPad/tests/tests.md`, Zeile 00b in `next-tests.md`. CHANGELOG und `WhatsNewData.lua` erst beim Release (beide führen nur veröffentlichte Versionen). README und `docs/appboost/features.md`: Branch `docs/feedback-nov-2` (gemergt).
- [x] Tests
- [x] `docs/feedback-nov-2` gemergt
- [ ] CHANGELOG, What's New beim Release
Depends on: S-150, S-152, S-153, S-154, S-155, S-156, S-157, S-158, S-159, S-160, S-161, S-162
