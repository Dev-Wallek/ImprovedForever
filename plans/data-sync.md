# Spieldaten aktuell halten

Die mitgelieferten Daten folgen dem Live-Client von selbst: Eine wöchentliche GitHub Action baut sie neu, prüft sie und öffnet bei Änderungen einen PR.

Quellen: wago.tools (Forevers Client-Tabellen: Rezepte, Zauber, Stufen, Bosse), cMaNGOS (Lehrer, ihre Kosten, Porträts; steht weder in QuestieDB noch im Client), das installierte Addon QuestieDB (Quests, NPCs, Beute, Händler, Erfahrung je Quest), das sich selbst um seine Aktualität kümmert. Die Daten aus cMaNGOS liegen im Daten-Addon (`hearthpad-fork.md` S-201), einem eigenen Repo unter GPLv3.

### S-376 Woher kommen die Questdaten?
`hearthpad-fork.md` S-199 entfernt `WorldData.lua` und `vendor/QuestieDB` zugunsten des installierten Addons QuestieDB. Das Addon bringt Erfahrung je Quest (`Support.Get("QuestXP").db`) und Dungeons samt Eingängen für Forever schon mit (gelesen in v1.1.20).

- [x] Entschieden

Decided (01.01., Nutzer): das installierte QuestieDB liefert die Questdaten, auch Erfahrung und Dungeons; S-199 bleibt, S-280 kommt vor „What now?“. Die Actions bauen nur Daten aus wago.tools und cMaNGOS.
Depends on: none
Kind: decision
Refs: ImprovedForever/plans/hearthpad-fork.md S-199, S-280

### S-377 Sync-Skript: Live-Client statt Beta, erster Lauf
`forever_build()` nimmt heute den höchsten Build ab 1.16 aus allen Produkten, also auch die Beta. Künftig zählt nur das Produkt `wowf`. Danach ein voller Lauf von `tools/sync_forever_data.py`, nach S-199 ohne QuestieDB.
- [ ] Der gewählte Build ist der neueste von `wowf`, auch wenn eine Beta höher ist
- [ ] Der Lauf endet ohne Fehler, `luajit tools/loadcheck.lua each` ist grün
- [ ] Anzahl der Einträge je Datenart vorher und nachher steht hier

Depends on: ImprovedForever/plans/hearthpad-fork.md S-199

### S-378 Sync-Skript: Plausibilitätsprüfung
Ein Lauf, bei dem eine Quelle unvollständig ist, darf nicht wie ein gutes Ergebnis aussehen.
- [ ] Schrumpft eine Datenart um mehr als 5 %, endet das Skript mit Fehler und nennt Datenart, alte und neue Zahl
- [ ] Der Bericht nennt je Datenart neue, geänderte und entfernte Einträge

Depends on: S-377

### S-379 GitHub Action
Wöchentlich und per Hand startbar. Baut die Daten aus wago.tools, prüft sie und öffnet oder aktualisiert einen einzigen PR gegen den Hauptstand. Kommt erst im eigenen Repo: Zeitgesteuerte Actions laufen nur vom Standard-Branch, und der ist im Fork der Stand von MarkG.
- [ ] Ohne Änderung entsteht kein PR
- [ ] Mit Änderung steht der Bericht aus S-378 im PR
- [ ] Schlägt eine Prüfung der fertigen Daten fehl, entsteht der PR als Entwurf mit der Fehlermeldung
- [ ] Bricht schon das Erzeugen ab, wird der Lauf rot und es entsteht kein PR

Depends on: S-376, S-378, S-380, ImprovedForever/plans/hearthpad-fork.md S-209

### S-380 Actions dürfen PRs öffnen
In den Einstellungen des neuen Repos unter Actions, General: „Allow GitHub Actions to create and approve pull requests“ einschalten.

Depends on: ImprovedForever/plans/hearthpad-fork.md S-208
Kind: human

### S-401 Dieselbe Action im Repo des Daten-Addons
Baut die Daten aus cMaNGOS neu, mit derselben Prüfung und demselben Verhalten wie S-379. Das Repo braucht die Einstellung aus S-380 ebenfalls.

Depends on: S-379, ImprovedForever/plans/hearthpad-fork.md S-201
