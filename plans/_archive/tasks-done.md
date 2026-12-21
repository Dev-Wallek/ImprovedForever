# Erledigt aus `tasks.md`

### S-311 Gleiche Tasten in allen Task-Listen
Die gemeinsame Task-Liste (`IF.TaskList`, Auktionshaus-Reiter Tasks und Händler-Reiter Tasks) bekommt: X halten entfernt die gewählte Task, Y öffnet das Menü (Anzahl, Entfernen) wie heute über der Questliste, Maus Rechtsklick dasselbe Menü. Legende nennt beides. Das Menü und das Entfernen sind eine Funktion für alle Listen (heute nur in `Tasks.lua` beim Tracker).
- [x] Check: im Auktionshaus-Reiter Tasks entfernt X gehalten die gewählte Task, kurz gedrückt nichts
- [x] Check: Y öffnet Anzahl/Entfernen; eine geänderte Anzahl ändert, was noch fehlt
- [ ] Check: Händler-Reiter verhält sich gleich; Rechtsklick öffnet das Menü

Depends on: none

### S-312 Task-Fenster neben dem Berufsfenster
Variante A: ein eigenes Fenster „<Beruf> tasks“ öffnet mit dem Berufsfenster, wenn dieser Beruf Tasks hat, angedockt wie Add Task (`IF.Focus.Dock`, `IF.Focus.Switch` für L2/R2, Glanz, Legende). Zeigt nur die Tasks dieses Berufs mit Fortschritt und was noch fehlt; A öffnet das Rezept im Berufsfenster, X halten / Y wie S-311. Add Task und das Task-Fenster offen zugleich: Add Task liegt daneben und hat das Pad; nach dem Hinzufügen steht die neue Task in der Liste. Maus: Klick, Rechtsklick, Rad, Schließknopf.
- [x] Check: Alchemie mit zwei Alchemie-Tasks und einer Schmiede-Task zeigt genau die zwei
- [x] Check: ohne Tasks dieses Berufs öffnet kein Fenster; die letzte entfernt, schließt es
- [x] Check: L2/R2 wechseln zwischen Berufsfenster und Task-Fenster; A wählt das Rezept aus
- [x] Check: Höhe aus dem Inhalt, die längste Liste scrollt im Rahmen
- [x] Check in `tools/loadcheck.lua`: ein Berufswechsel im offenen Fenster (`TRADE_SKILL_LIST_UPDATE`, `IsDataSourceChanging` erst true, dann false) tauscht die Tasks erst nach false; Schließen des Berufsfensters während des Wechsels schließt das Task-Fenster

Decided (21.12.): Neubau auf Basis von `9c5dcc2` (zurückgenommen in 8f7ba73, 5629c47, f4fd449), dazu: (1) `IsDataSourceChanging` im ProfRig von `tools/loadcheck.lua` gestubbt; (2) die Sperre während des Datenwechsels nur beim Lesen der Rezepte, Schließen wartet nie darauf; (3) `TRADE_SKILL_CLOSE` (Übersicht, Beruf verlernt) schließt das Fenster; (4) kein Task-Fenster bei verlinktem oder Gilden-Beruf (`IsTradeSkillLinked`/`IsTradeSkillGuild`); (5) `dismissed` fällt beim Wechsel der professionID weg.
Decided (21.12.): CHANGELOG: die Zeilen von S-311 und S-312 stehen unter einem neuen `## Auction 0.11.0`, die TOC von Auction auf 0.11.0 (0.10.3 ist schon getaggt).
Depends on: S-311

### S-313 Liste über der Questliste entfernen
Das Tasks-Panel über der Questliste (`Tasks.lua`: Tracker-Teil, seine Tasten, Einstellungen, Checks, Testpad-Tests) fällt weg; seine Einstellungen werden beim Login gelöscht.
- [x] Check: mit Tasks erscheint über der Questliste nichts mehr; kein Code, Check oder Doku-Satz nennt das Panel noch
- [x] Check: `loadcheck each` grün
- [x] Check: das Task-Menü und X halten aus S-311 gehen im Auktionshaus und beim Händler weiter

Decided (21.12.): das gemeinsame Menü und Halten-zum-Entfernen aus S-311 (`TK.OnMenu`, `RemoveTask`, `MenuBox`, `RenderMenu`/`RenderQty`, `TK.OpenMenu`, `TK.MenuPress`, `TK.MenuRepeat`, `TK.MenuState`) bleiben; vorher vom Tracker lösen (`MenuChanged` und `TK.Changed` rufen `TK.RenderTracker`).
Decided: nur `ImprovedForever`; die Testpad-Tests zum Panel (Repo `ForeverTestPad`) entfernt Claude nach dem Lauf (21.12.).
Depends on: S-312

### S-329 Task-Fenster nach dem Kampf und Schließen beim Berufswechsel
`ImprovedForever_Auction/ProfessionTasks.lua`: `PLAYER_REGEN_ENABLED` ruft `PT.Update`, damit das Task-Fenster nach dem Kampf wieder aufgeht, solange das Berufsfenster offen ist. `OnHide` setzt `dismissedID` nur, wenn `IsDataSourceChanging` false ist; sonst wird das Schließen nicht einem Beruf zugeordnet.
- [ ] Check im ProfRig von `tools/loadcheck.lua`: Kampf bei offenem Berufsfenster mit Tasks schließt das Task-Fenster, Kampfende öffnet es wieder; ein mit B geschlossenes bleibt zu
- [ ] Check: B während `IsDataSourceChanging` true setzt kein `dismissedID` für den neuen Beruf

Depends on: S-312
