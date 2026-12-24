# Immersion: Questbelohnung mit dem Controller wählen

Mit dem NPC-Dialog von ImprovedForever_Immersion lässt sich am Controller nicht jede Belohnung einer Quest auswählen, und was unser Dialog hervorhebt, ist nicht immer das, worauf das Pad steht. Ziel ist ein Pull Request an `markgravity/ImprovedForever`, nach dem jede Belohnung erreichbar ist und der Dialog genau die Belohnung zeigt, die A wählt.

Die Pläne liegen nur auf `test/all` und landen nie im PR.

Stand aus dem Code: Unser Dialog ist am Pad nur Anzeige. Das Spiel-Fenster `QuestFrame` läuft unsichtbar darunter (`IF.Focus.Fade`, `NpcDialog.lua:1677-1689`) und behält D-Pad, A und B (`NpcDialog.lua:12-20`); SmartNavigation bewegt sich also über die unsichtbaren Knöpfe `QuestInfoRewardsFrameQuestInfoItem<n>` im `QuestRewardScrollFrame`. Wir zeigen alle Wahl-Belohnungen in einer waagerechten Reihe (`Rewards` `NpcDialog.lua:466-479`, Aufbau `NpcDialog.lua:1338-1365`) und leuchten pro Frame den Knopf auf, der zu SmartNavigations aktuellem Knopf passt (`KeyOf` `NpcDialog.lua:1467-1484`, `Tick` `NpcDialog.lua:1763-1771`). Passt keiner, leuchtet `Fallback` die erste Wahl-Belohnung, solange noch nichts gewählt ist (`NpcDialog.lua:1490-1496`). Der goldene Ring zeigt zuerst die Maus-Wahl, erst dann `QuestInfoFrame.itemChoice` (`Chosen` `NpcDialog.lua:482-486`); mit dem Pad schließt das Spiel-Fenster die Quest mit seiner eigenen Wahl ab. Die Bildlauf-Hilfe des Spiels (`GamepadScrollBarHint`) blenden wir aus (`NpcDialog.lua:1463`). Das Protokoll `IF.db.ndLog` vom 15.11. (Quest "Medaillon der Burning Blade") zeigt: Der Cursor erreichte nur `Item1` und `Item2`; D-Pad rechts von `Item1` und hoch von `Item2` landeten auf einem namenlosen Kind von `QuestFrame` (`key=nil`, dort leuchtet unser Dialog per `Fallback` Belohnung 1), `itemChoice` blieb 0. Wie viele Belohnungen die Quest anbot, steht nicht im Protokoll.

Vermutungen, wahrscheinlichste zuerst:
- V1: SmartNavigation erreicht die Knöpfe nur nach der Lage im unsichtbaren Spiel-Fenster; untere Belohnungen liegen außerhalb des sichtbaren Bereichs von `QuestRewardScrollFrame` (dort zwei Spalten, bei uns eine Reihe) und werden erst nach Bildlauf mit dem rechten Stick erreichbar, den wir nicht anzeigen. Beleg: nur Item1/Item2 im Protokoll, rechts von Item1 kommt nicht Item2.
- V2: Steht der Cursor auf dem namenlosen Element, leuchtet unser Dialog trotzdem Belohnung 1 (`Fallback`); Hervorhebung und tatsächliche Pad-Position laufen auseinander, so kommt eine falsche Wahl zustande.
- V3: Eine Maus- oder Touch-Wahl (Steam Deck) überdeckt die Pad-Wahl im Ring (`Chosen`), das Spiel schließt aber mit `itemChoice` ab.
- V4 (unwahrscheinlich): Belohnungen ohne geladenes Symbol fehlen in unserer Reihe (`QuestItems` `NpcDialog.lua:456-464`), bis `QUEST_ITEM_UPDATE` kommt.

### S-3 Umsetzung

Änderungen nur in `ImprovedForever_Immersion/NpcDialog.lua`, nach der Wahl in S-2. Keine Pad-Taste übernommen; einziger Eingriff in einen Spiel-Rahmen ist der Bildlauf aus S-2.

