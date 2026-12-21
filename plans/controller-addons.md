# Controller für alle Addons

Zurückgestellt (21.12., Nutzer): keine Priorität, ruht auf unbestimmte Zeit. Kein Schritt dieses Plans wird als nächster gewählt.

Das Baganator-Modul (`ImprovedForever_Baganator`) ruht; seine offenen Schritte, Tests und Entscheidungen stehen im Repo `ImprovedForever-Baganator` neben diesem. Hier geht es weiter mit `ImprovedForever_Addons`: es macht jedes installierte Addon per Controller bedienbar und einstellbar, mit einer automatischen Befehlsliste. Sie entstehen in diesem Fork und gehen je als PR an `markgravity/ImprovedForever`, sobald MarkG zugestimmt hat. Controller-Basis ist nur ImprovedForever; ControllerForever und andere Controller-Addons spielen keine Rolle.

Die Schritte S-1 bis S-20 entstanden in einem eigenen Projekt mit einem Sonden-Addon (ForeverTestPad, `/tp probe`), das alle Messungen im Spiel macht und nur dort bleibt; S-1 bis S-4 sind dort erledigt, ihre Ergebnisse stehen unten unter "Messungen". Die Nummern laufen hier ab S-21 weiter.

Forevers eigener Quellcode liegt nicht auf diesem Rechner (`exportInterfaceFiles` geht auf Forever nicht). Der Spielclient des Nutzers ist deutsch; Rahmen nur am Namen erkennen, nie an Beschriftungen.

## Messungen

- L1/R1 legen Forevers Fenster mit Tabs auf ihre Tab-Knöpfe (`MerchantFrameTabIndicatorsLeftTabButton` …); kein Fenster belegt L2/R2 selbst, die bleiben bei `InputFunctionBindingButton_PADLTRIGGER/PADRTRIGGER`.
- `FrameControlsManager.shownFrames` hält alle offenen Fenster des Spiels, L2/R2 wechseln reihum. Baganator taucht dort nie auf; die Spieltaschen ohne Baganator schon (`ContainerFrameCombinedBags`).
- Forevers Cursor erreicht in der Addon-Liste nur `AddonListCloseButton` und die Zeilen, nie „Neu laden“. `C_AddOns.SaveAddOns()` + `ReloadUI()` speichert alle Änderungen, auch außerhalb der Liste.
- `SmartNavigation:SelectButton` aus Addon-Code blockiert („Interface-Aktion fehlgeschlagen“, `SmartNavigation.lua:84`).
- Radialmenü „Taschen“: `GamepadRadial.lua:619` → `ToggleBackpack_Combined` (über eine eigene Referenz; ein Hook auf die globale Funktion feuert nicht) → `OpenBackpack`. Ein `hooksecurefunc("OpenBackpack")`, der die unsichtbaren Spieltaschen schließt, blockiert nichts (Esc, Kampf geprüft).
- Override-Binding ohne Priorität auf PAD1: Forevers Belegung bleibt oben, solange seine Oberfläche den Fokus hat.
- Makro-Button: `macrotext` läuft nur bis 255 Zeichen.
- Einstellungen öffnen: `AddonCompartmentFunc` von Baganator und SkillUpForever ohne Blockade. Spokens LibDataBroker-`OnClick` ruft `Settings.OpenToCategory` und blockiert (Fokus-Code des Einstellungsfensters unter Addon-Aufruf). ForeverCore öffnet Seiten über `securecallfunction(C_SettingsUtil.OpenSettingsPanel, id)`, nur mit Zahlen-ID; Baganators Kategorie hat die Text-ID `Baganator`. KeepOrSell hat keine Einstellungsseite in der Liste.
- Slash-Befehle: SpeedyAutoLoot hat nur `/sal`. Bekannte LibDataBroker-Starter: `Leatrix_Plus`, `Spoken`, `TitanUI`.

## Entscheidungen

