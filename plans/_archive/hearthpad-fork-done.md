# Erledigt aus `hearthpad-fork.md`

### S-267 Werbe-Doku, Spendenlinks und CurseForge entfernen
Decided: die Arbeit liegt fertig in Commit bc9bb75 und wurde nur wegen S-191 zurückgenommen (eedbee2). `git revert --no-commit eedbee2` bringt sie zurück; was spätere Commits in den gelöschten Dateien geändert haben, entfällt mit.
`docs/appboost`, `docs/feature-requests.md`, `docs/cf-comments.json` und `tools/cf_comments.py` fallen weg, dazu der AppBoost-Abschnitt in `CLAUDE.md`, `.github/FUNDING.yml`, die Spendenlinks im README, `X-Curse-Project-ID` in allen TOC-Dateien und der CurseForge-Upload in `tools/release.py` und `.github/workflows/release.yml`. Das Zip für GitHub baut der Workflow weiter. Verweise auf Entferntes (README, `docs/tasks.md`) gehen mit.
- [x] `git grep -niE 'appboost|x-curse|ko-fi|paypal|cf_comments|cf-comments|feature-requests'` findet nur noch `CHANGELOG.md`
- [x] `luajit tools/loadcheck.lua each` ist grün

Depends on: none

### S-191 Rad und Belegung
Übernimmt 3aa9450 (Radbelegung von einem Charakter ohne das Rad zurückgesetzt), ab42c47 (Schultertaste nach dem Knopf gewählt), PR #59 (Zauber mit Abklingzeit bricht das Rad im Kampf), #53 (Triangle löst alle Ränge), #62 (Trigger-Makros mit Zauberstab) und #52 (Einstellungsfenster behält seine Knöpfe).
Decided: die Übernahmen und die ersten Korrekturen stehen in den Commits 3f02d08 bis 5829a08 und ab557e5, sie bleiben. Zu bauen ist nur noch, was die Prüfung offen ließ:
- `WandShoot.lua` `LayerMacro`: nach einem Seitenwechsel der Leiste im Kampf läuft bis zum Kampfende das Makro der alten Seite. Die Taste muss wirken, was die gezeigte Seite hält; geht das im Kampf nicht sicher, bleibt es beim `/click` des Knopfs, sobald sich die Seiten unterscheiden.
- `Actions.lua`: kommen die Rangtexte (`SPELL_TEXT_UPDATE`), werden auch die R3-Kombinationen neu gesetzt (`IF.ApplyRingBindings`).
- `BindEditor.lua`: ein Zauber, von dem nur ein Rang bekannt ist, erkennt auch die Taste mit `spell:<id>:rank`; „Highest“ auf der Leiste bleibt stehen, wenn der oberste Rang ausdrücklich auf eine andere Taste gelegt wird.
- `GamepadBar.lua`: ein gewählter Rang bleibt gewählt, wenn man seine Kachel auf eine andere Taste zieht.
- [x] Checks für `W.Macro`: ein Platz mit Makro gibt dessen Text, ein Platz mit Zauber `/click`, zwei gleichnamige Makros `/click`; ohne die Prüfung auf `subtype` scheitert einer
- [x] Je ein Check für die vier Punkte oben
- [x] Jede Änderung ist ein eigener Commit mit dem ursprünglichen Autor
- [x] `luajit tools/loadcheck.lua each` ist grün
- [x] Tests für das Rad im Kampf und für #52, #53, #62 stehen in `ForeverTestPad/tests/tests.md`

Depends on: none

### S-192 Immersion
Übernimmt PR #47 (Makro-Abklingzeit im Kampf), aus 9092773 nur das Quest-„!“ an der Namensplakette und 63f9b60 (Schalter für das Ausblenden des Chats). In `Nameplates.lua` bleibt unser Filter für Energie-Ereignisse, die neuen Ereignisse werden getrennt angemeldet.
- [x] Gesundheitszeile und PvP-Abzeichen aus 9092773 sind nicht dabei
- [x] `luajit tools/loadcheck.lua each` ist grün, Tests stehen in `tests.md`

Depends on: none

### S-193 Junk und Händlerpreis
Übernimmt af2e06a (Schalter: Items für noch nicht angenommene Quests nicht behalten) samt nil-Prüfung auch für `Upgrades.lua:406` und `RecentLoot.lua:838`, und aus 11603c8 nur die Warnung vor dem Verkauf unter Händlerpreis.
Decided: unter Händlerpreis steht eine rote Warnzeile, und vor dem Einstellen fragt das vorhandene Fenster `IF.AuctionConfirm` nach (A ja, B nein). Die Mengenwahl aus 11603c8 kommt nicht mit.
Decided: die Arbeit liegt in den Commits 6046a8d, d8af162, 925daa6, 6767237, 322691d und b3e2d9a und wurde wegen eines Fehlers zurückgenommen. Sie kommt per `git cherry-pick` wieder, dazu die Korrektur: ein zweiter Druck innerhalb von `POST_GAP` auf die Nachfrage zeigt dieselbe Frage mit derselben Laufzeit, Menge und demselben Preis noch einmal und stellt nie selbst ein (`AuctionSellClassic.lua`, dort rief er `DoPost(e)` auf, das den inzwischen geänderten Preis las).
- [x] Ein Check: Preis ändert sich bei offener Frage, zweiter Druck nach 0,2 s, nichts wird eingestellt, die Frage nennt den alten Preis
- [x] Ein Check in `tools/loadcheck.lua` scheitert ohne die nil-Prüfung
- [x] `luajit tools/loadcheck.lua each` ist grün, Tests stehen in `tests.md`

