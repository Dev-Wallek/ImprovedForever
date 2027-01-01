# Belegung: gleiche Grenzen für alle Funktionen

Jede Funktion von ImprovedForever lässt sich auf die gleichen Tasten legen wie eine Aktion. Wo eine Taste gesperrt ist, nennt der Editor den Grund. Springen und Interagieren (Face-Tasten der oberen Leiste), Options/Select und L1/R1 + Face bleiben gesperrt. Das IF-Rad lässt sich mit allen IF-Funktionen bearbeiten.

### S-104 Peek map auf L3 öffnet nicht: Ursache finden
Die Belegung auf L3 (und L3-Kombis) wird angenommen, die Karte öffnet aber nicht. Die Sonde `/if peek` ist schon da (`PeekMap.Probe`, Log `IF.db.peekLog`). Der Nutzer belegt L3, startet `/if peek`, drückt, macht `/reload`. Ich lese das Log. Verdacht (Nutzer: keine L3-Kombi geht, Autorun läuft immer; L3 allein geht, dann ist Autorun weg): Autorun ist die Spiel-Belegung `TOGGLEAUTORUN` auf L3 (Kategorie Bewegung, `Bindings_Standard.xml` in Forevers UI-Code), und Bewegungs-Belegungen laufen auch mit gehaltenem Modifikator. Test 117 prüft dazu, ob die Aktion einer L3-Kombi neben dem Autorun läuft. `QuestPeek.lua` leerte `IF.db.peekLog` jedes Frame; die Zeile ist in `feat/peek-map-action` entfernt, erst danach kann das Log etwas zeigen.
Test 117 bestanden (01.01.2027): die Peek map auf L3 öffnet. Ob Autorun bei L3-Kombis mitläuft, prüft Test 123.
- [ ] Ursache aus dem Log benannt (Taste, Bindung, was der Druck auslöst)
- [ ] Ursache im Plan nachgetragen, S-105 angepasst
Depends on: none
Kind: research

### S-114 Autorun auf L3 zeigen und verlegbar machen
Der Nutzer nimmt die Ursache aus S-104 als gegeben (Autorun läuft bei L3-Kombis mit); geprüft wird im Nachhinein mit Test 123. Autorun bleibt auf L3. Der Bindings-Tab zeigt auf L3 „Autorun (game)“. Neue Aktion „Autorun“ (Override-Belegung `SetOverrideBinding` mit `TOGGLEAUTORUN`, kein Makro: nur auf Override-Tasten, nicht in Leisten-Slot, Rad oder Doppeldruck). Liegt sie anderswo, bekommt L3 eine Override-Belegung von uns (ohne Aktion: tut nichts), damit die Spiel-Belegung dort nicht mehr greift und L3-Kombis keinen Autorun auslösen. Solange Autorun auf L3 liegt, warnt der Editor bei jeder L3-Kombi, dass Autorun mitläuft.
Gebaut in `feat/autorun-action` (auf `feat/group-actions`), in `test/all` (Test 123): `WINDOWS`-Eintrag `autorun` mit `binding` und `presses` (nur in „Misc“, `InterfaceEntries(true, true)`); `Override.lua` bindet ihn auf Taste und Tastatur-Taste, gibt L3 dann den leeren Knopf `ImprovedForeverNothing` (wenn nichts anderes darauf liegt), `O.AutorunOnL3`; `O.Refusal` (vorher `PeekClash`) lehnt Doppeldruck, Leisten-Slot und Ecke ab; der Bindings-Tab zeigt „Runs: Autorun (game)“ bzw. die Warnung bei L3-Kombis. Außerhalb des Spiels geprüft (Stubs).
- [ ] L3 zeigt „Autorun (game)“, solange keine Aktion darauf liegt
- [ ] Aktion „Autorun“ auf L1 + L3 läuft, L3 allein löst dann keinen Autorun mehr aus und trägt eine andere Aktion
- [ ] Aktion „Autorun“ lässt sich nicht in Leisten-Slot, Rad oder Doppeldruck legen
- [ ] Warnung bei einer L3-Kombi, solange Autorun auf L3 liegt
- [x] loadcheck grün
Depends on: none

### S-116 Getippte Peek map: Select gibt das Pad ab
Hat die Karte das Pad, zeigt die Legende der Peek map „Select Camera“; nach Select (die Spiel-Belegung) binden `PeekMap.Keys` Zoom und Questwechsel neu (`PeekMap.Refocus` aus `B.FocusChanged`) und die Legende zeigt sie.
Gebaut in `feat/peek-map-action`, in `test/all` (Test 124).
Nutzerwunsch (24.11.): L1/R1/L2/R2 auch, solange die Karte den Fokus hat, die Legende zeigt dann alle Kürzel plus „Select Camera“. Umgesetzt in `feat/peek-map-action` (`c77493b`), in `test/all`: `PeekMap.Keys` bindet unabhängig vom Fokus, nach jedem Fokuswechsel neu (die neueste Priority-Belegung gewinnt gegen die des Fensters, ungeprüft); `Restore` gibt die Tasten immer frei (vorher blieben sie nach einem Peek ohne angewendetes Aussehen hängen: L1/R1/L2/R2 tot).
- [ ] getippt, nach Select: der rechte Stick dreht die Kamera, Quests blättern nicht, L1/R1 zoomen
- [ ] mit Fokus zeigt die Legende „Select Camera“
- [ ] gehalten unverändert
- [ ] Taint-Log ohne Eintrag
- [x] loadcheck grün
Depends on: S-115

