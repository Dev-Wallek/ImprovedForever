# Erledigt aus `loot.md`

### S-308 Speicher und Zählung
Neues Modul mit TOC, Modul-Eintrag und Schalter. Zählt alles Gelootete jeder Qualität mit Herkunft Gegner, Sammeln (Kräuter, Erz, Kürschnern), Angeln, Sonstiges (Truhen u. a.); keine Questbelohnungen, Käufe, Post, Hergestelltes. Dazu gelootete Münzen. Je Tag und Charakter: je Zone und Unterzone Sekunden, Münzen, Items je Herkunft. Zeit läuft nicht im Ruhebereich. Wert je Item: üblicher Auktionspreis nach Gebühr (über `IF.ItemValue`/Auktionsmodul), wenn höher als der Händlerpreis, sonst Händlerpreis; ohne Auktionspreis Händlerpreis, als grob markiert; je Tag eingefroren, sobald bekannt, spätestens nach dem Tag. Runde: Start beim ersten Login des Tages und über `Restart`, nicht bei `/reload`. Tage älter als 90 werden beim Login gelöscht. Lesefunktionen für Fenster und Leiste: Summen je Zeitraum, Herkunft, Charakter (dieser/alle), Orte mit Gold/h, Items eines Ortes.
- [x] Check: ein Kill-Loot, ein Kraut, ein Fisch und eine Truhe landen je unter Gegner, Sammeln, Angeln, Sonstiges am aktuellen Ort; eine Questbelohnung, ein Kauf und Post zählen nicht
- [x] Check: Zeit im Ruhebereich zählt nicht; Gold/h eines Ortes = Wert / Zeit dort
- [x] Check: Wert eines Items mit Auktionspreis über Händlerpreis ist der Auktionspreis nach Gebühr, ohne Auktionspreis der Händlerpreis als grob; ein vergangener Tag ändert sich nicht mehr
- [x] Check: `/reload` behält die Runde, ein neuer Tag beim Login startet sie neu, `Restart` setzt sie auf 0
- [x] Check: ein Tag älter als 90 Tage ist nach dem Login weg
- [x] Check: „alle Charaktere“ summiert die Charaktere desselben Realms

Depends on: none
Refs: todo.md „Modul Beute“ (20.12.)

### S-309 Fenster Loot
Fenster nach Variante A, gleich gebaut wie Finanzen: Chips Herkunft (All, Mobs, Gather, Fishing, Other) und Charakter, Leiste der Runde (Zeit, Wert, Gold/h, aktueller Ort), Summen (Wert, Händler, Münzen, Zeit, Gold/h), Balken je Tag nach Herkunft gestapelt, Liste der Orte (Zeit, Wert, Gold/h); A auf einem Ort zeigt seine Items (Wert 0 zählt, steht nicht unter den wertvollsten). Tasten wie Finanzen: rechts Zeitraum 7/30/90 Tage, Y Herkunft, X dieser/alle Charaktere, Menü mit „Restart run“, B schließt. Maus: Klick, Rad, Tooltips, Schließknopf. Münzen farbig (`IF.ItemValue.Money`), grobe Werte mit „~“. Aktion und Taste zum Öffnen.
- [x] Check: das Fenster zeigt für einen Testtag dieselben Summen wie die Lesefunktionen aus S-308, je Herkunft und Zeitraum
- [x] Check: die längste Ortsliste scrollt im Rahmen, nichts ragt heraus
- [ ] Check: A auf einem Ort zeigt seine Items nach Wert, B zurück; X, Y, rechts schalten wie in Finanzen

Depends on: S-308

### S-310 Feld in der Leiste
Feld „Loot run“ im Modul Panel (`IF.Panel.Add`), Variante a: Wert der Runde · Gold/h in Münzen. Tooltip: Zeit, Wert, Händlerwert, aktueller Ort; Klick öffnet das Fenster (ohne Fenster-Modul nichts), Rechtsklick startet die Runde neu. Ohne Loot-Modul fehlt das Feld.
- [ ] Check: das Feld zeigt Wert und Gold/h der Runde wie die Lesefunktion, und verschwindet ohne Loot-Modul
- [x] Check: Rechtsklick setzt die Runde auf 0

Depends on: S-308
