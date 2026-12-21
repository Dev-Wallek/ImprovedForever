# Ruhende Schritte aus performance.md

Erst wieder aufnehmen, wenn die Messung (S-40, Test 48) sie zeigt.

### S-41 Belegungen nur bei Änderung setzen

Zwei 10-Hz-Abfragen (`B.InGame` in `Binds.lua:379,401`, `WindowsShown` in `Touchpad.lua:476,629`) laufen auf verschiedenen Frames; ein Schließen ruft `touch.Apply` zweimal (je ~84 `SetAttribute` plus Makrotexte), `O.Apply` (`Override.lua:148`), `ApplyRingBindings` (`ImprovedForever_Wheel/Ring.lua:1457`, `ClearOverrideBindings` bei 1523) und `ApplyWheelKeys` (`MyWheels.lua:352`). Schließen ist teurer als Öffnen: Öffnen löscht nur, Schließen löscht und setzt alles neu. Ziel: Attribute nur bei geänderten Einstellungen setzen, beim Fokuswechsel nur binden und lösen, die gewünschte Liste mit der gesetzten vergleichen, eine Abfrage statt zwei. Seit upstream `a8f4077` löscht und setzt `touch.Apply` bei jedem Aufruf auch die Belegung „Focus panels“ (`focusOwner`, `IF.db.focusKey`): mit in den Vergleich nehmen.

- [ ] Ein Fokuswechsel ohne geänderte Einstellungen setzt kein Attribut
- [ ] Belegungen werden nur bei einem Unterschied zur gesetzten Liste angefasst
- [ ] Messung aus S-40 vorher und nachher im Plan

Depends on: S-40
Kind: decision (Aufteilung berührt Kern und Wheel; erst Entwurf zeigen)

### S-42 `CVAR_UPDATE` nach Namen filtern

Vier Handler reagieren auf jede CVar: `ImprovedForever/Override.lua:346` (`O.Apply` + `O.ApplyKeys`), `ImprovedForever_Wheel/MyWheels.lua:371` (`ApplyWheelKeys`), `ImprovedForever_Wheel/RecentSlot.lua:390` (`Refresh(true)`), `ImprovedForever_Fishing/Fishing.lua:164` (`SetMacros` + `Bind`). Unser eigener Code löst sie aus: der Ring setzt die Stick-CVar beim Zeigen und Verstecken (`Ring.lua:654-663`), `BlockTouchCursor` setzt eine bei Shapes-Pads. Vorbild: `Ring.lua:1558` filtert schon auf `gamepademulate*`.

- [x] Jeder der vier Handler läuft nur bei den CVars, die er braucht (`IF.KeysCVar`, `IF.Input.ModeCVar`; Branch `perf/cvar-filter`)
- [x] Eine Prüfung in `tools/loadcheck.lua` schlägt ohne den Filter fehl

Depends on: none

### S-43 Wheels seltener neu bauen

`Ring.lua:1331` (`Rebuild`) lässt jeden Builder alle Taschen durchsuchen und setzt mehrere hundert Attribute (je zwei `OnAttributeChanged`-Hooks). Eingereiht wird es bei jedem `BAG_UPDATE_DELAYED`, `GET_ITEM_INFO_RECEIVED` und `SPELLS_CHANGED`, und es läuft bei jedem Kampfbeginn (`Ring.lua:1570`), auch ohne Änderung.

- [ ] Kampfbeginn baut nur neu, wenn ein Neubau eingereiht ist
- [ ] `GET_ITEM_INFO_RECEIVED` zählt nur, wenn einem Builder ein Name fehlte
- [ ] Attribute mit unverändertem Wert werden nicht gesetzt

Depends on: S-40

### S-44 GamepadBar: spiegeln bei Ereignissen

`ImprovedForever_Immersion/GamepadBar.lua:1948` (`Watch`) ruft 20-mal pro Sekunde `Mirror` (`:1114`) für 8 Kacheln und 2 Klassenkacheln: je ~4 Closures, 1 Tabelle, ~25 Setter ohne Vergleich, ~12 API-Aufrufe (grob 4000 Widget-Aufrufe und 800 Allokationen pro Sekunde, immer). Dazu je Tick `table.concat`, 3 Tabellen, ~19 `Fade`, 9 `Cover`; `:1493,1500` eine Tabelle je Tick, und das Ring-`OnUpdate` kopiert jede Textur mit zusammengesetzten Schlüsseln und ist nicht in `IN.Script`.

