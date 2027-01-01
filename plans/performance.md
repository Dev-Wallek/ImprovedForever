# Performance im ganzen Repo

Ziel: keine Ruckler beim Schließen von Fenstern und weniger Dauerlast auf dem Steam Deck. Grundlage ist ein Review des ganzen Codes durch zwei Reviewer; alle Kosten sind aus dem Code geschätzt, nichts ist gemessen. Deshalb kommt die Messung zuerst, und die Reihenfolge danach richtet sich nach ihr.

## Wahrscheinliche Ursache der Ruckler beim Fenster-Schließen

Beide Reviewer nennen unabhängig dieselbe Stelle im Kern: Bei jedem Öffnen und Schließen eines Fensters werden alle Tastenbelegungen neu gesetzt. Das bricht im Kampf früh ab, was zur Beobachtung passt (Ruckler nur außerhalb des Kampfs). `/if perf` misst bisher nur Immersion und zeigt das nicht.

## Schritte

### S-40 Messung im Kern

`/if perf` misst auch den Kern: Dauer von `B.FocusChanged` (`ImprovedForever/Binds.lua:379-409`) samt `touch.Apply`, `O.Apply`, `ApplyRingBindings`, `ApplyWheelKeys`; Anzahl `UPDATE_BINDINGS` und `CVAR_UPDATE` (mit Namen) je Fenster-Schließen. Ergebnis wie bisher nach `perfLog`.

- [x] `/if perf` schreibt je Fokuswechsel Dauer und Zähler nach `perfLog` (im Kern, `ImprovedForever/Perf.lua`, Branch `perf/core-profiling`)
- [ ] Der Nutzer misst Öffnen und Schließen von Spielfenstern, Rucksack und eigenen Fenstern; die Zahlen stehen in diesem Plan
  Messung vom 01.01.2027 (Steam Deck, 30 s): „focus changed“ 0,8 ms/s, langsamster 2,23 ms. Teuerste Handler: Namensplaketten 43,7 ms/s (22,7 Aufrufe/s, langsamster 7,15 ms), Pad-Leiste 11,5, QuestPeek 8,1, Auction.Deals 3,5. Langsamster Einzelaufruf: „target auras“ 12,04 ms. Frames über 5 ms: Immersion 232, Auction 8, Map 1. Spitzen seit dem Start: Auction 9103 ms, Wiki 1170, Kern 381, Map 364, Immersion 269.
- [ ] Geklärt: Pad-Stil "Shapes" an? Feuert das Spiel selbst `CVAR_UPDATE` beim Schließen? Welche Fenster ruckeln?
- [ ] Vor der Messung (aus dem Plan-Review): die Neuaufbauten, die `CVAR_UPDATE` auslöst, auch zeitmessen (`IF.Run` um `Touchpad.lua:646`, `Override.lua:348`, `MyWheels.lua:373`, `Ring.lua:1585`); den Pad-Stil (`IF.PadStyle()`) als Kopfzeile in `perfLog`; im Log markieren, welche CVar-Namen wir selbst setzen (Touchpad-Cursor, Stick-CVar des Rings)
- [x] Schwelle (unterschritten, S-41 ruht weiter): ist der langsamste „focus changed“ über 16 ms (ein Frame bei 60 fps), kommt S-41 aus `_archive/performance-ruhend.md` zurück; sonst sucht die Zeitleiste den Verursacher

Depends on: none
Kind: spike
