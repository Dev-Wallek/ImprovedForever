# Rückmeldungen Dezember

Ziel: „Add Task“ und die Tasten-Hinweise in den Legenden des Spiels sitzen ruhig an ihrem Platz, Finanzen und Tagebuch lassen sich ganz mit der Maus bedienen.

### S-363 Hinweise neben der Legende des Spiels ohne Flackern
Der Hinweis „Tasks“ beim Händler flackert, solange der Cursor auf einer Ware steht. Ursache: der Tooltip der Ware ruft etwa fünfmal je Sekunde `MerchantFrame.footer:Refresh()` auf (`MerchantItemButton_OnEnter` als `UpdateTooltip`), das Spiel setzt dabei die Breite seiner Legende (`promptContainerFrame`) zurück, und `PlacePrompt` in `ImprovedForever_Auction/VendorTasks.lua` zieht sie im nächsten Bild wieder auf. Dasselbe tut `PlaceInLegend` in `ImprovedForever_Auction/TaskCraft.lua` („Add Task“ im Berufsfenster). Beide verändern damit einen Rahmen des Spiels, was `CLAUDE.md` verbietet. `ImprovedForever_Junk/Destroy.lua` (`PlaceLootPrompt`, „Destroy“ am Loot-Fenster) macht es richtig: der Hinweis hängt an der rechten Kante der Spiel-Legende und ändert sie nicht.
Ein gemeinsamer Helfer im Kern (`ImprovedForever/Pad.lua`, neben `IF.InputLegend`) baut den Hinweis und hängt ihn an die Legende; Händler, Berufsfenster und Loot-Fenster nutzen ihn, ihre drei Kopien fallen weg. Der Rahmen gehört zu `UIParent`, nie zu einem Fenster des Spiels, und die Legende des Spiels wird nur gelesen. Tasten (Y beim Händler und am Loot-Fenster, R2 gehalten + A im Berufsfenster), die Bedingungen, wann ein Hinweis steht, und die Maus-Knöpfe „Tasks“ und „+ Add Task“ bleiben, wie sie sind.
Question: Wie sieht der Hinweis neben der Spiel-Legende aus: eigenes Feld direkt angesetzt, eigenes Feld mit Abstand, oder ohne Feld?
- [ ] Check in `tools/loadcheck.lua`: beim Händler und im Berufsfenster setzt unser Code nie Breite, Größe oder Anker der Spiel-Legende (`promptContainerFrame`); der Hinweis bleibt sichtbar und am selben Platz, wenn das Spiel die Legende mehrmals auf ihre Breite zurücksetzt
- [ ] Check in `tools/loadcheck.lua`: der Hinweis verschwindet mit der Spiel-Legende, beim Öffnen unseres Fensters und im Kampf, und kommt danach wieder; Y öffnet die Tasks beim Händler, R2 gehalten + A „Add Task“
- [ ] `setWidth`, `baseWidth`, `GiveBackWidth` und die drei eigenen Hinweis-Rahmen sind weg
- [ ] `luajit tools/loadcheck.lua each` grün

Depends on: none

### S-364 „Add Task“ unter dem Task-Fenster
„Add Task“ (`ImprovedForeverTask`, `ImprovedForever_Auction/TaskCraft.lua`) steht bei offenem Task-Fenster (`ImprovedForeverProfessionTasks`, `ImprovedForever_Auction/ProfessionTasks.lua`) rechts davon, weit weg vom Rezept, weil `IF.Focus.Dock` jedes früher geöffnete eigene Fenster mitzählt (`TakenRight`). Es soll unter dem Task-Fenster stehen, das offen bleibt; ohne Task-Fenster steht es an dessen Platz neben dem Berufsfenster, wie heute.
Der Platz kommt aus `ImprovedForever/Focus.lua` (`F.Dock` mit einer Option `below`, ausgewertet in `F.Place`), nicht aus einem Anker im Modul.
- [ ] Check in `tools/loadcheck.lua`: bei offenem Task-Fenster steht „Add Task“ mit gleicher linker Kante 10 unter dessen Unterkante; wächst das Task-Fenster, rückt es nach; beide überlappen nie
- [ ] Check in `tools/loadcheck.lua`: ohne Task-Fenster steht „Add Task“ neben dem Berufsfenster; passt es nicht unter ein langes Task-Fenster, steht es rechts davon
- [ ] Check in `tools/loadcheck.lua`: geht das Task-Fenster erst auf, während „Add Task“ offen ist, steht es trotzdem direkt neben dem Berufsfenster
- [ ] `luajit tools/loadcheck.lua each` grün

Depends on: none

### S-365 Finanzen und Tagebuch: Knöpfe mit der Maus
Mit der Maus fehlen unter beiden Fenstern die Knöpfe (`legend:Set(nil)` ohne Pad in `FinancesWindow.lua` und `DiaryWindow.lua`), Filter, Charaktere und Zurück gehen in Finanzen so nur mit dem Pad. Lösung wie in `DamageWindow.lua`: die Legende auch mit der Maus setzen, `legend:SetPress(pad.catcher)`, die Reihe unten rechts am Fenster.
- [ ] Check in `tools/loadcheck.lua`: ohne Pad zeigen beide Fenster ihre Knöpfe; in Finanzen wechseln Filter, Charaktere und Zurück per Klick, im Tagebuch schließt Close
- [ ] Check in `tools/loadcheck.lua`: mit dem Pad bleibt die Legende wie vorher
- [ ] `luajit tools/loadcheck.lua each` grün

Depends on: none
