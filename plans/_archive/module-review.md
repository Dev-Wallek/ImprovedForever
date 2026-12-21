# Module prüfen und verschlanken

Ziel: vor dem Umbau der Oberfläche steht für jede Funktion fest, ob sie bleibt, schrumpft oder geht. Immersion, Wiki und Fishing werden schlanker.

## Entschieden

- Threat bleibt. Panel wird neu gestaltet (`panel-settings-look.md`), das Journal zerlegt (`finances-diary-damage.md`).
- Die übrigen Module bleiben, ihre einzelnen Funktionen stehen hier zur Wahl.

## Schritte

### S-224 Inventar
Je Modul eine Tabelle: Funktion, was sie tut, Zeilen, Einstellung dazu, beim Nutzer an oder aus (aus den SavedVariables), Überschneidung mit dem Spiel oder einem anderen Modul, laufende Kosten (`OnUpdate`, Ticker). Dazu je Zeile eine Empfehlung: bleibt, kürzen, weg.
- [x] Alle verbliebenen Module stehen darin
- [x] Jede Angabe „aus“ oder „an“ stammt aus den gespeicherten Einstellungen, nicht aus Standardwerten

Depends on: ImprovedForever/plans/hearthpad-fork.md S-194, ImprovedForever/plans/hearthpad-fork.md S-195, ImprovedForever/plans/hearthpad-fork.md S-197
Ergebnis: `outcomes/S-224.md`, bestätigt 2026-12-18
Kind: research

### S-225 Auswahl: Immersion, Wiki, Fishing
Der Nutzer entscheidet anhand des Inventars, in Runden mit Empfehlung. Das Ergebnis wird hier zu je einem Schritt pro Streichung.
- [x] Jede Zeile der drei Module hat eine Entscheidung
Decided (18.12., teilweise): Recent Loot geht (S-277). Einführung bleibt, wird später erweitert (am Ende) und läuft nur, solange sie offen ist. Rauten-Leiste nur noch mit Rauten (Quadrat und Kreis gehen). Angel-Chat nutzt die ChatView, die Angelleiste bleibt. Atem läuft nur bei Atem-Ereignissen. Party casting bleibt, wird auf Bedienbarkeit geprüft (S-290). Edit-Mode-Experimente gehen, was sie taten steht in S-291 (vielleicht später wieder). Spell Tracker geht. Namensplaketten folgen bei Zauberleiste, Bedrohung, Debuffs, Klassenfarben und freundlichen NPCs den Spieloptionen. Buff-Meldung bleibt, wie sie ist (läuft schon nur außerhalb des Kampfs).

Depends on: S-224
Kind: decision

### S-226 Auswahl: alle übrigen Module
Wie S-225 für Wheel, Chat, Bags, Junk, Map, Minimap, Professions, Addons, Threat und den Kern.
Decided (18.12., teilweise): Minimap-Beschriftungen und -Alarme gehen (S-276), das Spiel hat sie abgeschaltet. Die Auktionsaufgaben bleiben und werden auffindbar (`auction-rebuild.md` S-279). What's new geht. Räder Quest Items und Group gehen, das Ring-Log auch. Mail to Bank geht samt der geplanten Bank-Post (S-141, S-142). Junk markieren bleibt. Der R3-Slot schaut nur im Edit Mode nach dem Edit Mode. Die übrigen Zeilen bleiben.

Depends on: S-224
Kind: decision

### S-276 Minimap-Beschriftungen und Alarme entfernen
Namen an den Punkten, Farben nach Fertigkeit, Ton und Text bei Kraut und Erz (`NodeScan.lua`, Teile von `Minimap.lua`, ~1.300 Zeilen), mit ihren Einstellungen. Die eckige Minikarte bleibt.
- [x] Kein Verweis mehr auf `NodeScan`, `labels` und `alert*` im Repo
- [x] `luajit tools/loadcheck.lua each` grün
- [ ] Eckige Minikarte wie vorher (Test 92)

Decided: Das Wiki braucht weiter, ob ein Fundort Kraut oder Erz ist (`IF.NodeScan.Kind`); diese Namensliste zieht ins Wiki um.

Depends on: S-224

### S-277 Recent Loot entfernen
`ImprovedForever_Immersion/RecentLoot.lua` (1.051 Zeilen), seine Einstellungen, die Aktion (Panel-Slot 6, Touch LT unten rechts) und seine Watcher, die heute auch abgeschaltet laufen.
- [x] Kein Verweis mehr auf `RecentLoot` und `recentLoot`
- [ ] Belegungen, die darauf zeigten, sind frei; alte SavedVariables laden ohne Fehler (Test 257)
- [x] `luajit tools/loadcheck.lua each` grün

