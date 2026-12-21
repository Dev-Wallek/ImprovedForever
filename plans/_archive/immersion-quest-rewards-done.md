# Erledigt aus `immersion-quest-rewards.md`

### S-1 Prüfung im Spiel

Eine Quest mit mindestens drei Wahl-Belohnungen abgeben, einmal mit und einmal ohne unseren Dialog.

1. `/reload` (frisches `ndLog`, es fasst nur 400 Zeilen), dann `/tp probe start`.
2. Beim NPC die Belohnungsseite öffnen, aber nichts abschließen.
3. `/tp probe frame QuestInfoRewardsFrame` und `/tp probe frame QuestRewardScrollFrame`.
4. Von jeder Belohnung aus jede D-Pad-Richtung drücken und notieren, was unser Dialog leuchtet. Dann den rechten Stick nach unten halten und erneut versuchen, Belohnung 3 und 4 zu erreichen.
5. `/tp probe stop`, mit B abbrechen, im Immersion-Tab "NPC dialog as subtitles" ausschalten, Schritte 2 und 4 im Spiel-Fenster wiederholen (Kontrolle), Option wieder einschalten, `/reload`.

- [x] Messung statt der Schritte: Quest "Die Bürde eines Peons", Annahme-Seite, zwei Wahl-Belohnungen (`QuestInfoRewardsFrameQuestInfoItem1`/`Item2` in `QuestInfoRewardsFrame` im `QuestDetailScrollFrame`). Das D-Pad blieb ~60 Drücke in allen Richtungen auf Item1; erst nach Bildlauf mit dem rechten Stick erreichte D-Pad rechts Item2. Laut dir muss der Bildlauf des Spiel-Fensters unten stehen, damit Belohnungen wählbar sind, und er steht dort nicht von selbst
- [x] Das namenlose `QuestFrame`-Kind war Spoken_Quests' Compendium-Knopf (S-3, Test 4)

Depends on: none
Kind: human

### S-2 Lösungsweg festlegen

Nach S-1 eine der Möglichkeiten: (a) Erreicht das Spiel-Fenster allein alle Belohnungen, liegt es an uns: unsere Anordnung folgt dem Raster des Spiel-Fensters, und wir zeigen den Bildlauf-Hinweis bzw. lassen `GamepadScrollBarHint` sichtbar. (b) Erreicht auch das Spiel-Fenster nicht alle, ist es Forevers Fenster; dann bleibt uns nur, den Hinweis auf den Stick zu zeigen, denn D-Pad übernehmen oder Spiel-Rahmen scrollen verbietet `CLAUDE.md` (Taint). In beiden Fällen: `Fallback` leuchtet nichts mehr, wenn der Cursor auf einem Element ohne Gegenstück steht, und der Ring zeigt mit dem Pad `itemChoice`.

- [x] Gewählt (Auftrag): weder (a) noch (b), sondern (c): Wir scrollen das Spiel-Fenster selbst. `RevealRewards` setzt mit dem Pad einmal pro Seite (Art + Questtitel, zurückgesetzt in `Off`) den Bildlauf von `d.scrollFrame` (`QuestDetailScrollFrame` / `QuestRewardScrollFrame`) so, dass die Oberkante von `QuestInfoRewardsFrame` oben im Sichtbereich liegt (auf `GetVerticalScrollRange` begrenzt, also bei kurzen Belohnungen ganz unten). Nur auf Annahme- und Abgabeseite mit Belohnungs-Gegenständen (Wahl oder fest), nur außerhalb des Kampfs, nur solange das Spiel-Fenster den Pad-Fokus hat; der rechte Stick scrollt danach weiter frei
- [x] Widerspruch zu `CLAUDE.md` ("Never set a property of the game's frames ... it taints them") und zum Text oben ("Spiel-Rahmen scrollen verbietet CLAUDE.md"): `SetVerticalScroll` ist so ein Aufruf, und der `OnVerticalScroll`-Handler des Spiels läuft dabei mit unserem Taint. Es gibt keinen taint-freien Weg zum Scrollen (Alpha-/Translations-Animationen ändern nicht, was SmartNavigation sieht; SmartNavigation aufrufen verbietet `CLAUDE.md` ebenso). Deshalb gilt S-3 erst nach der Taint-Prüfung als fertig; zeigt sie Fehler beim Schließen, Rückfall auf (b): Stick-Hinweis zeigen statt scrollen
- [x] `Fallback` leuchtet nichts mehr, solange Abschließen auf eine Wahl wartet und der Cursor auf keinem unserer Elemente steht (vorher Belohnung 1)
- [x] Neuer Befund Tooltips: Mit dem Pad zeigte unser Dialog den Tooltip einer Belohnung nur, wenn SmartNavigation auf dem unsichtbaren Spiel-Knopf stand und das Spiel dafür seinen Tooltip zeigte (`FollowTip`). Feste Belohnungen und Einzel-Wahl wurden nie gescrollt (zuerst nur bei 2+ Wahl), also nie erreicht. Jetzt: `RevealRewards` scrollt bei jeder Seite mit Belohnungs-Gegenständen; `FollowTip` zeigt den Tooltip selbst, sobald der Cursor auf einer Belohnung ankommt, und übernimmt weiter den des Spiels
- [x] Du bestätigst (c) nach dem Test oder wählst (b): (c) bestätigt

