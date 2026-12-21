# Erledigt aus `debug-live.md`

### S-187 Trägt ein Screenshot die Daten?
- [x] Aus Addon-Code erlaubt, auch ohne Tastendruck (Timer): ja, beide Versuche
- [x] Lesbar trotz JPG: 0 Fehler in jeder Kästchengröße ab 4 Pixel, schwarz-weiß und in 8 Farben
- [x] Dauer 0,34 s je Bild, Zeichnen von 12.200 Kästchen beim ersten Mal 81 ms
- [x] Menge bei 4K: 63 KB je Vollbild (4 Pixel, schwarz-weiß); ein Viertel des Bildes fasst rund 16 KB
- Dateinamen zählen in Sekunden: höchstens ein Bild pro Sekunde

Depends on: none
Kind: spike

### S-188 Sender im Test-Addon
`/tp live` sammelt die Zeilen von `TP.Log` und der Sonden in `ImprovedForever` und fotografiert sie in Paketen mit Nummer, Länge und Prüfsumme: sobald ein Bild voll ist, spätestens einige Sekunden nach der letzten Zeile. Das Muster steht nur für das Foto auf dem Schirm. Jede Zeile trägt ihre Zeit auf die Millisekunde (`GetTimePreciseSec`), die Messung hängt also nicht am Zeitpunkt des Fotos. Während eines Kaufs und kurz danach wird nicht fotografiert, damit das Foto die Messung nicht stört. Geheime Werte erscheinen als `<hidden>`.
- [x] Check `luajit tools/live_check.lua`: zerlegte und wieder zusammengesetzte Zeilen sind gleich, auch mit Umlauten und über Bildgrenzen
- [x] Ausgeschaltet läuft kein `OnUpdate`
- [ ] Im Spiel (Test 236): das Aufblitzen stört beim Spielen nicht, sonst kleinere Fläche oder nur auf Knopfdruck

Depends on: S-187

### S-189 Leser auf dem PC
`ForeverTestPad/tools/shot_read.py` liest neue Bilder aus dem Ordner `Screenshots` und gibt die Zeilen aus. Gelesene Muster-Bilder löscht es nur mit einem eigenen Schalter, nie andere Screenshots.
- [x] Selbsttest im Skript: erzeugtes Bild → richtige Zeilen; ein gestörtes Kästchen → Paket verworfen und gemeldet
- [ ] Im Spiel (Test 236): 1000 nummerierte Zeilen, keine fehlt

Depends on: S-188