- [ ] `Mirror` läuft bei Ereignissen über ein Dirty-Flag und setzt nur geänderte Werte
- [ ] Der 20-Hz-Tick läuft nur für Kacheln mit Abklingzeit oder Zauber
- [ ] Das Ring-`OnUpdate` ist von `/if perf` erfasst
- [ ] Die Datei bleibt unter Luas Grenze von 200 lokalen Variablen

Depends on: S-40

### S-45 Quest-Karten: nicht jedes Frame zeichnen

`Card.lua:222,365` (`Card:Draw`) läuft jedes Frame, auch im Ruhezustand: je Zeile 2 `ClearAllPoints`/`SetPoint`, 2 `SetAlpha`, 2 `SetShown` (~240 Aufrufe pro Frame bei 30 Zeilen). `QuestPeek.lua:634` baut den Inhalt mit 5 Hz neu und jede Karte zweimal (~1000 Tabellen pro Sekunde).

- [ ] `Draw` wird übersprungen, wenn die Animation fertig ist und die Werte am Ziel sind
- [ ] QuestPeek baut bei Quest-Ereignissen neu, jede Karte einmal

Depends on: S-40

### S-46 Namensplaketten

`Nameplates.lua:679` ruft je Plakette mit 10 Hz ein volles `Refresh` (~15 Closures, ~40 API-Aufrufe), dazu je Frame eine Closure, 4 pcalls, 3 Setter (`:359,657`). Freundliche NPC-Plaketten sind an, Städte sind also am teuersten. Keine Plakette des Spiels anfassen (CLAUDE.md).

- [ ] `Refresh` läuft bei den Ereignissen der Einheit, nicht per Takt
- [ ] `Draw` wird ohne Änderung übersprungen

Depends on: S-40

### S-47 Abklingringe mit 10 Hz

`BuffTimeline.lua:294` und `GamepadBar.lua:778` zeichnen je abklingendem Icon jedes Frame 32 Segmente mit je 8 Aufrufen (~256 Aufrufe). `BuffTimeline.lua:983,733` liest mit 5 Hz 32 Plätze, auch wenn nichts abklingt.

- [ ] Der Ring wird mit ~10 Hz oder bei geändertem Anteil neu gezeichnet; das Pulsieren bleibt je Frame
- [ ] Ohne abklingende Icons läuft kein Lesen der Plätze

Depends on: S-40

### S-48 Einheitenrahmen: nach Ereignis verzweigen

`UnitFrames.lua:427,447`, `TargetHeader.lua:457,312` und `PartyCards.lua:437` machen bei jedem Einheiten-Ereignis ein volles `Refresh`. Der Spielerrahmen hört auf `UNIT_POWER_FREQUENT` (Closures, eine Tabelle, `SetStatusBarTexture` jedes Mal); das Ziel ruft bei jedem `UNIT_HEALTH` `C_TooltipInfo.GetUnit` und `SetPortraitTexture`. `PartyCards.lua:402,433` macht bei `PLAYER_TARGET_CHANGED` ein volles `Refresh` aller Karten für eine Markierung. `UF.Cover` (`UnitFrames.lua:487`) verankert Blocker ohne Vergleich neu (~150 Aufrufe pro Sekunde).

- [ ] Jedes Ereignis aktualisiert nur seinen Teil
- [ ] `UNIT_POWER_FREQUENT` entfällt oder ist begründet
- [ ] `UF.Cover` merkt sich Rechteck, Strata und Ebene
- [ ] Ein Zielwechsel schaltet nur die Markierung um

Depends on: S-40

### S-49 Immersion: Tooltip-Karte und Kleines

`Tooltip.lua:157` baut die Karte jedes Frame neu, solange ein Welt-Tooltip zeigt (~40 Allokationen pro Frame). `SpellTracker.lua:325` ruft `Active()` jedes Frame. `ImprovedForever/Focus.lua:425` baut je Aufruf eine Closure und 13 Zeichenketten. `XPBar.lua:227,243,290` erzeugt bei jedem XP-Ereignis einen neuen `IN.Script`-Wrapper. Rund 12 Per-Frame-Treiber laufen im Leerlauf.

- [ ] Die Tooltip-Karte baut mit 10 Hz oder bei geändertem Tooltip neu
- [ ] `Step` in `XPBar.lua` ist einmal gewrappt
- [ ] Treiber ohne Arbeit halten ihr `OnUpdate` an

Depends on: S-40

### S-50 Quest-Tracker: Scans zusammenlegen

