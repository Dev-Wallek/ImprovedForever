# Devcontainer für Plan-Läufe

Ziel: `/plan-run` baut und prüft in einem eigenen Container. Was nur auf dem Rechner liegt (Spielordner, SavedVariables), liest die Sitzung draußen vor dem Start.

### S-275 Devcontainer vorbereiten
Zurückgestellt (19.12.).
Heute gibt es keinen (`~/.config/claude-devcontainer/` hat keinen Eintrag für diesen Ordner). Das Image von `claude-devcontainer` hat kein luajit, der Prüfbefehl `luajit tools/loadcheck.lua each` läuft dort nicht. `wow_addons` zeigt aus dem Projekt hinaus und ist im Container leer. Aufteilung: draußen liest die Sitzung, was ein Schritt aus dem Spielordner braucht (SavedVariables, installierte Addons), und legt Auszüge in den Run-Ordner; drinnen laufen Code, Tests und Commits.
- [ ] luajit und python3 im Container (über die Definition dieses Projekts, etwa Paketinstallation beim Erstellen, oder in der Paketliste von `claude-devcontainer`; Weg mit dem Nutzer wählen)
- [ ] `luajit tools/loadcheck.lua each` und `python3 tools/tests_to_lua.py` laufen im Container grün
- [ ] Ein Schritt, der SavedVariables braucht, liest sie im Container aus dem Run-Ordner statt aus `wow_addons`
- [ ] Ein Probelauf `/plan-run` mit einem kleinen Schritt endet im Container mit Commit

Depends on: none
