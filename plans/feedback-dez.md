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

### S-364 „Add Task“ am Platz des Task-Fensters
„Add Task“ (`ImprovedForeverTask`, `TaskCraft.lua`) steht bei offenem Task-Fenster (`ProfessionTasks.lua`) rechts davon, weit weg vom Rezept, weil `IF.Focus.Dock` jedes früher geöffnete eigene Fenster mitzählt.
Question: Nimmt „Add Task“ den Platz des Task-Fensters ein (dieses geht solange zu), oder steht es darunter?
- [ ] Check in `tools/loadcheck.lua`: bei offenem Task-Fenster geöffnet, steht „Add Task“ am gewählten Platz; beim Schließen (angelegt, abgebrochen) steht das Task-Fenster wieder da, mit der neuen Task, und das Berufsfenster hat das Pad
- [ ] Check in `tools/loadcheck.lua`: hatte der Spieler das Task-Fenster selbst geschlossen, bleibt es nach „Add Task“ zu; ändert sich die Task-Liste, während „Add Task“ offen ist, liegen nie beide übereinander
- [ ] Check in `tools/loadcheck.lua`: Kampfbeginn und Schließen des Berufsfensters schließen beide
- [ ] `luajit tools/loadcheck.lua each` grün

Depends on: none

### S-365 Finanzen und Tagebuch: Knöpfe mit der Maus
Mit der Maus fehlen unter beiden Fenstern die Knöpfe (`legend:Set(nil)` ohne Pad in `FinancesWindow.lua` und `DiaryWindow.lua`), Filter, Charaktere und Zurück gehen in Finanzen so nur mit dem Pad. Lösung wie in `DamageWindow.lua`: die Legende auch mit der Maus setzen, `legend:SetPress(pad.catcher)`, die Reihe unten rechts am Fenster.
- [ ] Check in `tools/loadcheck.lua`: ohne Pad zeigen beide Fenster ihre Knöpfe; in Finanzen wechseln Filter, Charaktere und Zurück per Klick, im Tagebuch schließt Close
- [ ] Check in `tools/loadcheck.lua`: mit dem Pad bleibt die Legende wie vorher
- [ ] `luajit tools/loadcheck.lua each` grün

Depends on: none
