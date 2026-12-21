# Karte & Questlog: D-Pad links zwischen Belohnungen

In Forevers Fenster "Karte & Questlog" (`WorldMapFrame`, rechts die Quest-Details mit Belohnungen) springt D-Pad links auf der rechten Belohnung zur Weltkarte, statt die linke Belohnung zu fokussieren. Die Legende zeigt "X Fokus, Y Optionen, ✚ Weltkarte, B Zurück". Ziel dieser Datei: klären, ob ImprovedForever beteiligt ist und ob sich das ohne Taint beheben lässt. Nur Recherche, keine Umsetzung.

Diese Datei ist über `.git/info/exclude` von Git ausgeschlossen und landet nie im PR.

### S-1 Forevers Code lesen

Quelle: Ketho/wow-ui-source-forever, `Interface/AddOns/Blizzard_WorldMap/Blizzard_WorldMap.lua` (die Camelot-Überschreibung `Camelot/Blizzard_WorldMap.lua` ändert nur Overlay- und NavBar-Funktionen).

- [x] `WorldMapMixin:SetupGamepad` baut die Legende der Details als `questDetailsFooter` aus vier `PromptedBinding`s: X `FocusSelectedQuest`, Y `OpenQuestOptions`, D-Pad links `FocusMap` (Text `WORLD_MAP`, ohne Bedingung), B `CloseQuestDetails`. Das ist die Legende aus dem Befund
- [x] Daneben gibt es `questDetailCursorBindings`: D-Pad oben/rechts/unten `ActivateRewardsCursor`, D-Pad links `OnHitLeftEdge` (wechselt zur Karte, außer in einem Untermenü)
- [x] `ActivateRewardsCursor` setzt SmartNavigation auf die erste Belohnung (`MapQuestInfoRewardsFrame.RewardButtons[1]`) und schaltet nur `questDetailCursorBindings` ab, nicht den Footer. `DeactivateRewardsCursor` (beim Bildlauf von `QuestMapDetailsScrollFrame`) schaltet sie wieder an
- [x] Folge: Solange die Details den Fokus haben, bleibt die Footer-Bindung D-Pad links → `FocusMap` aktiv, auch wenn der Cursor auf einer Belohnung steht. Ein Druck nach links erreicht also nie SmartNavigations Schritt zur linken Belohnung, sondern wechselt zur Karte. Beim `focusMap` der Questliste hängt eine Bedingung (`IsMinimized`), beim Details-Footer fehlt jede Bedingung wie "nicht im Belohnungs-Cursor"
- [x] Vergleich: Forevers `QuestFrame` (NPC-Fenster, `Mainline/QuestFrame.lua`) hat keine D-Pad-links-Bindung im Footer; dort geht links zwischen Belohnungen

Depends on: none
Kind: research

### S-2 Berührt ImprovedForever das Fenster?

- [x] Kein Modul ändert die Bindungen, den Footer oder die Details der Weltkarte. Berührungspunkte im Code: `ImprovedForever_Wiki/WikiMap.lua` (eigener Data-Provider über `WorldMapFrame:AddDataProvider`, `HookScript("OnHide")`), `ImprovedForever_Map/PeekMap.lua` (blendet beim Spähen Kinder der Karte per Alpha aus, nur während des Spähens), `ImprovedForever/Touchpad.lua` (`SetFrameRef` auf die Karte für einen sicheren Klick), `ImprovedForever_Immersion/QuestPeek.lua` (Menüeintrag `QuestMapFrame_OpenToQuestDetails`)
- [x] Quest Tracker (`Tracker/Pad.lua`) und `IF.Focus` lesen nur SmartNavigation bzw. den Frame-Manager
- [x] Erwartung: Das Verhalten ist Forevers eigenes und tritt auch ohne ImprovedForever auf (S-4 prüft das)

Depends on: S-1
Kind: research

### S-3 Lösungswege ohne Taint

- [x] Nicht erlaubt laut `CLAUDE.md`: die Footer-Bindung abschalten oder ändern (`GamepadMode`-/Footer-Aufrufe aus Addon-Code), eine eigene Override-Bindung für D-Pad links, solange die Karte den Fokus hat (Pad-Tasten des Spiels nehmen oder binden), `FocusDetails`/`SmartNavigation:SelectButton` nach dem Sprung aufrufen (Fenstercode, der SmartNavigation steuert). Jeder dieser Wege taintet das Schließen des Fensters
- [x] Taint-frei bleibt nur Lesen und Anzeigen (z. B. ein `hooksecurefunc(WorldMapFrame, "FocusMap", …)` zum Protokollieren). Damit lässt sich der Sprung nicht verhindern
- [x] Empfehlung: kein Fix in ImprovedForever; Meldung an Forever (Bedingung "nicht `rewardCursorActive`" für die D-Pad-links-Bindung des Details-Footers, oder links im Belohnungs-Cursor an SmartNavigation geben). Ausweg für Spieler: zur linken Belohnung über D-Pad hoch/runter bzw. den rechten Stick, falls die Anordnung das erlaubt (S-4 prüft es)

Depends on: S-1, S-2
Kind: decision

### S-4 Kleinste Prüfung im Spiel

1. Im Addon-Menü alle ImprovedForever-Module aus, `/reload`.
2. Karte & Questlog öffnen, eine Quest mit zwei Belohnungen nebeneinander öffnen, mit D-Pad rechts auf die rechte Belohnung, D-Pad links drücken.
3. Springt es zur Weltkarte, ist es Forevers Verhalten (S-3 gilt). Bleibt es bei den Belohnungen, Module einzeln wieder einschalten (zuerst Map, Wiki, Quest Tracker), bis der Sprung zurückkommt.
4. Zusätzlich auf der rechten Belohnung D-Pad hoch und runter versuchen und notieren, ob die linke Belohnung so erreichbar ist.
5. Module wieder einschalten, `/reload`.

- [x] Du führst S-4 aus und trägst das Ergebnis ein: springt auch mit allen Modulen aus zur Weltkarte (Forevers Verhalten)
- [x] Du entscheidest: an Forever melden (Text in `forever-bugreport.md`)

Depends on: S-3
Kind: human