Depends on: S-224

### S-278 Unbenutzte Texturen und tote Kit-Kette entfernen
Laut `outcomes/S-237.md`: 2,56 MB in `textures/` ohne Verweis im Code, dazu die tote Kette in `ConfigKit.lua` (`K.Picker`, `K.Segment`, `K.ColumnDetail`, `K.Button`, `K.Slot`, …) mit ihren Texturen (`ic_btn_*`, `ic_slot`, `ic_hatch`, `ic_diamond`). Was S-238 bis S-241 noch brauchen (`ic_mod_*`, `ic_select`, `ic_box*`, `ic_g_*`), bleibt bis zum Umbau.
- [x] Liste der gelöschten Dateien mit Größe steht hier: `ic_seg_*` (3, 787 KB), `ic_map_*` (14, 853 KB), `ic_event_*` außer `ic_event_wheel` (14, 918 KB), `ic_bar_stripes` (1 KB), `ic_btn_*` (3, 49 KB), `ic_slot`, `ic_hatch` (33 KB), `ic_diamond` (1 KB), `ic_fn_bagsort` (65 KB); zusammen ≈ 2,7 MB. Dazu die Erzeuger `make_segments.py`, `make_map_icons.py`, `make_bar_textures.py`.
- [x] Jede verbliebene Textur hat einen Verweis im Code
- [ ] Im Spiel nach `/reload` fehlt in keinem Modul ein Symbol (Test 258)
- [x] `luajit tools/loadcheck.lua each` grün

Depends on: S-237

### S-289 Sonden-Reste entfernen
Aus `outcomes/S-224.md`: die Sonde `/if ahprobe` mit `IF.db.ahLog` (166 KB; S-175 ist abgelöst), `ImprovedForever_Fishing/Probe.lua` mit `IF.db.fishLog` (steht noch in der TOC), dazu die Logs `probe` (Radial-Sonde 29.11.), `padProbe`, `wheelFocusLog` und der Schlüssel `vibration` des entfernten Moduls; `whatsNew` nennt noch Camp, Vibration und Quest Tracker. Die Tabellen werden beim Laden einmal geleert (wie in `CLAUDE.md` unter „Debugging in game“). `realmLog` bleibt, Test 156 braucht ihn noch.
- [ ] Kein Verweis mehr auf `ahprobe`, `ahLog`, `fishLog`, `padProbe`, `wheelFocusLog` außer dem einmaligen Leeren
- [x] `whatsNew` nennt keine entfernten Module mehr
- [x] `luajit tools/loadcheck.lua each` grün

Depends on: none

### S-290 Party casting: Bedienbarkeit prüfen
Party casting (L1 gehalten: D-Pad wählt eines von vier eigenen Feldern, A/B/X/Y zaubert es auf Gruppenmitglied 1 bis 4, beim Tank auf dessen Gegner) bleibt. Prüfen, wo es heute hakt (Felder belegen, Anzeige, Rückmeldung, Konflikt mit L1 des Spiels), und Varianten zeigen.
- [x] Liste der Hürden aus Code und Spielablauf steht hier

Hürden (aus `PartyPad.lua`, 19.12.): 1) Felder belegt man nur durch Ziehen auf eine kleine Raute neben den Gruppenkarten oder im Immersion-Tab („Party spells“); 2) zwei Schritte: L1 + Steuerkreuz wählt den Zauber, L1 + Taste zaubert, nur ein Zauber ist jeweils „geladen“; 3) die Tasten an den Karten erscheinen erst bei gehaltenem L1, in Ruhe zeigt nur das gewählte Feld; 4) L1 nimmt dem Spiel die Freund-Zielleiste; 5) nur in einer Gruppe, allein nur mit `/if cards`; 6) ob der Zauber auf das Mitglied oder dessen Gegner geht, hängt am Fokus der Gruppenkarten (Tank), ohne Hinweis beim Zaubern.
Decided (19.12.): Variante B, L1 + Steuerkreuz wählt das Mitglied, A/B/X/Y sind vier Zauber; Umbau als eigener Schritt.
- [x] Varianten als Artefakt, der Nutzer hat gewählt

Depends on: none
Kind: decision

### S-298 Party casting umbauen: Mitglied wählen, vier Zauber
Nach S-290 (Variante B): L1 gehalten + Steuerkreuz wählt das Gruppenmitglied, A/B/X/Y zaubern die vier Felder darauf, ein Schritt statt zwei. Die Tasten stehen bei gehaltenem L1 an der gewählten Karte. Beim Tank zeigt die Karte, ob der Zauber auf ihn oder seinen Gegner geht. Offen bleiben aus den Hürden: Felder belegen (1), L1 und Freund-Zielleiste (4), allein (5).
- [ ] Check: L1 + Steuerkreuz wählt Mitglied 1 bis 4, L1 + A/B/X/Y zaubert Feld 1 bis 4 auf das gewählte
- [ ] Check: beim Tank zeigt die Karte das Ziel (Tank oder Gegner) vor dem Zaubern
- [x] `luajit tools/loadcheck.lua each` grün