Der Tracker des Spiels und unser Fork legen bei jedem Ereignis aus. Dazu durchsucht `ImprovedForever_QuestTracker/Sort.lua:27,113` bei jedem `QUEST_LOG_UPDATE` das ganze Log (eine Tabelle je Eintrag plus Sortierung; `focusFirst` ist an), `ObjectiveSound.lua:28` durchsucht es ungebündelt, `Items.Sync` und `SyncWatchOrder` laufen nach jedem Layout. Die `Blizzard_*`-Dateien bleiben unangetastet.

- [ ] `ZoneHeaders` wird bis zum nächsten `QUEST_LOG_UPDATE` gemerkt
- [ ] Der Sound-Scan läuft gebündelt einmal je Ereignisschub
- [ ] Geklärt: ändert der Tracker des Spiels beim Fenster-Schließen seine Größe (`PatchEarly.lua:27` legt unseren dann neu aus)?

Depends on: S-40

### S-51 Dauerläufer in den Modulen

`ImprovedForever_Fishing/Mode.lua:168` läuft ungebremst jedes Frame, mit oder ohne Angel; `OtherOpen()` (`:56`) nimmt ohne offenes Fenster den längsten Weg (neue Tabelle, 5 `GetUIPanel`, alle `UISpecialFrames`, 17 Zeichenketten). Ungebremste Tasten-Wächter: `ImprovedForever_Junk/Junk.lua:401,456`, `Destroy.lua:892` (13 Zeichenketten pro Frame in `AnyBagOpen`), `ImprovedForever_Minimap/Minimap.lua:812`, `ImprovedForever_Wiki/Wiki.lua:1020,1092`. Jedes `X.Settings()` trägt seine Vorgaben bei jedem Aufruf neu ein (in Immersion schon behoben; auch `ImprovedForever_Baganator/Module.lua:17-26`). `RecentSlot.lua:352` allokiert mit 20 Hz ~250 Tabellen pro Sekunde. `Junk.lua:500` (`TipSlot`) durchsucht alle Taschen bei jedem Tooltip eines Items außerhalb der Taschen.

- [ ] Der Angel-Modus kehrt ohne Modus und ohne Angel sofort zurück und läuft sonst mit 0,1 s
- [ ] Jedes `Settings()` füllt seine Vorgaben einmal
- [ ] `RecentSlot` allokiert im Takt keine Tabellen
- [ ] `TipSlot` prüft zuerst die Anzahl im Besitz

Depends on: S-40

### S-52 Wheel-Einheitenrahmen und Vibration

`ImprovedForever_Wheel/UnitFrames.lua:131` läuft eine Sekunde nach jedem Kampfende durch den ganzen `UIParent`-Baum (eine Tabelle je Frame), auch allein; `:308` durchsucht schon beim Öffnen eines Gruppen-Rings. `ImprovedForever_Vibration/Vibration.lua:1218` packt jedes Kampflog-Ereignis in eine Tabelle. Die Sonde `PLog` (`:1190`) schreibt noch `IF.db.critLog`.

Entschieden: Der Baum-Scan bleibt (nur beim Öffnen fehlten nach einem Gruppenwechsel im Kampf die Rahmen). Der Kampflog-Pfad läuft auf Forever nie (kein `CombatLogGetCurrentEventInfo`). Die Sonde ist MarkGs; der PR nennt den Grund: Die Crit-Erkennung über `UNIT_COMBAT` steht im Code, und die Sonde schrieb je Treffer eine Zeile in die gespeicherten Daten.

- [x] `PLog` ist entfernt und `critLog` wird geleert (Branch `chore/remove-crit-probe`)

Depends on: none

### S-53 Item-Urteile bei offenen Taschen

Der Kern leert den Urteils-Cache bei jedem `QUEST_LOG_UPDATE` und `BAG_UPDATE_DELAYED`; `ImprovedForever_Baganator/Module.lua:36` erzwingt dann ein volles Refresh der sichtbaren Ansicht, ein zweites nach Baganators eigenem. Jedes Urteil ruft `ImprovedForever_Auction/Auction.lua:176` (`MarketPrice`: ~15 Tabellen, zwei Sortierungen).

- [ ] `MarketPrice` ist je Item gemerkt bis zum nächsten Eintrag oder Scan
- [ ] Baganator zeichnet je Taschen-Ereignis einmal

Depends on: S-40

### S-54 Minimap-Beschriftungen

`ImprovedForever_Minimap/Minimap.lua:601` allokiert je Pin und Frame Tabellen und Closures; `NodeScan.lua:411` 4+ Tabellen je Gitterpunkt, ~465 Punkte alle 0,5 s. Standard aus, und auf dem jetzigen Client abgeschaltet (`N.broken`). Erst angehen, wenn die Funktion wieder läuft.

