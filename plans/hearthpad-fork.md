# Hearthpad Forever: vom Fork zum eigenen Addon

Ziel: die gewählten Änderungen aus MarkGs Repo übernehmen, dann den Fork verlassen: eigenes öffentliches GitHub-Repo unter MIT, eigener Name, ohne QuestieDB-Daten, ohne die gestrichenen Module und ohne MarkG-spezifische Inhalte.

## Entschieden

- Name „Hearthpad Forever“, Ordner `HearthpadForever`, `HearthpadForever_Auction` usw., Befehl `/hearth`.
- MIT. MarkGs und EasyControllers Copyright-Zeilen bleiben in der Lizenz, die Autorennamen in den Commits.
- Kein CurseForge, nur GitHub. Eine gemeinsame Version für alle Module.
- `test/all` wird der neue Hauptstand `main`. Keine PRs, weder an MarkG noch im Fork.
- Keine regelmäßigen Upstream-Merges mehr, einzelne Fixes von Hand.
- Raus: Camp, Breathing, Vibration, Quest Tracker, `docs/appboost`, `docs/feature-requests.md`, `docs/cf-comments.json`, Spendenlinks, CurseForge-IDs.
- Nicht übernommen: 5a40f25 (gefährliche Zerstören-Liste), 22d2b32 (Quest Tracker).
- QuestieDB ist ein eigenes, optionales Addon. Porträts kommen aus einem eigenen, optionalen Daten-Addon unter GPLv3.

## Aufgaben des Nutzers

Alles andere in diesem Plan macht Claude. Einzelheiten stehen beim jeweiligen Schritt.

Claude meldet sich, wenn es so weit ist:

1. **S-201 Repo für das Daten-Addon**: auf GitHub ein leeres öffentliches Repo anlegen, pushen, den Ordner in den AddOns-Ordner verlinken.
2. **S-204 Neue Ordner verlinken**: auf PC und Deck die alten Links im AddOns-Ordner durch die neuen ersetzen.
3. **S-205 Einstellungen mitnehmen**: Spiel schließen, `WTF` sichern, das Werkzeug auf PC und Deck ausführen.
4. **S-208 Öffentliches Repo**: nach Claudes Prüfung der Historie auf GitHub ein leeres Repo anlegen und pushen.

## Phase 1: Änderungen von MarkG

Nichts davon ist im Spiel getestet; die übernommenen Commits behalten ihren Autor.

## Phase 2: Entfernen

Vor dem Umbenennen, damit weniger umzubenennen ist.

### S-280 QuestieDB installieren
Wichtig: ohne QuestieDB fehlen seit S-198 Drops, Händler und Quests in Wiki und Junk-Bewertung. Der Nutzer legt QuestieDB direkt in den AddOns-Ordner; es wird nicht verändert und gehört deshalb in kein Repo.
- [x] QuestieDB steht im AddOns-Ordner und lädt im Spiel ohne Fehler
- [x] Tests 253 und 254 bestanden (01.01.2027)

Depends on: none
Kind: human

### S-199 `WorldData.lua` und `vendor/QuestieDB` entfernen
Dazu die Erzeuger in `tools/sync_forever_data.py`. Das Wiki zeigt an den leeren Stellen (Beute, Händler, Quests) einen Hinweis auf QuestieDB.
Porträts und Lehrer stehen bis S-201 in `NpcData.lua` (144 KB, `tools/make_npc_data.py`). Die Liste der Händlerpreise bleibt die der letzten `RecipeData.lua`, weil keine Client-Tabelle die Ware der Händler nennt.
- [x] Größe des Pakets (`ImprovedForever-All.zip`): vorher 2.956 KB, nachher 2.131 KB
- [x] `luajit tools/loadcheck.lua each` ist grün, mit und ohne QuestieDB-Attrappe

Depends on: S-198, S-200, S-280

### S-200 Porträts lernen
Prüft im Spiel, ob ein `PlayerModel` nach `SetUnit` mit `GetDisplayInfo()` das Aussehen eines NPCs nennt (beide Funktionen stehen in Forevers API-Doku).
Befund (Sonde vom 01.01.2027): nein. Bei allen 12 NPCs kommt 0, sofort, nach 0,3 und nach 1 Sekunde, per Mouseover, und bei dem als Ziel und Gesprächspartner geprüften NPC auch dort. Porträts lassen sich so nicht lernen.
- [x] 10 NPCs geprüft: keine Nummer, also kein gelerntes Porträt
- [x] Wege getrennt notiert: Ziel, Mouseover, Gesprächspartner

Depends on: none
Kind: spike

### S-201 Daten-Addon für Porträts und Lehrer
Eigenes kleines Repo unter GPLv3, erzeugt aus den cMaNGOS-Daten (Porträts rund 80 KB, dazu die Lehrer der Rezepte). `IF.GameData` fragt dieses Addon, sonst kein Porträt; `NpcData.lua` geht dorthin.

Depends on: S-199, S-200

## Phase 3: Name und Repo

### S-203 Umfang der Umbenennung
Decided (01.01., Nutzer): alles in einem Lauf per Skript: Ordner, TOC-Titel, Befehl, globale Tabelle `ImprovedForever`, Rahmennamen, und das Kürzel `IF` im Code wird `HP`.

Depends on: S-194, S-195, S-197, S-199
Kind: decision

### S-204 Umbenennen
Ein Skript benennt um, ein Commit. `/if` bleibt nicht als Alias. Auf PC und Deck verlinkt der Nutzer die neuen Ordner.

Depends on: S-202, S-203, S-199

### S-205 Einstellungen und Daten mitnehmen
Das Spiel sucht die gespeicherten Daten unter dem neuen Ordnernamen. Ein kleines Werkzeug kopiert bei geschlossenem Spiel die Dateien `ImprovedForever*.lua` im `WTF`-Ordner auf die neuen Namen und benennt die Variablen darin um; die alten Dateien bleiben liegen. Der Nutzer führt es auf PC und Deck aus.

Depends on: S-204

### S-206 Test-Addon und Baganator-Brücke nachziehen
`ForeverTestPad` und `ImprovedForever-Baganator` sprechen das Addon mit dem neuen Namen an. Zwei Repos, ein Commit je Repo.

Depends on: S-204

### S-207 Historie filtern
In einem frischen Klon: `WorldData.lua` und `vendor/QuestieDB` aus allen Commits, dazu die 33 Zeilen `Co-Authored-By: Claude`. Grundlage ist `test/all`, daraus wird `main`; die alten Branches bleiben im Fork.

Depends on: S-204

### S-208 Öffentliches Repo anlegen
Der Nutzer legt das Repo an und pusht. Davor prüft Claude die ganze Historie auf Zugangsdaten, private Pfade und E-Mail-Adressen.

Depends on: S-207
Kind: human

### S-209 Regeln, README und Release
`CLAUDE.md` gekürzt: Fokus, Cursor, Taint, Maus und Tastatur, ein Junk-Urteil, Datenprüfung, Debugging. README mit Dank an MarkG und EasyController. Release-Workflow baut ein Zip für GitHub.

Depends on: S-208
