# ImprovedForever auf Deutsch

ImprovedForever zeigt seine Texte auf Deutsch, wenn das Spiel deutsch ist (`GetLocale()` = `deDE`), mit einem Schalter zum Überschreiben. Erst nach `feedback-nov.md` und `bindings-overhaul.md`.

Stand: es gibt kein Sprachsystem, `GetLocale` wählt nur Schriften und Spieltexte (`ConfigKit.lua`, `WhatsNew.lua`, `Wheel.lua`, `Scene.lua`, `HeaderSlot.lua`, Journals `Questie.lua`). Rund 1100 feste englische Texte, dazu viele zusammengesetzte; berührt jede Datei, daher vorher mit MarkG klären (eigener PR, sonst Merge-Konflikte).

### S-127 Umfang und Weg festlegen
Decided (19.12.): MarkG wird nicht gefragt (Abtrennung als Hearthpad Forever). Alles wird übersetzt, als eigener letzter Schritt nach allen anderen Plänen: Englisch bleibt der Text im Code, Deutsch kommt über `IF.L` bei deutschem Spiel.
Entscheiden: alles oder zuerst Einstellungen und Tooltips; Tabelle `IF.L` im Kern mit englischem Rückfall; wo das Spiel eigene Texte hat (`CLOSE`, `BACK` …) diese nehmen; Absprache mit MarkG.
- [ ] Umfang, Weg und Absprache im Plan, folgende Schritte geschrieben
Depends on: none
Kind: decision
