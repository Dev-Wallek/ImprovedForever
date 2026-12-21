# Später (optional)

Schritte, die vorerst ruhen. Sie kosten nur beim Login, `/reload` und Ausloggen Zeit, nicht im Spiel.

### S-55 Laden bei Bedarf und Größe der gespeicherten Daten

`ImprovedForever_Wiki/WikiItems.lua` (830 KB) lädt beim Login und dient nur der Suche; der Suchindex (`WikiSearch.lua:93`) wird nie freigegeben und belegt danach nur Speicher; die `Book/`-Oberfläche des Journals wird beim Login geparst. Das Journal hält 365 Tage mit bis zu 400 Ereignissen und 4000 Wegpunkten je Tag und Charakter; Auction hält 30 Tage eine Zeichenkette je Item und Tag. Beides liest das Spiel beim Login und `/reload` und schreibt es beim `/reload` und Ausloggen. Ausnahme: `Auction.lua:314` (`FinishScan`) fasst nach einem Scan im Auktionshaus alle Items in einem Frame zusammen, das ist ein Ruckler im Spiel.

- [ ] Entschieden: LoadOnDemand für Wiki-Daten und Journal-Buch, ja oder nein
- [ ] Entschieden: Obergrenzen für Journal und Preisverlauf
- [ ] `FinishScan` ist über mehrere Frames verteilt, falls die Messung es als Spitze zeigt

Depends on: none
Kind: decision

### S-71 Schnäppchen im Auktionsfenster

Eine Ansicht „Deals“ im Buy-Tab von `ImprovedForever_Auction`: alles, was mindestens X % unter seinem üblichen Preis (`A.MarketPrice`) steht, über alle Kategorien, größter Abschlag zuerst, aus den Daten des letzten Vollscans; Kaufen wie gewohnt mit gehaltenem X. Erst nach `auction-skillup-prices.md`.

- [ ] Plan mit dem Nutzer besprochen und ausgeführt