- [ ] Pins und Gitterpunkte nutzen ihre Tabellen wieder

Depends on: none

Kind: decision

### S-56 `tpl.lua` im Hauptordner

4057 Zeilen mit den Namen der XML-Vorlagen des Spiels; keine `.toc` lädt sie, `tools/package.py` lässt sie aus. Kostet zur Laufzeit nichts, liegt aber im Repo.

- [x] Nach `tools/` verschoben, nichts lädt sie (Branch `chore/move-tpl`)

Depends on: none
Kind: decision

### S-66 Funde der Performance-Review unserer Änderungen

Review von `test/all` gegen `main` (2026-11-17). Unser eigener Code, nichts davon im Plan oben.

- [x] `Navigator.lua` `Elements()`: läuft bei jedem D-Pad-Schritt (gehalten 10 Hz) und bei Neu-Layout den ganzen Fensterbaum ab, eine Tabelle je Knoten; in Baganators Rucksack wohl 0,5–2 ms je Schritt. Erledigt (265c991): gehaltene Wiederholung nutzt die Liste ihres Drucks, Scrollen und neuer Druck bauen neu. Kinder ohne Tabelle je Knoten durchlaufen verworfen: `select(i, ...)` wäre O(n²) bei Hunderten Item-Knöpfen
- [ ] `GamepadBar.lua` Pet-Flyout: `DrawPetRing` jedes Frame bei offenem Flyout (~50 `CopyTexture`); nur bei geänderter Auswahl neu zeichnen, Schlüssel vorberechnen. Offen: woran sich eine geänderte Auswahl erkennen lässt, braucht Forevers Flyout-Code (Camelot/PetSpellFlyout.lua) oder eine Sonde; läuft nur bei gehaltenem L1+L2 / R1+R2
- [x] `GamepadBar.lua` `IN.Watcher("pet flyouts", 0.05)`: 20 Hz für jede Klasse, eine Tabelle je Takt. Erledigt (9857778): Tabelle einmal, `Sync` nur solange Flyout oder unser Ring zu sehen ist (sonst zwei `IsShown` je Takt)
- [x] `AddonWindows.lua` Catcher-`OnUpdate`: je Frame Hinweis, Bindungs-Panel und Sticks. Erledigt (8cf378f): `sw:Update` bleibt je Frame, der Rest 10 Hz
- [ ] `BuffTimeline.lua:530` `ShowBuffs` (5 Hz): zwei Tabellen je Takt, Setter ohne Vergleich; Anzahl über `UNIT_AURA`, Setter nur bei geänderter Breite (mit S-61 zusammen)
- [ ] `PartyCards.lua:655` `Watch` (5 Hz): Ausblenden nur bei geändertem `partsHidden`. Vorsicht: das wiederholte Ausblenden ist gewollt (das Spiel zeigt Teile nach Zielwechsel wieder, 5494b46/9a3147c); erst nach Messung
- [ ] Offen zu messen: ob der Navigator bei fremden Override-Bindungen jedes Frame neu bindet (`Bound()` schlägt fehl → `UPDATE_BINDINGS` je Frame); in Test 48 mit Baganator neben einem Spielfenster sichtbar

Depends on: S-40 (Messung vorher/nachher; die beiden ersten Punkte sind auch ohne Messung klar)

## Geprüft und verworfen

- `IF.Focus.Dock` (`Focus.lua:407,535`): 5 Hz nur bei gezeigtem Fenster; `OnHide` löscht zwei Felder.
- `DimNative` / `Fade` beim Schließen: stoppt nur Animationen. Der `GetChildren`-Lauf (`Focus.lua:190`) läuft beim Öffnen und Fokuswechsel.
- `OnHide` von Menu, Book, Bags: billig. PlayerHealth: schon je Frame entdoppelt.
- Map (`PeekMap.lua`), Chat-Wächter, `Destroy.Refresh`, versteckte Baganator-Ansichten, Journal-Handler, Camp: nur bei Bedarf oder begrenzt.
- `IN.Prof` ausgeschaltet: eine Upvalue-Prüfung und ein Tail-Call.

## Offene Fragen

- Feuert Forever `UPDATE_BINDINGS` je Override-Aufruf, und was kosten seine Zuhörer?
- Was kosten die ~50–80 dauernd laufenden Alpha-Animationen über 3600 s (`Focus.lua:72`, eine je Chatzeile und Plakette)?
- Nicht in der Tiefe gelesen: ConfigKit, SettingsPage, BindEditor, Book, Window, NpcDialog, Onboarding, InterfaceEditor, WhatsNew, GameData.