- [x] Jede Wahl-Belohnung ist mit dem Pad erreichbar (im Spiel, Annahme- und Abgabeseite, nur D-Pad)
- [x] Unser Dialog leuchtet nur die Belohnung, auf der SmartNavigation steht, sonst nichts (`Fallback`)
- [ ] Der goldene Ring zeigt mit dem Pad die Wahl, mit der A abschließt (nicht geändert, V3 offen)
- [ ] Maus-Wahl und Abschluss per Klick funktionieren wie vorher (Code unberührt, im Spiel prüfen)
- [ ] Tooltip erscheint mit dem Pad auf jeder Belohnung, auch bei nur einer festen Belohnung (im Spiel)
- [x] Befund Test 2: Wahl-Belohnungen gehen nur mit dem D-Pad. Eine feste Belohnung ("Ein geistvolles Getränk") brauchte erst D-Pad, dann rechten Stick. `ndLog` zeigt für diese Seite zwei `build detail` 0,04 s nacheinander; Forevers `QuestFrame_OnEvent` (`Mainline/QuestFrame.lua`) baut bei `QUEST_ITEM_UPDATE` (Gegenstandsdaten kommen nach) und `LEARNED_SPELL_IN_SKILL_LINE` die Belohnungen neu und ruft `ScrollBar:ScrollToBegin()`. `RevealRewards` lief nur einmal pro Seite, vorher, und das Spiel scrollte danach wieder nach oben. Fix: beide Ereignisse setzen `revealed` zurück, der nächste Tick scrollt erneut
- [ ] Im Spiel: feste Einzel-Belohnung (Quest mit noch nicht geladenem Gegenstand, z. B. frisch nach dem Einloggen) nur mit dem D-Pad erreichbar, Tooltip erscheint
- [x] Befund Test 3: Auf der Abgabeseite ("Benötigte Gegenstände", `QuestProgressItem1`, `type=required`) leuchtete nichts und der Tooltip stand oben links am unsichtbaren Spiel-Knopf. Ursache: `KeyOf` kannte nur `choice`/`reward`, also fand weder `Point` noch `FollowTip` unser Symbol. Jetzt auch `required`; Währungs-Knöpfe (`objectType = "currency"`, gleicher Index wie ein Gegenstand) werden übergangen, da unser Dialog nur Gegenstände zeigt
- [x] Im Spiel: Abgabeseite mit benötigten Gegenständen, das Pad auf einem leuchtet unser Symbol, Tooltip an unserem Dialog
- [x] Befund Test 4: Auf der Abgabeseite ging der erste D-Pad-Druck nicht zum Gegenstand, sondern oben links zu einem Knopf mit Tooltip „Im „Kompendium von Azeroth“ öffnen“, daneben „Mitwirken“. Beides ist Spoken_Quests, nicht der Tracker: `UI/OpenInCompendium.lua` setzt seinen Kompendium-Knopf als Kind in `QuestFrame` (oben rechts im unsichtbaren Fenster), `UI/ContributeButton.lua` und `UI/DialogPlayButton.lua` ihre Knöpfe auf `UIParent` daneben. Forevers `QuestFrame.FocusGamepad` hält den Cursor auf der Abgabeseite an; der erste D-Pad-Druck ruft `SmartNavigation:SelectFirstButton` → `FindTopLeftButton`, das Hauptgruppen-Knöpfe vor Bildlauf-Knöpfen prüft und nur ersetzt, was zugleich weiter links und höher liegt; der Kompendium-Knopf liegt am höchsten, also gewinnt er. Fix in `FadeSubtitle` (`NpcDialog.lua`): solange unser Dialog zeigt, markiert `SmartNavigation_MarkFrameIgnored` den Kompendium-Knopf (Spokens Rahmen, die Markierung setzt Forevers `SecureHelper` sicher, im Kampf ausgelassen), danach `SmartNavigation_ClearIgnoreStatus`; Zuhören und Mitwirken werden mit `IF.Focus.Fade` ausgeblendet. Vorbild: unser Tracker-Fork ruft `SmartNavigation_MarkFrameIgnored` ebenso. Grenze: stand der Cursor auf dieser Seite schon einmal auf dem Knopf (`lastButton`), wählt Forever ihn weiter
- [x] Im Spiel: Abgabeseite, erster D-Pad-Druck auf dem ersten benötigten Gegenstand, kein Kompendium-Tooltip, kein „Mitwirken“ über dem Tracker; mit ausgeschaltetem Dialog (Option) erreicht das Pad den Kompendium-Knopf wieder; Schließen ohne Taint-Fehler
- [x] Befund Test 5: Bei mehr als zwei Wahl-Belohnungen zeigte unser Dialog eine Reihe, der Cursor läuft aber über das Raster des Spiel-Fensters (zwei je Zeile, Belohnung 3 unter 1), also ging „rechts“ von Belohnung 2 ins Leere. Jetzt liegen unsere Symbole im selben Raster: zwei je Zeile, die festen Belohnungen ab einer neuen Zeile unter den Wahl-Belohnungen (Forevers `QuestInfo_ShowRewards`: `BeginRewardsSection` vor jedem Abschnitt, sonst zwei Elemente je Zeile), die benötigten Gegenstände ebenso (`QuestProgressItem<n>` in `QuestFrame.xml`). Die Zwei steht im Spiel fest im Code, lässt sich also nicht auslesen. Grenze: Währungen und Belohnungen ohne geladenes Symbol zeigt unser Dialog nicht; steht so eine vor einem Gegenstand im selben Abschnitt, verrutscht unser Raster gegenüber dem des Spiels
- [x] Im Spiel: 2, 3 und 4+ Wahl-Belohnungen, Wahl + feste Belohnung, benötigte Gegenstände: jede D-Pad-Richtung leuchtet das Symbol, das in dieser Richtung liegt; Tooltip und Ring wie vorher
- [x] `luajit -bl` ohne Fehler, keine neuen globalen Namen, `luajit tools/loadcheck.lua each` läuft durch
- [x] Du hast es im Spiel mit einer Quest mit drei oder mehr Belohnungen bestätigt, ohne Taint-Fehler beim Schließen

Depends on: S-2

### S-4 Compendium-Knopf nach dem Kampf

Ein im Kampf geschlossener Dialog lässt den Compendium-Knopf für das D-Pad ausgeblendet (`FadeSubtitle` überspringt das Freigeben im Kampf, `NpcDialog.lua:1323`).
Decided: In ImprovedForever_Immersion/NpcDialog.lua the clearing FadeSubtitle(false) skips in combat is made up at PLAYER_REGEN_ENABLED, only when our dialog is not shown and giverIgnored is still set; no timer and no polling.
Decided: SmartNavigation_ClearIgnoreStatus is called on the button that was marked (giverIgnored), never in combat.
Decided: A check in tools/loadcheck.lua closes the dialog in combat, ends the combat and expects exactly one SmartNavigation_ClearIgnoreStatus on that button; a dialog open at the end of combat keeps the mark.

- [ ] Bei `PLAYER_REGEN_ENABLED` nachgeholt

Depends on: none
