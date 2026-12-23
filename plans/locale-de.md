# ImprovedForever auf Deutsch

ImprovedForever zeigt seine Texte auf Deutsch, wenn das Spiel deutsch ist (`GetLocale()` = `deDE`), mit einem Schalter zum Überschreiben. Erst nach `feedback-nov.md` und `bindings-overhaul.md`.

Stand: es gibt kein Sprachsystem, `GetLocale` wählt nur Schriften und Spieltexte (`ConfigKit.lua`, `WhatsNew.lua`, `Wheel.lua`, `Scene.lua`, `HeaderSlot.lua`, Journals `Questie.lua`). Rund 1100 feste englische Texte, dazu viele zusammengesetzte; berührt jede Datei, daher vorher mit MarkG klären (eigener PR, sonst Merge-Konflikte).

### S-127 Umfang und Weg festlegen
Decided (19.12.): MarkG wird nicht gefragt (Abtrennung als Hearthpad Forever). Alles wird übersetzt, als eigener letzter Schritt nach allen anderen Plänen: Englisch bleibt der Text im Code, Deutsch kommt über `IF.L` bei deutschem Spiel.
Entscheiden: alles oder zuerst Einstellungen und Tooltips; Tabelle `IF.L` im Kern mit englischem Rückfall; wo das Spiel eigene Texte hat (`CLOSE`, `BACK` …) diese nehmen; Absprache mit MarkG.
- [ ] Umfang, Weg und Absprache im Plan, folgende Schritte geschrieben
Depends on: none
Kind: decision

### S-344 Rad: Werte der Verbrauchsgüter auf Deutsch
`ParseStat` in `ImprovedForever_Wheel/RingContent.lua` liest die Werte (HP, Mana, Energie, Wut, Buffs) aus dem englischen „Use:“-Text eines Items; im deutschen Spiel bleibt der Platz leer. Zuerst die deutschen Texte aus Forevers Daten sammeln, dann entscheiden: deutsche Muster neben den englischen, oder die Werte je Item aus Forevers Daten statt aus dem Text.
- [ ] Deutsche „Benutzen:“-Texte der Tränke, Speisen, Getränke, Elixiere und Schriftrollen aus Forevers Daten gesammelt
- [ ] Check (`tools/loadcheck.lua`): je ein deutscher Text dieser Arten gibt dieselben Werte wie der englische
- [ ] Im Spiel: Trank und Elixier zeigen im Rad ihre Werte

Depends on: none
