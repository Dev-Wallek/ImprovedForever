# Offene Aufgaben

Alles, was außer den Tests im Spiel (`ForeverTestPad/tests/tests.md`) offen ist. Schritte mit S-Nummer stehen ausführlich in ihrem Plan.

## Bei dir

- Sync-Plugin: neu gebautes `out/wow-sync-decky.zip` (50fb758: ImprovedForever, Arbeitsordner, Ordner hinzufügen / ✕ / Zurücksetzen) auf beiden Geräten neu installieren.
- Im Spiel: zeigt „Add Task“ (Berufsfenster, R2 halten + A) jetzt die Anzahl? Sonst Screenshot.
- Sonden im Spiel (`ForeverTestPad/tests/tests.md`): 297 Spokens Stimme kommt erst nach dem Quest-Dialog (Schalter „NPC dialog as subtitles“ an und aus), 295 Schadensmesser.

## Bei mir, als Nächstes

- Nur der letzte niedrigste Preis (`lowest-price.md`) gebaut; im Spiel prüfen: Tests 298, 172, 160, 187, 224, 228, 229, 270, 281.
- Anzeige beim Anbiss (Angeln): verworfen (23.12.), ein Addon kann den Anbiss nicht lesen (Test 301, 8 Würfe).
- Blockierte Aktionen im Berufsfenster: Ursache behoben (das Task-Fenster schrieb die Menge ins Feld des Spiels, `docs/taint.md`); im Spiel prüfen: Test 303.
- Bug: Postfenster öffnen, einmal blockiert (23.12., 13:35), danach 5-mal `SetPreferredGamepadInteractTarget` verboten, Addon `ImprovedForever`. Quelle offen; ForeverTestPad schreibt beim nächsten Mal von selbst Aufrufkette und betroffene Felder ins Log (Test 321). Dann beheben.
- Bug (21.12. gemeldet, hoch): im Immersion-Modus liest Spoken die Quest erst nach dem Dialog statt währenddessen; Verdacht: Spoken_Quests' 10-Hz-Watcher greift nicht mehr, die Seite wird erst beim Annehmen aus ihrem Schnappschuss gelesen. Nur bei Quests, Gespräche werden während des Dialogs gelesen (Nutzer, 21.12.): Gespräche liest Spoken direkt aus dem Ereignis, Quests über den Watcher. Nach Test 297 Ursache beheben.
- Bug Geldbuch: ein Verkaufsbrief über mehrere eigene Auktionen derselben Ware findet keine davon. Am 24.12. kamen 6264 Kupfer (543 + 240 Rauer Stein zu 8) ohne Item an, am 30.12. galten beide Auktionen als abgelaufen. `Match` in `LedgerSources.lua` nimmt nur Auktionen, die mindestens so viele Stück haben wie der Brief.
- Bug: zwei eigene Charaktere mit gleichem Vornamen teilen sich einen Eintrag: eigener Plan `full-name-keys.md` (S-373 bis S-375).
- Auktionshaus: S-307 wartet auf `collector.md` S-254 (`auction-rebuild.md`).
- Schaden erhalten und Heilung (`damage-taken-healing.md`): gebaut, Tests 280, 310–312; S-325 wartet auf Test 295 (Schild, zwei Gegner), danach die Sonde entfernen.

## Bei mir, nach deinen Tests

- Ergebnisse lesen (`luajit tools/test_results.lua` in `ForeverTestPad/`), Häkchen in den Plänen, bestandene Tests aus `ForeverTestPad/tests/tests.md` streichen, `next-tests.md` nachziehen.
- Test 93: Ergebnis des Taint-Logs in `docs/taint.md` eintragen (S-73).
- Nach den Tests 100–102 und 105 kann BagSync weg, nach 97–98 Titan.

## Als Nächstes (Belegung und Verkauf)

- Belegung (`bindings-overhaul.md`): S-104 Peek map auf L3 öffnet (Test 117), ob Autorun bei L3-Kombis mitläuft, prüft Test 123; S-105 gebaut; S-114 (Autorun) und S-116 (getippte Peek map, Select) gebaut, warten auf Tests 123–124; S-106 gebaut (doppelte Belegungen ziehen auf ihre Aktionen um), im Spiel zu prüfen; als Nächstes S-107.
- Rückmeldungen (`feedback-nov.md`): gebaut, warten auf Tests 97, 98, 107, 131, 178: S-119/S-128 Leiste, S-120 Berufskarte, S-123/S-124 Suche, S-125 Liste „Group“. S-117: die Kamera dreht am Anfang mit, Ursache bekannt, S-118 wartet auf die Wahl des Nutzers. S-121 erledigt; S-122 gebaut (Test 187). S-126 ist Test 132. S-130 Auswahl-Ringe über der Pad-Leiste gebaut (Test 133).
## Zurückgestellt ohne Priorität (Addons-Modul, `controller-addons.md`, seit 21.12.)

