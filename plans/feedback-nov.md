# Rückmeldungen November: Rad, Leiste, Preise, Suche, Gruppe

Was der Nutzer beim Spielen gemeldet hat, außer Belegung (`bindings-overhaul.md`) und Deutsch (`locale-de.md`).

### S-117 Rad „Use on release“ geht nicht: Ursache finden
Mit „Use on release“ wird beim Loslassen des rechten Sticks nichts benutzt. Verdacht des Nutzers: die Auswahl bleibt und folgt dem Stick, wenn er zurückfedert; die Kamera dreht dabei leicht mit. Seit `af4b55e` (Upstream) nimmt das Rad die Sticks nur über 0.3 Auslenkung und gibt sie unter 0.2 wieder ab (`Ring.lua` `aimWatch`), das passt zur Kamera. Eigener Verdacht aus dem Code: der Druck „auf“ der Stick-Richtung kommt, solange der Stick noch über 0.5 steht; dann setzt `ic-pick-body` die Auswahl neu und nichts wird benutzt (`Ring.lua` `aim`, `not down and not pick`).
Sonde gebaut (Commit `9f197e4`, nur in `test/all`): `/if ringlog` schreibt jeden Klick der Stick-Richtungen und von R2, Fang an/aus und das Schließen mit `ic-sticky`, `ic-release` und Stick-Länge nach `IF.db.ringLog` (Test 125). Nach dem Fix: Sonde und Log wieder entfernen.
Befund (Test 125, 01.01.2027): am Anfang dreht die Kamera immer mit. Ursache aus dem Code: `aimWatch` nahm die Sticks erst über 0.3 Auslenkung, bis dahin drehte der Stick die Kamera. Ein Log gibt es nicht, `f8b8e55` hat `/if ringlog` entfernt. Ob beim Loslassen etwas benutzt wird, ist offen (Test 125).
- [ ] Log zeigt, was beim Loslassen ankommt
- [ ] Ursache im Plan, S-118 angepasst
Depends on: none
Kind: research

### S-118 „Use on release“ beheben
Decided (01.01.2027, Nutzer): das Rad nimmt den Stick schon ab 0.1 Auslenkung; dafür bleibt die Figur beim Laufen auch bei leichtem Antippen des rechten Sticks stehen. Abgegeben wird er unter 0.05, auch nach dem Schließen. Gebaut in `test/all`, wartet auf Test 125.
- [ ] Loslassen benutzt den Slot, auf den der Stick zeigte
- [ ] die Kamera dreht beim Zielen und beim Loslassen nicht mit
- [ ] ohne „Use on release“ unverändert (R2 benutzt)
- [ ] loadcheck grün
Depends on: S-117

### S-119 Leiste: Sitzungsgewinn über `/reload`
Der Startwert des Geldes liegt pro Charakter in `IF.charDB.moneyAtLogin` und wird nur beim Login gesetzt (`PLAYER_ENTERING_WORLD` `isInitialLogin`; `Module.lua` reicht Ereignis und Argumente an `text` durch).
Gebaut in `feat/panel-session` (auf `feat/panel`, mit S-128 in einem Commit), in `test/all` (Test 98).
- [ ] Gewinn bleibt nach `/reload`, ist nach neuem Login 0
- [ ] zweiter Charakter hat seinen eigenen Startwert
- [x] loadcheck grün
Depends on: none

### S-128 Leiste: Abstand zum Rand
Der schwarze Balken der Leiste (`Module.lua` `bar`) geht über die volle Breite; der Text beginnt und endet 20px vor dem Bildschirmrand (`PAD`).
Gebaut in `feat/panel-session` (`185474a`), in `test/all` (Test 97).
- [ ] Balken über die volle Breite, Text 20px vom linken und rechten Rand
- [x] loadcheck grün
Depends on: none

### S-120 Berufskarte: Händler- und Auktionspreis der Reagenzien
Ein Reagenz zeigt beide Preise, wo beide bekannt sind (`Card.lua` `ReagentPrices`); die Summe je Herstellung rechnet mit dem günstigeren.
Gebaut in `feat/prof-both-prices` (auf `feat/professions`), in `test/all` (Test 107).
- [ ] Reagenz, das ein Händler verkauft und das im Auktionshaus steht, zeigt beide Preise
- [ ] Summe nimmt den günstigeren
- [x] loadcheck grün
Depends on: none

### S-122 Auktionshaus: Händler-Kaufpreis beim Item
Wo das Auktionshaus ein Item zeigt (Buy-Tab, Detail), steht der Händler-Kaufpreis daneben, wenn ein Händler es verkauft.
Gebaut in `feat/auction-search` (Zeile „a vendor sells it for …“ in `RenderDetail`, aus `RecipeData.buy`, das `feat/prof-data` bringt), in `test/all`.
- [ ] Händler-Item zeigt den Kaufpreis, anderes Item nichts
- [x] loadcheck grün
Depends on: S-121