- D-1: Zwei Module, `ImprovedForever_Baganator` (`## Dependencies: ImprovedForever, Baganator`, `## OptionalDeps: KeepOrSell`; ohne Baganator lädt es das Spiel gar nicht) und `ImprovedForever_Addons` (`## Dependencies: ImprovedForever`). Der Cursor für fremde Fenster (D-5) liegt im Kern `ImprovedForever`, weil beide ihn brauchen. Je Modul ein Branch (`feat/baganator`, `feat/addons`) und ein PR; der Kern-Teil kommt mit dem ersten.
- D-2: Fensterwechsel über `IF.Focus` (`Focus.lua`): Forevers Fenster-Manager wird nur gelesen, nie aufgerufen.
- D-3: L2/R2 ist immer Fensterwechsel. L1/R1 gehört dem Fenster (Tabs). Die Module belegen L1/R1 nur in ihren eigenen Fenstern, wie ImprovedForever.
- D-4: Cursor im Aussehen von Forevers Cursor über ImprovedForevers vorhandenen Nachbau; Forevers echter Cursor ist tabu (Messung).
- D-5: Der Cursor ist ein allgemeiner Fenster-Navigator: Buttons, Checkboxen, Regler, Eingabefelder, Item-Plätze, in jedem fremden Fenster. Baganator ist der erste Nutzer. Eingabefelder bekommen nur den Fokus, getippt wird mit der Steam-Tastatur.
- D-7: Code nach ImprovedForevers `CLAUDE.md` (Prüfungen, Taint-Regeln, Kommentar-Stil, Commits ohne Claude-Hinweis) und mit seinen Bausteinen: `Focus.lua`, `Window.lua`, `Dropdown.lua`, `Pad.lua`, `Input.lua`, `Override.lua`, `IF.AddModule`, `IF.AddCommand`. Oberflächentexte englisch wie im Rest von ImprovedForever.
- D-8: Tasten nur, solange ein Fenster der Module den Controller hat und kein Kampf läuft; dann mit Priorität (Messung), beim Verlassen und bei `PLAYER_REGEN_DISABLED` sofort frei.
- D-9: Befehlsliste automatisch aus vier Quellen, gruppiert nach Addon (TOC-Titel), Bibliotheks- und Spielbefehle ausgeblendet: Slash-Befehle (Addon über `issecurevariable`; AceConsole-Befehle über AceConfig-Name, Befehlsname, gleiche Funktion), Einstellungsseiten, `AddonCompartmentFunc` aus der TOC, LibDataBroker-Starter. Öffnen eines Addons in dieser Reihenfolge: `AddonCompartmentFunc`, dann die Einstellungsseite per `securecallfunction(C_SettingsUtil.OpenSettingsPanel, id)` (nur Zahlen-ID), zuletzt `OnClick` des Starters.
- D-10: Slash-Befehle laufen über einen geschützten Makro-Button, wie getippt (`Override.lua` hat das Muster).
- D-11: Keine Unterbefehl-Suche. AceConfig-Addons öffnet die Liste in ihrem AceConfig-Dialog; den bedient der Navigator.
- D-12: Die Befehlsliste schließt bei Kampfbeginn und öffnet nicht im Kampf, mit Hinweis.
- D-13: Eigene Befehle: Name und Text über die Steam-Tastatur, "Als Vorlage" aus jedem Eintrag, mehrere Zeilen, höchstens 255 Zeichen (Messung), accountweit gespeichert. Ein Befehl aus einer Vorlage steht in der Gruppe des Addons, von dessen Eintrag die Vorlage stammt, mit einem Zeichen für "eigen"; einer ohne Vorlage in der Gruppe "Eigene".
- D-14: Die Befehlsliste ist ein Tab "Addons" (Puzzle-Icon) im ImprovedForever-Fenster; `/if addons` öffnet das Fenster auf diesem Tab. Kein eigener Tasteneintrag, kein Platz im Rad.
- D-15: Die Liste hat den Eintrag "Save addons and reload" (`C_AddOns.SaveAddOns()`, dann `ReloadUI()`); er liegt über der offenen Addon-Liste, ohne sie zu schließen.
- D-16: Muster statt Einzelfälle: Fenster mit Esc (`UISpecialFrames`), Einstellungsfenster des Spiels, AceConfig-Dialoge, Ausklapp- und Rechtsklick-Menüs.
- D-17: Jedes benutzte Addon bekommt einen Eintrag in einer Abdeckungstabelle; jede Lücke wird ein eigener Schritt.
- D-18: Gemessen wird weiter mit dem Sonden-Addon; die Module tragen keine Sonden, nur ImprovedForevers übliche Logs in `IF.db`.
- D-6, D-19 bis D-25 (Baganator): im Repo `ImprovedForever-Baganator`.

