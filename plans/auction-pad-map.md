# Auktionsfenster: Belegung von Pad und Maus

Stand `test/all` d3b4a58. Quelle: `BY.Press`, `DetailPress`, `ST.Press`, `OW.Press`, `TT.Press`, die Legenden (`*.Hints`) und `win:SetScript("OnUpdate")` in `ImprovedForever_Auction/`.

## Überall im Fenster

| Taste | Wirkung |
|---|---|
| R-Stick hoch/runter | Tab wechseln (Kaufen, Verkaufen, Auktionen, Tasks) |
| R3 klicken | Tooltip: aus → kurz → Details |
| R3 halten | Wiki des Items im Vordergrund |
| B | zurück; auf oberster Ebene schließt es das AH |
| Bestätigung offen | A bestätigt, B bricht ab (`AuctionConfirm.lua`) |
| Chat-Tastatur offen | alle Tasten gehören der Tastatur |

## Je Seite

| Taste | Kaufen: Liste | Kaufen: Item-Ansicht | Verkaufen | Auktionen | Tasks |
|---|---|---|---|---|---|
| A | Ansicht öffnen; in „Below vendor price“: günstigste kaufen | halten kauft; Tipp kauft bei „Buy with one press“, Mehrfachkauf oder unter Händlerpreis | halten stellt ein | – | wie Item-Ansicht |
| X | Seite neu | Item neu | Seite neu (Taschen, Item) | halten bricht ab; ohne abbrechbare: Seite neu | Item neu |
| Y | Scan / Scan stoppen | Scan / Scan stoppen | nächster Preisvorschlag | Seite neu | – |
| Select | Suche | – | – | – | – |
| D-Pad hoch/runter | Liste | Auktion wählen; Ware: Menge ±5 | Item | Auktion | wie Item-Ansicht |
| D-Pad links/rechts | – | Ware: Menge ±1; Ausrüstung: Anzahl gleicher | Preis | – | wie Item-Ansicht |
| L1 / R1 | Kategorie Ebene 2 | zurück zur Liste, Kategorie Ebene 2 | Laufzeit | – | Ware: Menge ±5 |
| L2 / R2 | Kategorie Ebene 3 | zurück zur Liste, Kategorie Ebene 3 | Abschnitt springen | – | Ware: Menge ±20 |
| L-Stick hoch/runter | Hauptkategorie | Hauptkategorie | – | – | Liste |
| L-Stick links/rechts | – | – | – | – | Spalte (Tasks, Items) |
| L3 | Filter | zurück zur Liste, Filter | – | – | – |

Maus: Zeile klicken wählt (in „Below vendor price“: kauft), über eine Kaufen-Zeile fahren wählt sie, Shift + Klick auf eine Auktion gleichen Preises setzt die Anzahl, unten Knöpfe „Filters“, „Refresh“, „Scan“ (Kaufen), „Refresh“ (Verkaufen, Auktionen), Halte-Box kauft / stellt ein / bricht ab.

## Uneinheitlich

1. Y heißt dreierlei: Scan (Kaufen), Preisvorschlag (Verkaufen), Seite neu (Auktionen). Seit X die Seite aktualisiert, ist Y in Auktionen doppelt.
2. X: in der Liste „Seite neu“, in der Ansicht „Item neu“, in Auktionen gehalten „Abbrechen“. Gleiche Taste, verschiedene Stärke; Abbrechen braucht Halten, daher ungefährlich.
3. A tippen kauft unter drei Bedingungen (Einstellung, Mehrfachkauf, unter Händlerpreis); die Legende sagt jeweils „Buy“ statt „Hold to Buy“, die Regel steht aber nirgends zusammen.
4. Select sucht nur in der Kaufen-Liste; Verkaufen und Auktionen haben keine Suche.
5. L2 / R2 wählen Kategorien bzw. Abschnitte. Projektregel (CLAUDE.md, „L2 / R2“): Fenster, die das Pad nehmen, geben es mit L2 / R2 an das Spielfenster ab (`IF.Focus.Switch`). Das AH-Fenster nutzt `IF.Focus.Switch` nicht; Konflikt zwischen Regel und bestehendem Code, vor dieser Sitzung entstanden.
6. Maus: Überfahren wählt im Kaufen-Tab, nicht im Verkaufen-Tab (dort ginge ein getippter Preis verloren).

## Vorschlag

- 1: In Auktionen Y streichen, X bleibt „Seite neu“.
- 3: In der Item-Ansicht unter dem Halte-Balken eine Zeile, warum ein Tipp reicht („under a vendor's pay“, „one press“, „next of 3“).
- 4: Select in Verkaufen als Suche in den Taschen (Name), wie im Spiel-Taschenfenster; Auktionen: nicht nötig.
- 5: Entscheidung nötig: Kategorien auf L2 / R2 lassen (das AH-Fenster gibt das Pad nie ab, es deckt das Spielfenster ganz) oder auf eine andere Taste legen.