### S-123 Auktionshaus: Suche mit dem Pad
Im Buy-Tab (Liste) öffnet X die Tastatur des Chat-Moduls in der Betriebsart `CK.Edit` (Titel „Search“, Start gibt den Text zurück, Kreis bricht ab); solange sie offen ist, nimmt `BY.Press` keine Drücke. Ohne Chat-Modul oder mit ausgeschalteter Chat-Tastatur steht das Suchfeld auch mit dem Pad da, und X fokussiert es; die Eingabe (Steam-Tastatur, echte Tastatur) ist dann Sache des Nutzers.
Gebaut in `feat/auction-search` (auf `feat/auction-bargains`, mit S-124), in `test/all` (Test 178).
- [ ] mit Chat-Modul: X, tippen, Start, Ergebnis gefiltert, danach hat das Auktionsfenster wieder das Pad
- [ ] ohne Chat-Tastatur: Suchfeld sichtbar, X fokussiert es
- [ ] Chat-Tastatur sendet weiter normal
- [x] loadcheck grün
Depends on: none

### S-124 Suche filtert auch die eigenen Kategorien
Die eigenen Listen („Below vendor price“ usw., `AuctionBuyClassic.lua` `OursShown`) werden in `BY.FilterResults` nach dem Namen gefiltert; ein Item, dessen Name noch nicht geladen ist, bleibt stehen.
Gebaut in `feat/auction-search`, in `test/all` (Test 178).
- [ ] eigene Kategorie mit Suchtext zeigt nur passende Items
- [x] loadcheck grün
Depends on: none

### S-125 Aktionen für Gruppe und Ziel
Neue Liste „Group“ in `AC.CATALOG` (`Actions.lua`): „Invite target“ (`/invite`), „Trade with target“ (`/trade`), „Follow target“ (`/follow`), „Inspect target“ (`/inspect`), „Leave group“ (`/run C_PartyInfo.LeaveParty()`). Je ein Eintrag in `WINDOWS` mit `macro` und `group = true`, ohne Knopf (`Usable`); nicht in „Interface“ und nicht im IF-Rad. Legbar auf Taste, Slot und Rad.
Gebaut in `feat/group-actions` (auf `feat/peek-map-action`), in `test/all` (Test 131).
- [ ] jede Aktion tut im Spiel, was ihr Name sagt
- [ ] ohne Ziel bzw. ohne Gruppe keine Lua-Fehler
- [x] loadcheck grün
Depends on: none

### S-126 Einladung und Handel mit dem Pad: prüfen
Im Spiel prüfen, ob sich eine Gruppeneinladung, eine Handelsanfrage und das Handelsfenster (Items legen, Gold, annehmen) mit dem Pad bedienen lassen (Test 132). Was nicht geht, wird ein eigener Schritt.
- [ ] Ergebnis je Fenster im Plan
Depends on: none
Kind: research

### S-130 Immersion: alle Auswahl-Ringe über der Pad-Leiste
Forever zeigt eine weitere Auswahl als kleinen Ring um den Knopf, von dem sie kommt (`Blizzard_GamepadActionBars/FlyoutRadial.lua`, `SetPoint` auf die Mitte des Knopfs), drei Ringe: `GamepadPetActionFlyout`, `GamepadPetSpellFlyout` (beide zeichnet Immersion schon über der Klassen-Kachel, `GamepadBar.lua` Block „pet flyouts“) und `GamepadSpellFlyout` (Gestalten des Druiden, Auren des Paladins, Haltungen des Kriegers über die Klassen-Knöpfe, `Camelot/ClassSpellFlyout.lua`; jeder Zauber-Flyout eines Leisten-Slots wie Portale, `ActionBarButton.lua` `SetPopup`). Bau: `GamepadSpellFlyout` in `NAMES` aufnehmen; Platz über der Kachel, deren `native` der `flyoutButton` ist, sonst über der Klassen-Kachel, sonst mittig über der Leiste. Die Drücke bleiben die des Spiels.
Gebaut in `feat/immersion-spell-flyout` (auf `fix/immersion-companion-pads`, `GamepadBar.lua` `Above`), in `test/all`.
- [ ] Druiden-Gestalten (oder Paladin-Auren, Krieger-Haltungen) erscheinen über der Leiste, der Ring des Spiels ist unsichtbar
- [ ] ein Zauber-Flyout aus einem Leisten-Slot (Portale) erscheint über dessen Kachel
- [ ] Begleiter-Ringe wie vorher
- [ ] Taint-Log ohne Eintrag
- [x] loadcheck grün
Depends on: none

### S-129 Tests und Doku
Tests 125–132 in `ForeverTestPad/tests/tests.md` (Generator gelaufen, `next-tests.md` Zeilen 0d, 0e). Offen: `docs/appboost/features.md` und `CHANGELOG.md`, beim Bauen der PR-Branches je Branch.
- [x] jeder Schritt hat einen Test in `tests.md`, Generator gelaufen
- [ ] `features.md` und `CHANGELOG.md` nennen jede neue Funktion des Plans
Depends on: S-118, S-119, S-120, S-122, S-123, S-124, S-125, S-128
