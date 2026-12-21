# Erledigt aus `bindings-overhaul.md`

### S-105 Peek map als normale Aktion
Die eigene Belegung `peekmap` (`PeekMap.lua` `B.Add`, nur Override-Tasten) fällt weg. Die Aktion `peekmap` (`Actions.lua`) geht überall, wo eine Aktion geht. Auf Override-Taste und Touchpad-Ecke hält oder tippt sie nach der Einstellung `tap`. Im Leisten-Slot und im Rad tippt sie (öffnen, nochmal drücken oder B schließt). `IF.db.peekMapKey` zieht beim Laden auf `IF.db.overrides` um.
Gebaut in `feat/peek-map-action` (auf `feat/peek-map-tap`, mit `feat/wheel-panels-editable` gemergt), in `test/all`: Makro der Aktion klickt den Karten-Knopf, dann `ImprovedForeverPeekMapMark`, der die eben geöffnete Karte als Peek map zeigt; Override-Tasten und Tastatur-Tasten mit der Aktion bindet `PeekMap.Apply` an den Halte-Knopf (`HoldKeys`), `Override.lua` lässt sie aus. Migration außerhalb des Spiels geprüft (Stubs). Ein Doppeldruck auf einer Taste, deren Einzeldruck die Peek map hält, geht nicht; der Bindings-Tab lehnt beide Reihenfolgen mit Grund ab (`Override.lua` `Refusal`). Ein schon vorher so gesetztes Paar (alte Belegung plus Doppeldruck) zeigt nichts an.
- [ ] Peek map in einem Leisten-Slot öffnet und schließt per Tippen (Test 120)
- [ ] auf einer Override-Taste hält sie ohne `tap` und tippt mit `tap` (Test 121)
- [ ] eine alte `peekMapKey`-Belegung steht danach als Aktion auf derselben Taste (Test 119)
- [ ] die Peek map steht in der Liste des IF-Rads und tippt dort (Test 120)
- [x] loadcheck grün
Depends on: S-104 (nur die Ursache)

### S-115 Fokus der getippten Peek map: Ursache finden
Getippt (nicht gehalten) bekommt die Karte den Fokus von Forevers Fenster-Manager; der rechte Stick blättert dann durch die Quests statt die Kamera zu drehen. Herausfinden, wie der Manager die Karte fokussiert (Forevers UI-Code, `Ketho/wow-ui-source-forever`) und wie die gehaltene Karte ohne Fokus auskommt; daraus einen Weg ohne Aufruf des Managers und ohne Schreiben in seine Tabellen. Ziel: nie Fokus beim Tippen, sonst Select gibt den Fokus ab und der rechte Stick dreht die Kamera.
Ergebnis: `Blizzard_GamepadSharedUtility/FrameControlsManager.lua` (`AddFrame`, um Zeile 416) gibt jedem gezeigten Fenster den Fokus, wenn die UI ihn noch nicht hat; nur Popups mit `skipGamepadAutoFocus` sind ausgenommen. Mit Fokus ruft die Karte `FocusQuests` (`Blizzard_WorldMap.lua`): `SmartNavigation:SetRightStickScrollingEnabled(true)`, daher blättert der rechte Stick. „Nie Fokus“ ginge nur über die Tabellen des Managers oder ein Feld auf `WorldMapFrame`, beides verboten (Taint). Die Spiel-Belegung `TOGGLEUIFOCUS` liegt auf Select (`GAMEPAD_MENU_LEFT` = `PADBACK`, `Blizzard_Gamepad/Bindings.xml`): vom Spieler gedrückt gibt sie den Fokus ab, ohne Code von uns. Weg also: Select, und die Peek map folgt dem Fokuswechsel.
- [x] Weg zum Fokus im Code benannt (Datei, Funktion)
- [x] Lösung im Plan beschrieben, S-116 angepasst
Depends on: none
Kind: research

### S-108 IF-Rad bearbeitbar
Das Rad `panels` bekommt Slots wie ein eigenes Rad, vorbelegt mit den 5 jetzigen Fenstern, plus „Zurücksetzen“. Sein Picker zeigt nur die IF-Funktionen (`Actions.InterfaceEntries(true)`), die Peek map darunter.
Gebaut in `feat/wheel-panels-editable`, in `test/all`.
- [x] loadcheck grün
- [ ] Test 118 im Spiel bestanden
Depends on: none
