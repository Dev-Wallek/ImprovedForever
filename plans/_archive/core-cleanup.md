# Kern: doppelte Lesewege und liegengelassene Frames

Ziel: Tasche und Platz eines Knopfs liest eine Funktion im Kern; die Tasten-Legende baut keine Frames mehr nach, die liegen bleiben.

### S-330 `IF.BagSlot` im Kern
Tasche und Platz eines Knopfs liest der Code an sechs Stellen, jede anders (`ImprovedForever/Navigator.lua:74` mit pcall und Zahlprüfung, `Input.lua:168`, `ImprovedForever_Junk/Junk.lua:461`, `ImprovedForever/Bags.lua:67`, `ImprovedForever_Wiki/Wiki.lua:917`, `ImprovedForever_Auction/Auction.lua:1343`; Zeilen können gewandert sein). Eine gemeinsame `IF.BagSlot(f)` im Kern aus Navigators `Slot`, alle Stellen darauf umgestellt; ein nil-Bag hat schon die AH-Preise an Händler-Waren verschluckt.
- [x] Check: kein eigener Lesecode für Tasche/Platz außerhalb von `IF.BagSlot` (grep)
- [x] Check in `tools/loadcheck.lua`: `IF.BagSlot` gibt für einen Taschenknopf Tasche und Platz, für einen Knopf ohne Tasche nil, auch wenn `GetBagID` fehlt oder Fehler wirft
- [x] Check: `loadcheck each` grün

Depends on: none
Refs: todo.md „Hohe Priorität (Vereinheitlichen)“

### S-331 `IF.InputLegend` merkt sich Hinweise nach Inhalt
`IF.InputLegend` (`Pad.lua`) merkt sich die Tasten-Hinweise je `defs`-Tabelle: ein Fenster, das bei jedem Zeichnen eine neue baut (Bags & Bank), lässt jedes Mal die alten Frames liegen. Nach Inhalt statt nach Tabelle merken oder Frames wiederverwenden; vorher alle Aufrufer prüfen (`review-2026-12-07.md` #6).
- [x] Check in `tools/loadcheck.lua`: zehnmal mit neuer, inhaltsgleicher `defs`-Tabelle zeichnen erzeugt keine neuen Frames
- [x] Check: jede bestehende Legende zeigt dieselben Einträge wie vorher (bestehende Checks grün)

Depends on: none
Refs: todo.md „Kleinere“
