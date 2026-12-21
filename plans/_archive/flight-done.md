# Erledigt aus `flight.md`

### S-314 Flugkarte von Forever und Koordinaten
Klären aus Forevers UI-Quellcode (GitHub `Ketho/wow-ui-source-forever`) und den installierten Addons: welches Fenster die Flugkarte ist (TaxiFrame oder FlightMapFrame), wie Flugpunkte auf ihr liegen (`TaxiNodePosition`, Kartenrahmen), ob eigene Texturen darüber ohne Taint gehen (nur eigene Frames, nichts am Spielfenster gesetzt), und wie eine Zonenkoordinate aus `WorldData` (Abgabe-NPC: Zone, x, y) auf diese Karte umgerechnet wird (`C_Map.GetWorldPosFromMapPos`, Kontinentkarte). Ergebnis: Rechenweg mit einem Beispiel (ein NPC, seine Kartenposition), Grenzen (Instanzen, andere Kontinente).
- [ ] Check: Rechenweg schriftlich, mit einem durchgerechneten NPC
- [ ] Check: Weg zum Zeichnen ohne Taint benannt (Quelle zitiert)

Ergebnis: `outcomes/S-314.md`, bestätigt 2026-12-21
Kind: research
Depends on: none
