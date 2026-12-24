# Rückmeldungen Dezember

Ziel: „Add Task“ und die Tasten-Hinweise in den Legenden des Spiels sitzen ruhig an ihrem Platz, Finanzen und Tagebuch lassen sich ganz mit der Maus bedienen.

### S-363 Hinweise neben der Legende des Spiels ohne Flackern
Der Hinweis „Tasks“ beim Händler flackert, solange der Cursor auf einer Ware steht. Ursache: der Tooltip der Ware ruft etwa fünfmal je Sekunde `MerchantFrame.footer:Refresh()` auf (`MerchantItemButton_OnEnter` als `UpdateTooltip`), das Spiel setzt dabei die Breite seiner Legende (`promptContainerFrame`) zurück, und `PlacePrompt` in `ImprovedForever_Auction/VendorTasks.lua` zieht sie im nächsten Bild wieder auf. Dasselbe tut `PlaceInLegend` in `ImprovedForever_Auction/TaskCraft.lua` („Add Task“ im Berufsfenster). Beide verändern damit einen Rahmen des Spiels, was `CLAUDE.md` verbietet. `ImprovedForever_Junk/Destroy.lua` (`PlaceLootPrompt`, „Destroy“ am Loot-Fenster) macht es richtig: der Hinweis hängt an der rechten Kante der Spiel-Legende und ändert sie nicht.
Ein gemeinsamer Helfer im Kern (`ImprovedForever/Pad.lua`, neben `IF.InputLegend`) baut den Hinweis und hängt ihn an die Legende; Händler, Berufsfenster und Loot-Fenster nutzen ihn, ihre drei Kopien fallen weg. Der Rahmen gehört zu `UIParent`, nie zu einem Fenster des Spiels, und die Legende des Spiels wird nur gelesen. Tasten (Y beim Händler und am Loot-Fenster, R2 gehalten + A im Berufsfenster), die Bedingungen, wann ein Hinweis steht, und die Maus-Knöpfe „Tasks“ und „+ Add Task“ bleiben, wie sie sind.
Decided: Look: a box of our own joined directly to the right edge of the game's legend box, in the look IF.InputLegend already draws (slot and neutral border), same top and bottom as the game's box, the borders merged by an overlap of 6 (as the game's own BORDER_MERGE_OFFSEET = -6).
Decided: The horizontal offset is one named constant in ImprovedForever/Pad.lua, so a separate box with a gap needs only that number changed. No setting for it.
Decided: The helper is built on IF.InputLegend in ImprovedForever/Pad.lua; it does not copy its drawing code. VendorTasks.lua, TaskCraft.lua and Destroy.lua keep only what they show and when.
Decided: The prompt frame's parent is UIParent, its strata is the one read from the game's box and its frame level is above the box's; it is not clamped to the screen, so it never slides over the game's legend.
Decided: Our code calls no setter on the game's legend, its promptContainerFrame, its footer or its windows; it only reads them and anchors our own frame to the box.
Decided: In the profession window the prompt keeps its two glyphs with the game's plus divider (R2 held + A), not the slash IF.InputLegend uses for its pairs; its text stays 'Add Task'. The vendor's stays 'Tasks' on Y, the loot window's 'Destroy' on Y.
Decided: The fallback box under the profession legend (addLegend / addPrompts in TaskCraft.lua) goes, since IF.InputLegend has its own fallback without the game's templates; TC.Probe keeps working.
Decided: The prompt is not laid out anew each frame: only when the game's box is another one or the prompt was hidden.
- [ ] Check in `tools/loadcheck.lua`: beim Händler und im Berufsfenster setzt unser Code nie Breite, Größe oder Anker der Spiel-Legende (`promptContainerFrame`); der Hinweis bleibt sichtbar und am selben Platz, wenn das Spiel die Legende mehrmals auf ihre Breite zurücksetzt
- [ ] Check in `tools/loadcheck.lua`: der Hinweis verschwindet mit der Spiel-Legende, beim Öffnen unseres Fensters und im Kampf, und kommt danach wieder; Y öffnet die Tasks beim Händler, R2 gehalten + A „Add Task“
- [x] `setWidth`, `baseWidth`, `GiveBackWidth` und die drei eigenen Hinweis-Rahmen sind weg
- [ ] `luajit tools/loadcheck.lua each` grün

Depends on: none

### S-364 „Add Task“ unter dem Task-Fenster
„Add Task“ (`ImprovedForeverTask`, `ImprovedForever_Auction/TaskCraft.lua`) steht bei offenem Task-Fenster (`ImprovedForeverProfessionTasks`, `ImprovedForever_Auction/ProfessionTasks.lua`) rechts davon, weit weg vom Rezept, weil `IF.Focus.Dock` jedes früher geöffnete eigene Fenster mitzählt (`TakenRight`). Es soll unter dem Task-Fenster stehen, das offen bleibt; ohne Task-Fenster steht es an dessen Platz neben dem Berufsfenster, wie heute.
Der Platz kommt aus `ImprovedForever/Focus.lua` (`F.Dock` mit einer Option `below`, ausgewertet in `F.Place`), nicht aus einem Anker im Modul.
Decided: F.Dock(win, opts) in ImprovedForever/Focus.lua gets opts.below, a function returning a frame or nil; while that frame is shown win is placed under it: same left edge, its top BESIDE_GAP (10) under the frame's bottom edge, scales handled as in Box and Beside.
Decided: It fits when win's bottom edge stays at least 50 above the bottom of UIParent (room for its button legend); BOTTOM_CLAMP does not apply to this case and win is never lifted over the frame above it. When it does not fit, the placement is the usual one: right of what is open along the top.
Decided: TakenRight(win) does not count a docked window whose opts.below() returns win, so the task window opened after Add Task still stands directly beside the profession window.
Decided: TaskCraft.lua passes below = function() return _G.ImprovedForeverProfessionTasks end; ProfessionTasks.lua itself, the pad focus, L2 / R2 and what opens or closes either window stay unchanged.
Decided: The comment block over F.Dock and the Placement section of CLAUDE.md each get one line on opts.below.
- [ ] Check in `tools/loadcheck.lua`: bei offenem Task-Fenster steht „Add Task“ mit gleicher linker Kante 10 unter dessen Unterkante; wächst das Task-Fenster, rückt es nach; beide überlappen nie
- [ ] Check in `tools/loadcheck.lua`: ohne Task-Fenster steht „Add Task“ neben dem Berufsfenster; passt es nicht unter ein langes Task-Fenster, steht es rechts davon
- [ ] Check in `tools/loadcheck.lua`: geht das Task-Fenster erst auf, während „Add Task“ offen ist, steht es trotzdem direkt neben dem Berufsfenster
- [ ] `luajit tools/loadcheck.lua each` grün

Depends on: none

### S-365 Finanzen und Tagebuch: Knöpfe mit der Maus
Mit der Maus fehlen unter beiden Fenstern die Knöpfe (`legend:Set(nil)` ohne Pad in `FinancesWindow.lua` und `DiaryWindow.lua`), Filter, Charaktere und Zurück gehen in Finanzen so nur mit dem Pad. Lösung wie in `DamageWindow.lua`: die Legende auch mit der Maus setzen, `legend:SetPress(pad.catcher)`, die Reihe unten rechts am Fenster.
Decided: Exactly as ImprovedForever_Damage/DamageWindow.lua does it: the defs are set when the window has the focus or the pad is not in use ('focused or not pad'), else nil. SetPress and the place of legend.row are already in both files and stay.
Decided: The buttons are what IF.InputLegend makes of the existing defs: Finances shows Filter, the characters switch, Bookings (only outside the detail view) and Back or Close; Diary shows Close. No new buttons, no new layout.
- [ ] Check in `tools/loadcheck.lua`: ohne Pad zeigen beide Fenster ihre Knöpfe; in Finanzen wechseln Filter, Charaktere und Zurück per Klick, im Tagebuch schließt Close
- [ ] Check in `tools/loadcheck.lua`: mit dem Pad bleibt die Legende wie vorher
- [ ] `luajit tools/loadcheck.lua each` grün

Depends on: none
