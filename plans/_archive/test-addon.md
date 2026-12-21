# Test-Addon: die Tests im Spiel wie Quests

Ziel: Die Tests aus `ForeverTestPad/tests/tests.md` laufen im Spiel über ForeverTestPad (unser Sonden-Addon, wird nie ausgeliefert): ein Fenster zeigt den nächsten Test mit Vorbereitung und Kampf-Hinweisen, prüft, was sich erkennen lässt, selbst, nimmt Bestanden / Nicht bestanden / Überspringen entgegen, macht Screenshots und loggt alles in die gespeicherten Variablen. Ich lese das Log und hake in `ForeverTestPad/tests/tests.md` und den Plänen ab.

Regeln: Die Testtexte bleiben in `ForeverTestPad/tests/tests.md` (eine Quelle); `tools/tests_to_lua.py` erzeugt daraus `ForeverTestPad/TestData.lua`, Reihenfolge nach `ForeverTestPad/tests/next-tests.md`. Selbst erkannt wird nur, was eindeutig ist (Addon an/aus, CVar `taintLog`, ein ImprovedForever-Zustand, eine Chat-Meldung von ImprovedForever); Aussehen beurteilst du. Eine Blockade (`ADDON_ACTION_BLOCKED` / `FORBIDDEN`) während eines Tests wird mit Addon und Funktion festgehalten und macht einen Screenshot; ob der Test damit scheitert, entscheidest du.

### S-74 Test-Fenster in ForeverTestPad

- `/tp tests` öffnet das Fenster (Esc schließt, mit dem Pad über ImprovedForevers Fenster anderer Addons bedienbar); ein Banner oben zeigt den laufenden Test, solange das Fenster zu ist.
- Knöpfe: Zurück / Weiter, Start, Bestanden, Nicht bestanden, Überspringen, Screenshot, Notiz (eine Zeile).
- Log: `ForeverTestPadDB.tests[id]` mit Ergebnis, Zeit, Notiz, Blockaden, erfüllten Prüfungen und Screenshot-Zeiten.
- `tools/test_results.lua` liest die gespeicherten Variablen und listet die Ergebnisse.

- [x] Generator, Fenster, Prüfungen, Log, Ergebnis-Leser gebaut; Syntax- und Globals-Prüfung
- [ ] Im Spiel: Fenster öffnen, mit Pad und Maus durch einen Test gehen, Screenshot landet im Ordner `Screenshots`, `/reload`, `luajit tools/test_results.lua` zeigt das Ergebnis (Test 94)

Depends on: none

### S-274 Tests sauber machen
Nächstes Todo laut Nutzer (18. Dezember). `ForeverTestPad/tests/tests.md` hat 218 offene Tests aus vielen Runden: Abschnitte nach alten Branches (`feat/journal-ledger`, `feat/fishing-weapon-swap`), Tests zu entfernten oder umgebauten Teilen, doppelte Prüfungen, keine klare Ordnung der Nummern. `next-tests.md` hat dadurch über zehn Zeilen.
Decided: sauber heißt: alles wegwerfen, was aus irgendeinem Grund überholt ist, zusammenführen, was geht, und bei jedem Rest prüfen, ob er nötig ist. Gilt für die Spieltests (`tests.md`, `next-tests.md`) und die Checks in `tools/loadcheck.lua`.
Zuerst die Liste, erst nach dem Ja des Nutzers wird gelöscht (S-282, S-283).
- [x] Liste je Test in `tests.md`: bleibt, weg oder zusammen mit (Nummer), mit Grund (Teil entfernt, umgebaut, schon bestanden laut Plan, doppelt, nicht nötig) und Fundstelle im Code
- [x] Liste je Check in `tools/loadcheck.lua`: bleibt, weg oder zusammen mit, mit Grund; jeder „bleibt“ gehört zu Code, den es noch gibt
- [x] Vorschlag für die neue Ordnung der Abschnitte und für `next-tests.md` mit höchstens zehn Zeilen

Depends on: none
Ergebnis: `outcomes/S-274.md`, bestätigt 2026-12-18
Kind: research

### S-282 Spieltests aufräumen
Setzt die bestätigte Liste aus S-274 in `ForeverTestPad/tests/tests.md` und `next-tests.md` um. Pläne, die auf gestrichene oder zusammengelegte Nummern zeigen, werden nachgezogen (Liste in `outcomes/S-274.md`).
Decided (18.12.): Test 59 ist eine Frage und wandert als Todo nach `todo.md`. Die Tests 106 und 161 folgen der Regel aus S-284 (106: drei Tage mit Preis statt drei Kalendertage), dazu ein neuer Spieltest: Preis gefallen und alle Angebote billig, kein Schnäppchen-Abzeichen; ein einzelnes billiges Angebot bei stabilem Preis zeigt es weiter.
- [x] Jeder Test gehört zu einem Teil, den es im Code noch gibt, und prüft, was noch keiner prüft
- [x] Die Liste der gestrichenen und zusammengelegten Tests mit Grund steht in `outcomes/S-274.md`; die Zuordnung alt → neu im Commit `dc7a55e` (ForeverTestPad)
- [x] `next-tests.md` hat höchstens zehn Zeilen, `python3 tools/tests_to_lua.py` läuft

Depends on: S-274

### S-283 Checks in `tools/loadcheck.lua` aufräumen
Setzt die bestätigte Liste aus S-274 in `tools/loadcheck.lua` um.
Decided (18.12.): Die Rückgabe der Camp-Kamera (`campCamSaved` in `Core.lua`) samt Check fällt weg; Fishing nutzt sie nicht. Aber erst, wenn kein Charakter sie mehr gespeichert hat: am 18.12. hat Nat-Ürlich sie noch (SavedVariables lesen, sonst den Teil auslassen).
- [x] Jeder Check gehört zu Code, den es noch gibt; Checks desselben Verhaltens sind zusammengelegt
- [x] `luajit tools/loadcheck.lua each` grün, vorher und nachher gleich viele geprüfte Verhalten laut Liste

Depends on: S-274