- S-28 Tab "Addons" im ImprovedForever-Fenster, Ausführen, Hintergrund bei neuen Fenstern (im Test: `ForeverTestPad/tests/tests.md` 23–33)
- S-29 Eigene Befehle und Vorlagen
- S-30 AceConfig-Dialoge aus der Liste öffnen
- S-31 Addons speichern und neu laden
- S-32 Fenster mit Esc automatisch erkennen (L2/R2 und Cursor für Addon-Fenster)
- S-33 Einstellungsfenster des Spiels
- S-34 AceConfig-Dialoge bedienen
- S-35 Ausklapp- und Rechtsklick-Menüs

## Review-Befunde (`review-fixes.md`)

- S-58 Ausnahmen in CLAUDE.md eingetragen; offen: Taint-Log (Test 69), danach `SetVerticalScroll` im Quest-Dialog behalten oder durch den rechten Stick ersetzen
- S-61 Auren-Anzahl aus `UNIT_AURA` statt 5-Hz-Abfrage (Sonde nötig)
- S-64 `UnitIsUnit` im Kampf (Test 34)

## Performance (`performance.md`)

- S-40 Messung im Kern: gemessen, Fokuswechsel sind nicht die Ursache; offen: welches Fenster ruckelt, und die Spitze von 9,1 s im Auktions-Modul

## Kleinere

