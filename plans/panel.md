# Info-Leiste: Erfahrung und Geld

Ziel: eine schlanke Leiste wie Titan Panel, nur mit dem, was gebraucht wird, ohne Titan. Neues Modul `ImprovedForever_Panel`. Titan ist „All rights reserved“: nur Ideen, kein Code.

## Entschieden

- Inhalt zum Start: Erfahrung und Geld. Keine Uhr (die Minikarte hat eine), keine Lautstärke.
- Geld zeigt den Stand, per Einstellung dazu den Gewinn dieser Sitzung.
- Ort als Einstellung: Leiste oben oder unten über die volle Breite, Streifen links oder rechts, Block in einer der vier Ecken, unter der Minikarte (an `Minimap` verankert, in ihrer Breite; nur unser Rahmen wird verankert, die Minikarte bleibt unberührt).
- Baukasten: jede Anzeige ist ein Baustein (`{ id, label, events, Text() }`, eine Datei je Baustein, `P.Add(def)`). Ein neuer Baustein berührt den Rest nicht.
- Kein Taint-Weg: kein Spielrahmen wird verschoben oder versteckt, kein Hook auf Spielfenster, keine Fensterlogik des Spiels. Titans Fehler beim Postkasten (wohl TitanPost, das sich in `MailFrame_Show` hängt) hat hier keinen Weg.
- Leistung: jeder Baustein rechnet nur bei seinen Ereignissen neu (`PLAYER_XP_UPDATE`, `PLAYER_LEVEL_UP`, `UPDATE_EXHAUSTION`, `PLAYER_MONEY`), kein Timer, kein `OnUpdate`.

## Schritte

### S-94 Einstellungs-Tab

- [x] Tab „Panel“ mit `IF.SettingsPage`: Ort, je Baustein an/aus und Reihenfolge, Gewinn dieser Sitzung; mit Pad und Maus bedienbar (Optionen > AddOns führt hin wie bei den anderen Modulen)
- [x] README-Zeile, `docs/appboost/features.md`
- [ ] Du verlinkst `ImprovedForever_Panel` in den AddOns-Ordner (die Sandbox schreibt dort nicht)
- [ ] Taint-Log: Postkasten, Händler, Charakterfenster je dreimal öffnen und schließen, Panel an

Depends on: S-92
