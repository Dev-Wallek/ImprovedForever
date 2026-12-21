# Debug-Daten ohne `/reload` aus dem Spiel lesen

Ziel: Logs und Sonden kommen ohne `/reload` auf die Platte. Das Test-Addon zeichnet sie als Muster aus Kästchen und macht selbst einen Screenshot, ein Skript liest das Bild.

## Entschieden

- Nur in `ForeverTestPad`, nie im ausgelieferten Addon, und nur eingeschaltet, solange wir etwas suchen.
- Screenshots, die das Spiel selbst speichert, statt eines Programms, das das Fenster mitliest: Blizzards Endnutzer-Vertrag (1.C, „Data Mining“) verbietet nicht genehmigte Programme, die Informationen der Plattform sammeln oder lesen. Ganz ausgeräumt ist die Frage damit nicht, das Risiko aber kleiner. Nichts schickt Eingaben ins Spiel.
- Am PC; das Deck nur, falls dessen Auflösung reicht.
- Neuer Code braucht weiterhin ein `/reload`.

## Schritte

### S-190 Neue Datei ohne `/reload` laden?
Prüft, ob ein Addon mit `LoadOnDemand` beim Laden per `C_AddOns.LoadAddOn` den aktuellen Stand seiner Lua-Datei liest oder den vom Spielstart. Nur ein kleiner Versuch, die Idee ist nett, aber nicht wichtig.
- [ ] Datei nach dem Login geändert, dann geladen: alter oder neuer Inhalt, zweimal geprüft
- [ ] Ergebnis steht hier; bei „alter Inhalt“ ist das Nachladen verworfen

Depends on: none
Kind: spike