- „Add Task“ unter dem Task-Fenster (S-364): wechselt das Pad mit L2/R2 ins Task-Fenster, während „Add Task“ offen ist, liegt dessen Legende (6 unter dem Fenster) über dem oberen Rand von „Add Task“ (10 darunter). Vorschlag: die Legende steht dann unter „Add Task“. Wartet auf Test 294 und die Wahl des Nutzers.
- S-363 bis S-365, S-107 und S-4 gebaut, warten auf Tests 294, 324 bis 327.
- S-140 (`new-features-nov.md`): Markieren in der Spielwelt, Wünsche gesammelt; die Auswahl folgt nach Test 323.
- Auktionshaus-Tage in UTC (`Today()` in `Auction.lua`), Journal-Tage in Ortszeit: ein AH-Tag beginnt um 01:00 MEZ. Umstellen bräuchte eine Migration aller gespeicherten Tage; erst bei echtem Bedarf (`review-auction-2026-11-30.md` #10).
- Einstellungsfenster hängt (Elemente übereinander, kein Weg hinaus): Ursache offen, in Test 136 (01.01.2027) nicht mehr aufgetreten; Test 155 prüft weiter. Verdacht: eine Seite scheitert beim Aufbau (Junk-Tab zuletzt offen).
- Rare-NPCs (Rang 2 und 4 in `WorldData.lua`, 507 mit Spawnpunkten): Wiki-Liste je Zone mit „Show on Map“, Pins auf Welt- und Peek-Karte, beim Mouseover/Ziel erkannt hervorgehoben auf der Minimap und dezent gemeldet. Entschieden: Karten-Pins standardmäßig an, Schalter im Map-Tab; Fund in der Mitte der Panel-Leiste (wenn an), auffällig im Chat, kurzer Ton nur beim ersten Fund; Minimap-Pin am nächsten Spawnpunkt, bis angezielt oder Zone verlassen. a + b gebaut in `feat/rares`, in `test/all` (Test 141); Erkennung nach Sonde `rares` (Test 140).

- Begleiter-Pads im Aussehen von Immersion, nur optisch (`immersion-companion-pads.md` S-6, erst besprechen).
- S-28 im Spiel beobachten: das ImprovedForever-Fenster ist FULLSCREEN_DIALOG und kann ein neues Fenster im Hintergrund verdecken (dann im Hintergrund eine Ebene tiefer); das Loslassen von A kann im gerade geöffneten Fenster landen; Kampfbeginn im Hintergrund nur im Code geprüft.

- Immersion, gefunden nebenbei: `GamepadBar.lua:1505` (Begleiter-Pads) ist von `/if perf` nicht erfasst.
- Auren-Reihe im Kampf: Abstand bleibt beim Zählstand vor dem Kampf; Ausbau: Zählung aus `UNIT_AURA` updateInfo (added/removed), falls im Kampf lesbar (Sonde nötig).
- Auction, gefunden nebenbei (`auction-houses.md`): die Realm-Sonde (`ProbeRealm`, `IF.db.realmLog` in `Auction.lua`) läuft noch; entfernen und ihr Log leeren, sobald Test 156 durch ist.
- `HudLayout.lua:191` (Spiel-Auren bei ausgeschalteter Immersion-Reihe) behält den festen Abstand für die Begleiter-Karte (Entscheidung des Nutzers): ein Abstand nach der gezeigten Karte hieße, das Edit-Mode-Layout bei jedem Begleiterwechsel neu zu speichern, und das nicht im Kampf.

## Gebaut, wartet auf Test (Branch in `test/all`)

- `new-features-nov.md`: Bedrohungsmesser (`feat/threat`, S-137/S-138), Symbole und Sammel-Ortung im Minimap-Tab (`feat/loot-highlight`), Rested-Erinnerungen (`feat/xp-reminder`, S-143), überwachte Tasten (`refactor/key-watch`, S-146); Tests 144–154.

- Berufskarte (`feat/professions`, `professions.md`; Tests 107–108).
- Taschen-Modul Bags & Bank (`feat/bags`, S-82 bis S-85; Tests 100–102, 105); Ausrüstung (S-186, 5a967a0, nur in `test/all`, noch nicht in `feat/bags`; Tests 211–212).
- Auktion: S-69 (`Price`, „Auction window“ nur fürs Fenster), S-90 (unter Händlerpreis, Gewinn je Stück und Stapel), S-91 (Schwellen) in `auction-skillup-prices.md` (Tests 86, 88, 95, 161, 184, 226).
- Info-Leiste S-92 bis S-94 (`panel.md`): immer oben, Erfahrung als Zahlen, Ausrüstung (Tests 97–98).
- Karte per Tippen, Zauberstab auf Viereck, Reload-Knopf, General-Schalter (Tests 111, 112, 121, 241).
- Verkauf (`junk-needs.md`): Rüstung/Waffen als Reagenz (`fix/junk-gear-reagents`, S-110), Berufe der Twinks (`feat/junk-alt-professions`, S-111, S-112; Tests 114–115).
- Improved-Forever-Rad bearbeitbar (`feat/wheel-panels-editable`, S-108; Test 118).
- Peek map als normale Aktion (`feat/peek-map-action`, S-105; Tests 117, 119–121).

- Gruppen-Ziel (`fix/immersion-party-target`): gelber Spiel-Zielrahmen über dem Questtracker ausgeblendet, für alle Einträge des Raid-Stil-Gruppenfensters samt dem eigenen und den Begleitern, auch nach jeder Aktualisierung durch das Spiel; dünne goldene Linie auf der Karte des Ziels (tests.md 34–38, 41, 60). Kurze Restzeiten beim Ziel bestanden; Buff-Leiste, Namensplaketten und Kampf offen (39).
- Auren-Vorrang (`fix/immersion-aura-priority`): eigene und bald ablaufende Auren zuerst (tests.md 43, 45–47, 61, 63). Im Spiel bestätigt: die Reihe des Spielers zeigte zu wenige (3 von 4), Obergrenze falsch berechnet. Behoben, in `test/all`: Obergrenzen aus der Größe der gebauten Icons, Debuff-Plätze an Buffs solange kein Debuff, Anfang nach Spieler bzw. Begleiter-Karte, Ende an den gezeigten Gruppenkarten samt `partyX`, Umbruch nach oben (bis 3 Zeilen); Tests 43, 61, 63. Neu: nie fällt eine Aura aus Platzmangel weg (keine Obergrenzen mehr); ist die dritte Zeile voll, rücken die Symbole zusammen bis zum Überlappen (Zeitangaben dann aus), im Kampf mit der letzten bekannten Anzahl; Tests 63, 65.
- Abklingzeit-Reihe beginnt an der rechten Kante der gezeigten Gruppenkarten samt `partyX`, ohne Karten wie bisher (`fix/immersion-aura-priority`, tests.md 66).
- Kleinigkeiten (`fix/immersion-small`): `ZoneBanner.lua` ohne globale `_`, Kommentar über `IN.Watcher`. Kein sichtbarer Unterschied.
- Weniger Speicher pro Frame (`perf/immersion-profiling`): keine neuen Tabellen mehr für Leuchtlinien, Ring-Segmente, runden Ring-Pfad und Icon-Farben; Combo-Punkte der Namensplaketten hören nur noch auf Ereignisse des Spielers. Kein sichtbarer Unterschied.
- Abklingzeit beim LT/RT-Wechsel (`fix/immersion-cooldown-swap`, tests.md 50–51).
- Quest-Belohnungen: Zauber, Währungen, Titel, Fertigkeitspunkte, Ehre, noch nicht geladene Belohnungen (`fix/immersion-quest-rewards`, tests.md 54). Ziel: so viel wie möglich zeigen, ohne vollgestopft oder falsch zu wirken; normaler Ruf nur, wenn die Frage zu Ruf-Belohnungen (oben, bei dir) die API findet, dann auf der Abgabe-Seite.

## Neu gemeldet

- Auktionshaus, gemeldet 29.11. (in dieser Reihenfolge):
  - [x] „Bargains“ / „Below vendor price“: „Usable only“, „Up to my level“, Qualitäten griffen nicht (Stufe-50-Items bei Stufe 14). Behoben (64b0ae8), im Spiel zu prüfen.
  - [x] Auktionen-Tab, Roter Farbstoff (Ware, 52er-Stapel, 74c je Stück): „1c each“ und „-98%“. Ursache: eine angebotene Ware nennt den Stückpreis, er wurde durch 52 geteilt. Behoben (6fefbc3), im Spiel zu prüfen.
  - [x] Tooltip „you sold for 2s 22c each“: ein verkaufter Teil einer Ware nennt die Summe (3 × 74c = 222), sie wurde als Stückpreis gespeichert. Behoben (6fefbc3); der eine alte Eintrag (Roter Farbstoff, 3 für 6s 66c) bleibt falsch gespeichert.
  - [ ] Verkaufen-Tab: „None listed now“ bei Roter Leinentasche, obwohl 338 ab 3s 50c im Angebot (falsch und schädlich für den Preis). Ursache (Sonde): `SendSellSearchQuery` mit Stufe-0-Schlüssel bekommt bei Nicht-Commodities keine Antwort, die leere Antwort überschrieb die Angebote aus dem Kaufen-Tab. Fix a4dafb6 (Suche wie im Kaufen-Tab mit Stufen-Schlüssel); im Spiel prüfen.
  - [x] Liste springt beim Durchsuchen des Hauses: Zeilen bleiben stehen, nur verschwundene raus, Neues am Ende (3664a78); im Spiel prüfen.
  - [x] Kein Halte-Ring, wo ein Druck kauft (3664a78); im Spiel prüfen.
  - [x] `Co-Authored-By: Claude` aus den ungepushten Commits entfernt (feat/auction-houses, fix/button-names, test/all). 33 schon gepushte Commits in origin tragen sie weiter.
  - [x] S-341 Kaufen-Tab: bei einer Namenssuche „0 of 1 shown (filters)“ anzeigen, wenn Filter Treffer ausblenden (`AuctionBuyClassic.lua`: `SendQuery`, `FilterResults`, `ResultsIn`, `RenderResults`).
    Decided: Bei einer Namenssuche (`Searching()`) gehen „Usable“, „My level“ und die Qualitäten nicht an den Server (alle Qualitäten, `maxLevel` 0), `OwnFiltered` wendet sie auf die Treffer an; so zählt die Zeile jeden Filter. Zeigt die Liste danach weniger als `LIST_ROWS` und hat der Server noch mehr, wird nachgeladen wie heute bei „Upgrades only“. Kommen Item-Daten später, wird neu gefiltert. Kategorien, Bargains und Below vendor price bleiben, wie sie sind.
    Decided: Statuszeile bei ausgeblendeten Treffern `<gezeigt> of <alle> shown (filters)` statt `<n> found`; sind noch nicht alle geladen, `<alle>+`. Blendet kein Filter etwas aus, bleibt `<n> found`. Ist die Liste leer, weil Filter alles ausblenden, steht in der Mitte „Hidden by your filters“ statt „Nothing listed here“; „Searching...“ hat Vorrang.
    Decided: Der Suchtext in der Statuszeile wird gekürzt (mit „...“, UTF-8-Zeichen nie zerteilt), damit die Zahl auch bei langem Suchtext in der einen Zeile sichtbar bleibt.
    Prüfungen in `tools/loadcheck.lua`: alles ausgeblendet, ein Teil, nichts ausgeblendet, wirklich nichts im Angebot, noch nicht alles geladen, langer Suchtext mit Umlauten, Kategorie unverändert.
  - [x] Tasten in Texten als `{A}`..`{Y}` über `IF.PadText` (Branch fix/button-names, Prüfung in loadcheck). Offen: L1/L2/R1/R2/L3/R3 in Texten stehen noch mit PlayStation-Namen.
  - [ ] Im Spiel zu prüfen: Waren-Kauf in „Below vendor price“ sucht nach dem Kauf sofort neu (vorher 5 s „Getting ready...“); gehaltener Druck in „Below vendor price“; Tests 161, 178, 231.

- [x] Spokens Stimme ließ sich mit dem Pad nicht beenden (gemeldet 07.12.): gewählte Gesprächsoptionen sammelten Zeilen an, das Schließen stoppte nur die erste. Behoben in `NpcDialog.lua`, dazu die Aktionen „Spoken: stop“ und „Spoken: skip“ (`Actions.lua`); da94230, nur in `test/all`, Tests 213–214.
- Bug: Fehler in ImprovedForever beim Öffnen des Postkastens (Fehlertext fehlt).
- Immersion braucht in Spitzen sehr viel CPU. Vermutete Spitzen (nur Code gelesen): Abklingringe der Buff-Zeitleiste jedes Frame komplett neu (`BuffTimeline.lua:323-353`, `GamepadBar.lua:772-809`), Namensplaketten je Plakette jedes Frame (`Nameplates.lua:678-692`), GamepadBar-Watch 20 Hz (`GamepadBar.lua:1803-1873`), `IN.Settings()` mit Migration bei jedem Aufruf (`Module.lua:200-226`), Tooltip-/SpellTracker-Karten jedes Frame neu, volle Refresh je Einheiten-Event. Erst messen (`/if perf`, `C_AddOnProfiler`), dann nach Rang beheben. Messung gebaut (tests.md 48); Settings-Cache in Test (tests.md 49); Rest nach Messung. Die Ruckler kommen laut Nutzer beim Schließen von Fenstern, nicht im Kampf; `/if perf` misst dafür den langsamsten Einzelaufruf je Handler und die Frames über 5 ms je Addon.
- Auren-Reihe, Folgepunkte: die Abklingzeit-Spur rechts reserviert noch die feste Breite einer vollen Gruppe (`ROW_HALF`); `HudLayout.lua:191` (Spiel-Buffs bei abgeschalteter Reihe) nutzt noch den alten Begleiter-Abstand; Icons, die mit der Ersatzgröße 24 gebaut wurden, wachsen nicht mit, wenn die gemessene Größe später größer ist.
- `GamepadBar.lua` steht an Luas Grenze von 200 lokalen Variablen im Hauptteil; jede neue `local` dort scheitert.
- Gebaut, wartet auf Test: R2 nach Reload aus dem Rad (`fix/wheel-reload-release`, Test 111); Fokus-Modus des Test-Fensters (ForeverTestPad, Test 94); kürzere Buy-Liste und Menge in einer Zeile (Test 139); alte Verkaufstage teurer Stapelwaren einmalig verworfen.
- Lagerfeuer und andere Bodenziele ließen sich mit dem Pad nicht platzieren (gemeldet 01.01.): gebaut in `ImprovedForever/Place.lua` (A platziert, solange der Zielkreis da ist), wartet auf Test 339. Im Kampf geht es nicht, dort lassen sich keine Tasten umbelegen: Aufgabe 6 in `docs/tasks.md`.
- Am Ende eines Vollscans rechnet `FinishScan` alles in einem Frame: nachgespielt mit 327.900 Auktionen rund 4 s in lua5.1 (vor S-297 rund 3,7 s), im Spiel nicht gemessen. Lösung wie bei der Deal-Liste: in Scheiben je Frame.
- Auktionshaus flackert, beim Scannen und ohne (gemeldet 29.11.): behoben, dass der Cursor der Buy-Liste bei jedem Neuzeichnen (~0,7 s) seine Einblendung neu spielte; was danach noch flackert, benennt der Nutzer. Weitere Verdachte: volles `BY.Render()` bei jeder Live-Antwort, Liste neu sortiert (`RemakeOurs`) bei jeder Preisänderung. Messen mit `/if perf`.

## Später

- Farm-Empfehlung: was lohnt sich wo (Wunsch vom 01.01.). Voraussetzung ist der Sammler mit Daten-Addon (`collector.md` S-254, S-256): was sich verkauft und zu welchem Preis, kommt von dort; wo es die Ware gibt, aus den Weltdaten; Gold je Stunde aus dem Loot-Modul nur als Ergänzung. Dropchancen fehlen in den Daten.
- Ausrüstungs-Sets: speichern und mit dem Pad über ein Rad wechseln (Wunsch vom 01.01., ohne Termin). Baut auf dem Rad zum Schmuckwechsel auf; im Kampf lassen sich nur Waffen wechseln.
- ImprovedForever auf Deutsch: eigener Plan `locale-de.md` (S-127), nach den anderen Plänen. Dort mitbedenken: Platz für längere deutsche Texte in Menüs und Legenden; kleinere Vorstufe wäre nur die Navigator-Legende über Spieltexte.