## Phase C: Addons-Modul

### S-28 Fenster der Befehlsliste und Ausführen

Tab "Addons" im ImprovedForever-Fenster (`menu.AddTab`) mit den Gruppen aus `IF.Addons.Commands()`, alphabetisch nach Addon-Titel, je Gruppe eine Überschrift. D-Pad durch die Einträge, L1/R1 zur vorigen / nächsten Gruppe, keine Suche. A führt einen Befehl ohne Zusatzangaben aus (geschützter Makro-Button, D-10) oder öffnet Einstellungsseite bzw. Starter; die Legende nennt, was A tut. Fenster im Hintergrund: öffnet sich, solange das ImprovedForever-Fenster offen ist, ein Fenster, das Forevers Fenster-Manager meldet (nur `hooksecurefunc`/lesen), bekommt es den Pad und das ImprovedForever-Fenster bleibt offen, ohne Pad; ohne Wartezeit, nicht nur nach A. Zurück nach vorn: wenn dieses Fenster schließt, mit L2/R2, oder durch erneutes Öffnen des ImprovedForever-Fensters. Schließt das andere Fenster alles, geht es mit zu. Addon-Fenster, die Forever nicht kennt, erst mit S-32.

Umgesetzt: `ImprovedForever_Addons/Page.lua` (Liste aus `UI.SideList`, Befehle über den geschützten Makro-Button `ImprovedForeverAddonsRun`, den das Fenster per `PadButton` statt seines A-Knopfs bindet). Hintergrund im Kern (`Menu.lua`), für jeden Tab: `hooksecurefunc` auf `FrameShown` des Fenster-Managers; meldet er ein Fenster und fokussiert es, gibt das Fenster den Pad ab (`menu.Behind`). Nach vorn, sobald dieses Fenster nicht mehr gezeigt wird, per L2/R2 (`IF.Focus.Switch`), per `menu.Open` und per Umschalt-Taste oder Menü-Doppeldruck. Mit der Maus oder per Klick auf die Legende läuft ein Befehl über `SlashCmdList` ohne Makro. Bekannt: solange das Fenster vorn ist, hält es den Pad auch gegen ein neu geöffnetes Baganator-Fenster (`IF.Focus.Holding`).

- [ ] Tab "Addons" mit Puzzle-Icon; `/if addons` öffnet das Fenster auf ihm
- [ ] Gruppen alphabetisch mit Überschrift; D-Pad durch die Einträge, L1/R1 springt zwischen den Gruppen
- [ ] A auf einem Befehl führt ihn aus wie getippt, ohne Blockade; A auf Seite oder Starter öffnet sie; die Legende nennt Ausführen bzw. Öffnen
- [ ] Ein neues Fenster bekommt den Pad, das ImprovedForever-Fenster bleibt offen ohne Pad
- [ ] Schließt dieses Fenster, hat das ImprovedForever-Fenster den Pad wieder; ebenso mit L2/R2 und durch erneutes Öffnen
- [ ] Kampfbeginn schließt das Fenster, im Kampf öffnet es nicht (D-12)
- Stand laut Review: die Punkte oben sind im Code gebaut (`Module.lua:11`, `Page.lua:97,151`, `Menu.lua:121,494,555,563`); offen ist nur der Test im Spiel (23–31)
- [ ] Eine Zeile per Maus ruft `SlashCmdList` aus ungeschütztem Code (`Page.lua:112`): ein geschützter Befehl blockiert per Maus, per Pad nicht. Maus auch über den geschützten Makro-Button
- [x] Prüfungen laufen sauber