Depends on: S-1
Kind: decision

### S-5 Alle Belohnungen zeigen

Entscheidung (Auftrag): unser Dialog zeigt alles, was das Spiel-Fenster als Belohnung listet. Zauber und Währungen als Symbole im Raster (D-Pad, Leuchten, Tooltip wie bei Gegenständen), Titel, Fertigkeitspunkte, Ruf und Ehre als Zeilen unter „270 EP“. APIs genau wie Forevers `QuestInfo_ShowRewards` (`Mainline/QuestInfo.lua`, Forever lädt die Mainline-Fassung): `C_QuestInfoSystem.GetQuestRewardSpells`/`GetQuestRewardSpellInfo` (nur noch nicht bekannte, `C_SpellBook.IsSpellInSpellBook`, nach Zauberart sortiert), `C_QuestInfoSystem.GetQuestRewardCurrencies` (mit `CurrencyContainerUtil`), Wahl-Währungen über `GetQuestItemInfoLootType` == 1 und `C_QuestOffer.GetQuestRewardCurrencyInfo`, `GetRewardTitle`, `GetRewardSkillPoints`, `GetRewardHonor`, Ruf nur `C_QuestOffer.GetQuestOfferMajorFactionReputationRewards` (das Spiel-Fenster zeigt keinen anderen Ruf). Tooltips: `SetSpellByID`, `SetQuestCurrency`, `SetQuestItem`.

Abweichung vom Auftrag: Reihenfolge wie im Spiel-Fenster (Wahl, Zauber, feste Gegenstände, Währungen), nicht „Gegenstände, Zauber, Währungen“, sonst passen die D-Pad-Richtungen nicht zum Raster. Zauber stehen wie im Spiel je in einer eigenen Zeile links; Währungen setzen die Zeilen der festen Gegenstände fort.

- [x] Raster: Wahl (Gegenstand oder Währung), Zauber eine je Zeile, feste Gegenstände und Währungen ab neuer Zeile zwei je Zeile (`Rewards`, Aufbau in `Build`)
- [x] `KeyOf`: Zauber-Knopf (`rewardSpellID`) → `spell:<id>`, Währungs-Knopf → `reward:c<n>`/`choice:c<n>`, Gegenstand weiter `reward:<n>` (Loadcheck „immersion quest rewards“)
- [x] Noch nicht geladene Belohnung: Fragezeichen an ihrem Platz statt weggelassen, neu gelesen bei `QUEST_ITEM_UPDATE` und, solange eine wartet, `GET_ITEM_INFO_RECEIVED`; `LEARNED_SPELL_IN_SKILL_LINE` liest neu (gelernter Zauber fällt weg, wie im Spiel)
- [x] `luajit -bl`, keine neuen globalen Namen außer Spiel-APIs, `luajit tools/loadcheck.lua each` (auch auf `test/all`)
- [ ] Im Spiel: `ForeverTestPad/tests/tests.md` 54–58
- [ ] Im Spiel: landet der Cursor des Spiels auf den Feldern für EP, Fertigkeitspunkte oder Ehre? Dort leuchtet unser Dialog nichts (Zeilen, keine Symbole)

Depends on: S-3
