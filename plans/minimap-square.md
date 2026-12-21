# Eckige Minikarte

Ziel: eine Einstellung „Square minimap“ im Minimap-Tab von `ImprovedForever_Minimap`, die die runde Minikarte eckig macht, wie Leatrix Plus es tat. Leatrix ist entfernt, die übrigen Funktionen braucht der Nutzer nicht.

Regel und Ausnahme: `CLAUDE.md` verbietet, Eigenschaften von Spiel-Frames zu setzen. Die Minikarte ist kein Fenster mit Gamepad-Fokus, der Nutzer hält einen Taint dort für unwahrscheinlich; die Ausnahme kommt mit Begründung in `docs/taint.md` und wird mit dem Taint-Log geprüft.

### S-73 Einstellung „Square minimap“

- An: `Minimap:SetMaskTexture` auf eine volle Textur, der runde Rahmen und der Kompassring per `IF.Focus.Fade` unsichtbar (nicht `Hide`), globales `GetMinimapShape` gibt `"SQUARE"` (so legen LibDBIcon und andere Addons ihre Knöpfe an den Rand); aus: Maske zurück auf die runde des Spiels, Rahmen wieder sichtbar.
- Gesetzt beim Login, beim Umschalten und nach `MinimapCluster:UpdateMinimapConfig` (Post-Hook; das Spiel setzt dort seine runde Maske, wenn „Minikarte drehen“ wechselt). Die Minikarte ist kein geschützter Frame, daher auch im Kampf.

Umgesetzt (Branch `feat/minimap-square` auf `docs/taint-exceptions`, in `test/all`). Forevers Quellcode geprüft: kein Gamepad- oder Fenster-Manager-Code liest die Maske; das Radialmenü öffnet nur das Tracking-Menü.

- [ ] An: Karte eckig, keine runden Reste am Rand, Addon-Knöpfe (Titan, BagSync) liegen am eckigen Rand (Test 92)
- [ ] Aus ohne `/reload`: wieder rund wie vorher (Test 92)
- [ ] Taint-Log (Test 93)
- [x] `docs/taint.md` nennt die Ausnahme; Ergebnis des Taint-Logs fehlt noch
- [x] `luajit -bl`, Globals-Suche (`GetMinimapShape` ist die eine gewollte globale Funktion), `luajit tools/loadcheck.lua each`
- [x] README, `docs/appboost/features.md`; CHANGELOG beim Release

Depends on: none

### Offen

- [ ] „Minikarte drehen“ an: die Karte wird rund wie die des Spiels, aus: wieder eckig, wenn „Square minimap“ an ist (`MM.IsSquare`, in `feat/minimap-square-frame` `9c565da`, Test 92)
- [ ] Rahmen: eigener eckiger Rahmen im Stil des runden (gleiche Metallfarbe und Kante, Ecken verziert), als Textur unter `ImprovedForever/textures`, an Größe der Karte gebunden. Gebaut in `feat/minimap-square-frame` (auf `feat/minimap-square`), in `test/all`: erster Entwurf (eigene Bronze-Textur) vom Nutzer abgelehnt; jetzt aus Forevers eigener Ring-Textur zur Laufzeit (`UI-HUD-Minimap-Frame-Circle`: je Kante ein Viertel des Rings abgerollt, Kerben inklusive; Ecken auf Gehrung per Masken `ic_minimap_miter_*` aus `tools/make_minimap_frame.py`; Nordpfeil aus `UI-HUD-Minimap-Frame-Pointer`, aus bei „Minikarte drehen“); Risiko: Masken und 8-Wert-`SetTexCoord` erst im Spiel geprüft; offen: Aussehen im Spiel vom Nutzer abgenommen (Test 92)
- [ ] Offen aus dem Review: die runde Maske der Hybrid-Minikarte (`Blizzard_HybridMinimap`) bleibt rund; definiert ein anderes Addon `GetMinimapShape` zuerst, gilt dessen Antwort (Test 92 prüft dann falsch)
