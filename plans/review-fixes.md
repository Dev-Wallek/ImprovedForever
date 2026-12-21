# Review unserer Änderungen

Ziel: die Befunde des kritischen Reviews von `test/all` gegen `origin/main` (55 Dateien) abarbeiten, bevor die Branches als PRs hinausgehen. Alle Befunde sind aus dem Code gelesen, nichts ist im Spiel beobachtet. Performance-Befunde zum übrigen Code stehen in `performance.md`.

## Schritte

### S-58 Regelverstöße und Taint

Vier Stellen widersprechen CLAUDE.md oder stehen auf dessen Liste der Taint-Quellen:

- `ImprovedForever_Immersion/NpcDialog.lua:1657`: `sf:SetVerticalScroll` auf dem Quest-Scrollframe des Spiels (Eigenschaft eines Spiel-Frames).
- `NpcDialog.lua:1324`: `SmartNavigation_MarkFrameIgnored` / `SmartNavigation_ClearIgnoreStatus` (Fenster-Code des Spiels, der SmartNavigation steuert).
- `ImprovedForever_Addons/Page.lua:110`: `OpenSettingsPanel` aus Addon-Code führt zu `ShowUIPanel` und zum `FrameShown` des Managers; `securecallfunction` entfernt Taint nicht.
- `Menu.lua:565`: `hooksecurefunc` auf dem Fenster-Manager, CLAUDE.md sagt "nur lesen". Vermutlich harmlos.

Recherche im Quellcode von Forever (Ketho/wow-ui-source-forever):

- Die Kette beim Schließen: `FrameHidden` des Managers, Bindungsstapel, `CheckCoreBindingActive`, `UpdateInteractIcons`, das geschützte `SetPreferredGamepadInteractTarget` (`Blizzard_GamepadActionBars/MainActionBarFrame.lua:373`). Läuft dort etwas mit Taint oder liest einen von Addon-Code geschriebenen Wert, wird es blockiert. `Hide`/`Show` aus Addon-Code führt OnHide/OnShow des Spiels mit unserem Taint aus; das ist der belegte Weg. Für `SetAlpha`/`SetPoint` ist er nicht belegt: Die Regel kam mit a24f4cd (MarkG, 12.10.) zusammen mit mehreren anderen Änderungen.
- `SmartNavigation_MarkFrameIgnored` geht über `SecureHelper`; Blizzard schreibt dazu "may be set without causing taint (only while out of combat)" (`Utility.lua:14`). Gedacht für Addons, unser Aufruf ist außerhalb des Kampfs. Ausnahme.
- `C_SettingsUtil.OpenSettingsPanel` feuert `SETTINGS_PANEL_OPEN`; das Panel öffnet sich im eigenen Event-Handler (`Blizzard_SettingsPanel.lua:145`). Das ist der Weg, den `Settings.OpenToCategory` jedes Addons nimmt. Ausnahme; das `securecallfunction` drumherum bewirkt nichts.
- `FrameShown`/`FrameHidden` des Managers und einige SmartNavigation-Funktionen (`SetTargetButtonForFrame`, `SetScrollFrameForFrame`, `SelectFirstButton`) sind per `SecureHelper:WrapFunction` außerhalb des Kampfs für Addons freigegeben; trotzdem hat MarkG Taint beim Aufruf von `FrameShown` gemessen. Die Regel bleibt.
- `SetVerticalScroll` auf dem Quest-Scrollfeld: SmartNavigation erreicht nur Knöpfe im sichtbaren Bereich (`IsButtonValid`) und scrollt nur zu denen. Kein freigegebener Weg scrollt hin; die Alternative ist der rechte Stick des Spiels (kein Auto-Scroll). Das Scrollen führt `ScrollFrame_OnVerticalScroll` des Spiels mit unserem Taint aus.
- `hooksecurefunc` ist der dokumentierte Weg, ohne Taint mitzulesen. Ausnahme.

- [ ] Taint-Log (`/console taintLog 1`) für jede Stelle je dreimal: Fenster mit Pad-Fokus danach schließen, kein `ADDON_ACTION_BLOCKED`
- [x] Je Stelle entschieden: drei stehen als Ausnahmen in `docs/taint.md` (dazu die Minimap aus `minimap-square.md`, Taint-Log Test 93) (CLAUDE.md verweist darauf; Taint-Log je offen, Test 69); `SetVerticalScroll` erst nach dem Taint-Log (sonst rechter Stick)
- [x] CLAUDE.md und Code stimmen überein (Kommentare an den Stellen nennen die Liste, Branch `docs/taint-exceptions`)

Depends on: none
Kind: decision

- [ ] Neu aus dem Plan-Review: `Menu.lua:596` ruft `GamepadRadial:Hide()` (eine Eigenschaft eines Spielfensters), steht nicht in `docs/taint.md`; entscheiden: Ausnahme mit Taint-Log oder `IF.Focus.Fade`

### S-61 Auren-Anzahl aus `UNIT_AURA`

`ImprovedForever_Immersion/BuffTimeline.lua:455-470` fragt die Anzahl mit 5 Hz ab (zwei Tabellen je Abfrage). Im Kampf bleibt sie beim Stand davor, neue Auren können also über drei Zeilen hinausgehen. `:540` hat ein pcall um einen eigenen Fontstring.

- [ ] Sonde: liefert `GetUnitAuraInstanceIDs` oder `UNIT_AURA` updateInfo im Kampf lesbare Zahlen?
- [ ] Die Anzahl kommt aus dem Ereignis, nicht aus dem Takt
- [x] Das pcall bei `:540` ist entfernt

Depends on: none
Kind: spike

### S-64 Offene Entscheidungen

- [x] Beliebige Addon-Fenster: mit wenig Aufwand erkennen (S-32, über `UISpecialFrames`); was darüber hinausgeht, ist Sache der jeweiligen Addons
- [ ] Ist `UnitIsUnit(unit, "target")` auf Forever im Kampf geheim? Prüfung steht in Test 34 in `ForeverTestPad/tests/tests.md`; wenn ja, anderen Weg suchen

Depends on: none
Kind: decision

## Geprüft und verworfen

- Kanten von Begleiter- und Gruppenkarten: Karten werden in der Größe gesetzt, nicht skaliert; `GetRight` ist in UIParent-Einheiten.
- `IF.InCombat` bei `PLAYER_REGEN_DISABLED`: ist `InCombatLockdown`, dann noch falsch; Freigaben klappen.
- Addons-Seite im Kampf: `menu.Open` verweigert, Kampf schließt das Fenster. `P:Jump`: keine Gruppe ist leer.
- Navigator-Legende mit der Maus: blendet sich selbst aus. `F.Fade` / `F.Refade` mit `nil`: sicher.
- Settings-Cache: `db.interface` wird nie ersetzt.
- Abklingzeit-Wechsel: der direkte Tausch war schon in `Cooldown()` behandelt; `ClearCooldown` deckt die leere Kachel.