Depends on: S-290

### S-291 Edit-Mode-Experimente und Spell Tracker entfernen
Was sie taten, falls es später wiederkommt: „Buffs along the bottom (experiment)“ (`hudAuras`, `AuraLabels.lua`) schrieb auf die Buff-Symbole des Spiels kurz ihren Effekt („+5 STA“, „+10% Haste“) aus dem Tooltip, als eigene Beschriftung über dem Symbol. „Cooldowns beside the action bar (experiment)“ (`hudCooldowns`) stellte die Abklingzeiten neben die Aktionsleiste. Der Spell Tracker (`SpellTracker.lua`) zeigte eine Karte, wenn ein gewählter Zauber wieder bereit oder ein Buff verbraucht war, wahlweise mit ablaufender Zeit; im Kampf mit eigenem Zähler.
- [ ] Kein Verweis mehr auf `hudAuras`, `hudCooldowns`, `AuraLabels`, `SpellTracker`, `spellTracker`
- [x] `luajit tools/loadcheck.lua each` grün

Depends on: none

### S-292 Rauten-Leiste nur mit Rauten
Die Stile Quadrat und Kreis (`padStyle`) gehen, die Rauten bleiben.
- [ ] Kein Verweis mehr auf die beiden Stile; alte Einstellung lädt als Rauten
- [ ] `luajit tools/loadcheck.lua each` grün

Depends on: none

### S-293 Namensplaketten folgen den Spieloptionen
Die Schalter `nameplateCast`, `nameplateThreat`, `nameplateDebuffs`, `nameplateClassColors` und `nameplateFriendlyNPCs` gehen; unser Aussehen zeigt diese Teile, wenn die Option des Spiels an ist (`Blizzard_NamePlateConstants.lua` im UI-Quellcode).
- [x] Die fünf Schalter sind weg, jede Anzeige liest die CVar des Spiels
- [x] `luajit tools/loadcheck.lua each` grün
- [ ] Im Spiel: Option des Spiels an und aus wirkt auf unsere Plaketten (Test 261)

Depends on: none

### S-294 Angel-Chat über die ChatView
Der Angel-Chat (`ImprovedForever_Fishing`, Setting `chat`) nutzt die ChatView der Immersion statt eigenem Code.
- [x] Eigener Chat-Code im Angelmodul ist weg, die Anzeige kommt aus der ChatView
- [x] `luajit tools/loadcheck.lua each` grün

Depends on: none

### S-295 Leistung: Atem, Einführung, R3-Slot
Atem (`Breath.lua`, heute dauernd 33 Hz) läuft nur bei Atem-Ereignissen; die Einführung (`Onboarding.lua`) läuft nur, solange sie offen ist; der R3-Slot schaut nur im Edit Mode nach dem Edit Mode (`RecentSlot.lua`, heute dauernd 5 Hz).
- [x] Keiner der drei hat ein `OnUpdate` oder einen Ticker, solange er nichts zu tun hat (Check)
- [x] `luajit tools/loadcheck.lua each` grün

Depends on: none

### S-296 What's new, zwei Räder, Ring-Log und Bank-Post entfernen
What's new (`whatsNew`), die Räder Quest Items und Group (`hiddenWheels`, `groupSpells`, `groupCast`), das Ring-Log und die Bank-Post (`BankMail.lua`, Bindung „Mail to Bank“, General-Tab „Mail“, `bankMail`; die Schritte S-141 und S-142 in `new-features-nov.md` fallen weg).
- [ ] Kein Verweis mehr auf die genannten Teile außer dem einmaligen Leeren alter Einstellungen
- [ ] `luajit tools/loadcheck.lua each` grün

Depends on: none

### S-148 `IF.Secret` überall
Rund 30 eigene `Secret`-Funktionen und 40 Stellen mit `issecretvalue and issecretvalue(…)` auf `IF.Secret` (`Core.lua`) umstellen, Modul für Modul, erst nach den Streichungen.
- [x] `grep -rn issecretvalue` findet nur noch `IF.Secret` in `Core.lua` (und `tools/`, `vendor/`); keine eigene `Secret`-Funktion mehr in den Modulen
- [x] Load-Check grün; ein Check zeigt, dass `IF.Secret` geheime Werte erkennt und normale nicht

Depends on: S-225, S-226