Depends on: none

### S-194 Camp und Breathing entfernen
Beide Ordner samt Icons, Werkzeugen (`tools/make_camp_icon.py`, `tools/make_rest_motion.py` nach Prüfung), README-Zeilen und Einträgen im Verpacken.
- [x] `grep -rn` nach beiden Namen findet nur noch `CHANGELOG.md`
- [x] `luajit tools/loadcheck.lua each` ist grün

Depends on: none

### S-195 Vibration entfernen
Der Ordner und alle `IF.Vibe`-Aufrufe (14 Dateien in Kern, Auction, Chat, Junk, Wheel, Wiki, Minimap).
- [x] `grep -rn 'IF.Vibe'` ist leer
- [x] `luajit tools/loadcheck.lua each` ist grün

Depends on: none

### S-196 Sortierung in der immersiven Questanzeige
`QuestPeek.lua` sortiert nach Level (auf- und absteigend), Zone, Titel oder Entfernung, fertige Quests oben, unten oder eingereiht. Vorlage ist die Sortierung des Quest Trackers. Kein Rechtsklick-Menü.
Decided: drei normale Zeilen in den Immersion-Einstellungen (Sortierung, fertige Quests, aktuelle Zone zuerst), ohne Varianten. Die verfolgte Quest steht weiter immer oben.
- [x] Check in `tools/loadcheck.lua`: feste Questliste, je Sortierung die erwartete Reihenfolge
- [x] Die bisherige Einstellung des Nutzers wird übernommen

Depends on: none

### S-197 Quest Tracker entfernen
Ordner, `tools/fork_objective_tracker.py` und der Abschnitt in `CLAUDE.md`. Ohne das Modul zeigt das Spiel seinen eigenen Tracker, mit Immersion übernimmt `QuestPeek.lua`.
Decided: der Ton bei erfülltem Questziel (`ObjectiveSound.lua`) zieht samt Schalter nach Immersion um, die bisherige Einstellung gilt weiter.
- [x] `grep -rn` nach dem Modulnamen findet nur noch `CHANGELOG.md`
- [x] `luajit tools/loadcheck.lua each` ist grün
- [ ] Test im Spiel eingetragen: Tracker des Spiels sichtbar ohne Immersion, Questanzeige mit Immersion

Depends on: S-196

### S-198 Daten aus dem installierten QuestieDB
`GameData.lua` liest schon `LibQuestieDB`, wenn es installiert ist. Offen: NPC nach Name, Questgegenstände, Rares, Lehrer. Danach kommen alle Leser (Wiki, Map, Minimap, Wheel, Professions, Auction, NPC-Dialog, Journal) über `IF.GameData`, keiner mehr direkt an `IF.WorldData`.
Decided: Lehrer und Porträts stammen aus cMaNGOS, nicht aus QuestieDB. Sie bleiben in diesem Schritt in `WorldData.lua`, nur der Zugriff läuft über `IF.GameData`; später wandern sie in das Daten-Addon (S-201).
- [x] `grep -rn 'IF.WorldData'` trifft nur noch `GameData.lua`, dazu `WorldData.lua` selbst und seinen Erzeuger
- [x] Vergleich alt gegen neu über alle Einträge (QuestieDB 1.0.5), keiner von unseren fehlt dort. Abweichungen: Beute 5 Gegenstände, NPCs 3 Zonen und 3 Fundorte, Objekte 1 Zone und 8 Fundorte, Quests 10 Geber, 7 Völker, 13 Folgequests, 2 Vorquests, 239 Zieltexte (leere Zeilen), Rares 1 mehr, NPC nach Name 10, Quests eines NPC 294 Namen bei Abgabe und 79 bei Annahme, fast alle weil unsere Daten Quests ausließen
- [x] Ohne QuestieDB lädt jedes Modul ohne Fehler und lässt die betroffene Angabe weg

Depends on: none

### S-202 Erscheinungsbild
Mehrere Varianten für Logo, Addon-Icon und Farbakzent als Artefakt, der Nutzer wählt.
Decided: Icon E aus dem Logo-Artefakt (Dackel, ums Herdfeuer gerollt, von oben), Akzent #ffb258.

Depends on: none
Kind: decision