Depends on: S-27
Refs: D-7, D-10, D-12, D-14

### S-29 Eigene Befehle und Vorlagen

Entschieden (22.11.): erster Schritt nur die Makros des Spiels (Konto und Charakter) als eigene Gruppe in der Liste, A führt das Makro aus. Eigene Befehle und Vorlagen später, wenn sie fehlen. `/if addons dump` bleibt bis hierher und geht mit diesem Schritt.

Depends on: S-28
Refs: D-13

### S-30 AceConfig-Dialoge aus der Liste öffnen

Depends on: S-28
Refs: D-11

### S-31 Addons speichern und neu laden

Depends on: S-28
Refs: D-15

### S-32 Fenster mit Esc automatisch erkennen

Addon-Fenster aus `UISpecialFrames` kommen in den L2/R2-Wechsel und bekommen den Navigator. Ohne großen Aufwand: was sich so nicht erkennen lässt, ist Sache des jeweiligen Addons. Ein so erkanntes Fenster ist auch für die Regel "zuletzt geöffnet hat den Pad" eines unserer.

Umgesetzt (Branch `feat/addon-windows`, auf `feat/baganator` mit `fix/focus-last-opened` gemergt): Baganators Fenster-Logik ist als `IF.AddonWindows` in den Kern gezogen (`ImprovedForever/AddonWindows.lua`), das Baganator-Modul reicht seine Fenster nur noch ein und beansprucht Baganator (`W.Claim`). Jeder Eintrag in `UISpecialFrames`, den laut `issecurevariable` ein anderes Addon eingetragen hat, kommt dazu (nicht unsere, nicht geschützte, nicht beanspruchte); neue Einträge und erst später erzeugte Fenster sucht ein 1-s-Takt, nur solange die Liste wächst oder ein Name wartet.

- [x] Erkennung: fremdes Addon ja, Spiel, wir und beanspruchte nein (loadcheck „addon windows from UISpecialFrames“)
- [ ] Im Spiel: Test 72
- [ ] Befund aus Test 94: das Test-Fenster von ForeverTestPad (in `UISpecialFrames`, per `/tp tests` geöffnet) bekam keinen Cursor und keine Tasten; ForeverTestPad hat jetzt eigene Tasten, die Ursache hier ist offen (wird ein per Befehl geöffnetes Fenster erkannt, wenn kein Spielfenster offen ist?)

Depends on: none
Refs: D-2, D-16

### S-89 Navigator: Regler und Ausklappfelder

Der Navigator kennt nur Knöpfe, Kästchen, Item-Plätze und Eingabefelder (`Navigator.lua:154`). Einstellungsseiten und AceConfig-Dialoge bestehen vor allem aus Reglern und Ausklappfeldern.

- [ ] Regler: D-Pad links/rechts ändert den Wert in seinen Schritten, gehalten schneller
- [ ] Ausklappfeld: A öffnet es, die Einträge über S-35
- [ ] loadcheck-Fall für beides

Depends on: S-32

### S-33 Einstellungsfenster des Spiels

Vorher prüfen, ob Forevers eigener Cursor die Einstellungsseiten der Addons schon bedient (Test 28); dann entfällt der Schritt.

Depends on: S-89
Refs: D-16

### S-34 AceConfig-Dialoge bedienen

AceConfigDialog steht nicht in `UISpecialFrames`: es hält seine Fenster in `AceConfigDialog.OpenFrames` und schließt per Hook auf `CloseSpecialWindows`. S-32 findet sie darum nicht; dieser Schritt reicht `OpenFrames` über `W.Watch` ein.

Depends on: S-89
Refs: D-11, D-16

### S-35 Ausklapp- und Rechtsklick-Menüs

Depends on: S-32
Refs: D-16

## Später

- [x] Icons für `ImprovedForever_Baganator` und `ImprovedForever_Addons`: `ic_mod_baganator` (Rucksack) und `ic_mod_addons` (Puzzleteil) aus `tools/draw_module_icons.py`; Baganators Konfig-Tab zeigt zur Laufzeit Baganators eigenes Logo in der Ecke