### S-106 Eigene Belegungen auf die Regel der Aktionen bringen
Die eigenen Belegungen (`B.Add`: `menu`, `touch`, `focuspanels`, `chatkeyboard`, `destroy`, `junkmark`, `selljunk`, `wiki`, `fishcollection`, `finances`, `damage`, `diary`, `loot`) gegen die Regeln der Aktionen (`Binds.lua` `KeyOf`, `ActionFits`) halten.
Decided: `fishcollection`, `finances`, `damage`, `diary` und `loot` tun dasselbe wie ihre gleichnamige Aktion in `Actions.lua` und fallen als Belegung weg, samt `IF.Binds.Watch`, `Key()` und allem, was dadurch verwaist. Die Aktion übernimmt die Taste ganz. Die übrigen acht bleiben mit ihrem Verhalten; wo eine von den Regeln der Aktionen abweicht (nur beobachtet, nur bestimmte Tasten, nur bei offener Tasche, am Item unter dem Cursor), nennt ihr `tip` den Grund, wo er fehlt.
Decided: Alte Tasten ziehen beim Login um, über einen gemeinsamen Helfer im Kern, den auch `Migrate` in `PeekMap.lua` nutzt: die Pad-Taste (`collectionKey` in den Fishing-Einstellungen, `IF.db.financesKey`, `damageKey`, `diaryKey`, `lootKey`) nach `O.Settings()`, die Tastatur-Taste (`IF.db.keyBinds[<id>]`) nach `O.KeySettings()`, danach sind die alten Werte gelöscht. Trägt die Taste schon eine Aktion oder nimmt sie keine an (`B.KeyOf` nil), verfällt die alte Belegung. Umgezogene Tasten müssen gleich in derselben Sitzung gebunden sein, auch wenn `B.ApplyKeys` und `O.Apply` beim Login schon liefen.
- [x] die fünf Belegungen sind weg, ihre Aktionen unverändert
- [x] jede der acht übrigen folgt den Regeln der Aktionen oder nennt den Grund in `tip`
- [x] eine alte Taste (Pad und Tastatur) einer weggefallenen Belegung steht nach dem Login als Aktion auf derselben Taste; eine schon belegte oder gesperrte bleibt unberührt; Prüfung in `tools/loadcheck.lua`
- [x] loadcheck grün
Depends on: S-105

### S-107 Gesperrte Tasten mit Grund im Editor
`GameOwns` und `Override.Refusal` nennen schon einen Grund. Wo der Bindings-Tab noch nur „… can't go on that press“ sagt (`BindEditor.lua` `reject`), nennt er den Grund (Leiste, Rad, Touchpad, Modifikator).
Decided: One function next to B.GameOwns in ImprovedForever/Binds.lua returns why a press can't be bound; it covers every case in which B.KeyOf(spec) returns nil and starts with B.GameOwns(spec). BindEditor.lua, SettingsPage.lua and Recorder.lua use it; no second list of reasons.
Decided: Order of the reasons: B.GameOwns, IF.Override.Refusal (actions only), the def's own refuse, then the new function.
Decided: The texts are English, name the press with B.Text and give the cause: a crossbar slot of the game, a trigger that pages the crossbar, R3 that opens the wheels, a button the game uses as a modifier, the PlayStation touchpad (pick a corner instead), a held button that is no modifier.
Decided: Bindings with an accepts of their own and no refuse (ChatKeyboard.lua, Touchpad.lua, Wiki.lua, MyWheels.lua, Junk.lua, Binds.lua) get a refuse text saying what they do take, where the shared reason does not already say it.
Decided: The touchpad corner refused in ComposeSave (BindEditor.lua) says which of its two causes it was: the held button is no touchpad layer, or this entry takes no corner.
Decided: No text says only "can't go on that press" or "can't be used for this" any more; what is allowed on a press does not change.
Decided: A check in tools/loadcheck.lua goes through one press for each cause above and fails when the message is empty or lacks its cause.
- [ ] jede gesperrte Taste im Bindings-Tab nennt einen Grund, keine nur „can't go on that press“
- [x] loadcheck grün
Depends on: S-106

### S-109 Tests im Spiel eintragen
Tests in `ForeverTestPad/tests/tests.md` und `next-tests.md`: S-104: 117, S-105: 119–122, S-106: 313, S-107: 325, S-108: 118, S-114: 123, S-116: 124. Dazu `CHANGELOG.md` beim nächsten Release des Kerns.
- [x] jeder Schritt hat einen Test in `tests.md`, Generator gelaufen
- [ ] `CHANGELOG.md` nennt Autorun-Aktion, Peek map ohne Fokus, Gründe im Editor
Depends on: S-107, S-114, S-116
