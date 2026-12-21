# Erledigt aus `auction-rebuild.md`

### S-210 Käufe aufnehmen
Der Nutzer kauft mit eingeschalteter Aufnahme (`/if ahprobe`, wenn möglich über den Live-Streifen aus `debug-live.md`): je fünf Käufe Ausrüstung und Ware, einzeln und schnell hintereinander, dazu einmal „Getting ready…“ abgewartet.
- [x] Je Kauf im Log: Druck, gesendet, Antwort, und welche Anfrage davor die letzte war
- [x] Die häufigste Ursache von „Getting ready…“ ist mit Zahlen belegt oder widerlegt

Befund (15.12., 12 Käufe, 51 Drücke):
- 21 der 51 Drücke wurden mit „not in yet“ abgewiesen, alle bei Ware, 20 davon direkt nach einem Kauf: danach lädt erst die ganze Liste neu (`BY.Query(true)`, `D.afterBrowse`), dann das Item. Nach einer bestätigten Ware ist das Item erst nach 1,5 bis 3,0 s wieder kaufbar.
- Ausrüstung ist nach einem Gebot nach 0,7 bis 0,8 s wieder bereit, weil dort die eigene Aktualisierung des Spiels genügt.
- Das Halten kostet je Kauf weitere 1,2 bis 1,3 s; kurze Klicks verpuffen ohne Meldung.
- Eine fremde Anfrage, die das Gebot verdrängt, kam nicht vor. Die Vermutung aus dem Code ist hier nicht bestätigt; den größten Gewinn bringt S-214.
- Höchstens 75 Suchen in 60 s, keine verworfen.
- Der Server antwortet im Median nach 0,14 s und nimmt die nächste Nachricht erst rund 0,5 s später; zwischen zwei Nachrichten lagen fast immer mindestens 0,6 s. Ein einzelner Kauf ist also schnell, wenn die Leitung frei ist.
- Die Leitung war beim Druck oft belegt, weil die Live-Suche läuft: die Preisanfrage wartete dann 0,16 bis 0,87 s. Eine Ware braucht zudem zwei Nachrichten, Preisanfrage und Bestätigung.

Depends on: none
Kind: spike

### S-211 Native Aktualisierung und Gebot dazwischen
Prüft im Spiel, was `C_AuctionHouse.RefreshItemSearchResults` und `RefreshCommoditySearchResults` tun (Blizzards Fenster nutzt sie) und wann ein Gebot während einer laufenden Aktualisierung angenommen wird.
- [x] Kommt nach `Refresh…` ein vollständiges Ergebnis, wie schnell, und bleibt das Item die letzte Suche?
- [x] Zählt `Refresh…` gegen das Limit? Gemessen über 35 s im vollen Takt, verworfene Anfragen gezählt
- [x] Gebote, während eine Antwort aussteht (zwei gemessen): wie viele gehen durch?
- [x] Gebote auf mehrere Auktionen so schnell wie möglich (zwei gemessen): wie viele gehen durch, in welchem Abstand?
- [x] Ware: Preis schon beim Drücken von R2 oder beim Wählen der Menge angefragt, dann A: wie lange gilt die Anfrage, wie schnell geht die Bestätigung raus, und übersteht sie eine Suche dazwischen?

Gemessen mit `/tp probe buy` (ForeverTestPad), 15.12.2026, Ware 8067 und Ausrüstung 1418:

- Aktualisieren: vollständiges Ergebnis nach im Mittel 0,13 s (Ware) und 0,11 s (Ausrüstung), jedes zehnte erst nach rund 0,6 s, höchstens 0,9 s. Danach 0,53 s Sperre. Nicht schneller als eine normale Suche, dieselbe Sperre, nichts verworfen. Voller Takt: eine Suche alle 0,63 s.
- Direkt nach dem Senden leert der Client die Liste. Beide Gebote in dieser Lücke verschwanden ohne Meldung und ohne Kauf.
- In der Sperre nach der Antwort wartet ein Gebot in der Schlange und geht beim Freiwerden raus. Ein zweites wirft das erste raus: von zwei schnellen Geboten kaufte nur das letzte. Höchstens ein Gebot je rund 0,6 s.
- Ware: eine Preisanfrage gilt 30 s und übersteht eine Suche dazwischen. Bestätigen bei vorab gefragtem Preis: gekauft nach 0,27 s. Ohne Vorab-Preis: 0,83 s (0,20 s Preis, dann Sperre und Kauf).

Depends on: S-210
Kind: spike

### S-212 Auf einem Item hat nur dieses Item Vorrang
Solange der Fokus auf einem Item liegt, sendet der Hintergrund nur dessen Aktualisierung. Haussuche, Angebotsprüfung, Vorladen, eigene Auktionen und Listen-Suche warten, bis der Fokus weitergeht. Die Regel steht an einer Stelle (`A.Quiet()` in `Auction.lua`), nicht bei jedem Sender.
- [x] Check in `tools/loadcheck.lua`: mit Fokus verlässt nur die Item-Aktualisierung die Warteschlange, ohne Fokus laufen die anderen weiter
- [x] Check: mit der Maus über eine Zeile der Kaufen-Liste wählt nichts aus; ein Klick öffnet das Item; in „Below vendor price“ kauft erst ein Klick auf die schon gewählte Zeile

Decided: Vorrang hat ein Item erst, wenn es in der Item-Ansicht geöffnet ist (Pad: A, Maus: Klick auf die Zeile, also auch `BY.detailFocus`), nicht schon, wenn der Cursor in der Liste darauf steht; dort laufen Haussuche und Angebotsprüfung weiter. Das Auswählen beim Überfahren mit der Maus entfällt (`OnEnter` der Listenzeilen in `AuctionBuyClassic.lua`), der Tooltip bleibt. Damit kein Klick etwas kauft, das noch nicht zu sehen war, öffnet in „Below vendor price“ der erste Klick auf eine Zeile nur die Ansicht, ein Klick auf die gewählte Zeile kauft wie bisher. B und ein Klick auf eine andere Zeile geben den Vorrang ab beziehungsweise weiter. Verkaufen-Tab: unverändert.

Depends on: S-211

### S-213 Ein Druck wird nie abgewiesen
Die Live-Suche läuft immer weiter, auch mit gehaltenem R2, denn so wartet der Nutzer auf ein Schnäppchen. Nur wenn eine Antwort etwas Neues zeigt (neues oder günstigeres Angebot), wartet die nächste Suche rund eine Sekunde: die Leitung gehört dann dem Druck. Nach der Antwort sperrt der Server noch etwa 0,5 s, ein Druck darin geht beim Freiwerden als Erster raus. Bei einer Ware fragt R2 oder die Mengenwahl den Preis vorab, die Anfrage gilt 30 s. Ein zu früher Druck wird gemerkt und geht als Erster raus. Ist der Preis unter 500 ms vor dem Druck gestiegen oder nennt der Server einen höheren, fragt das Fenster aus „Entschieden“ nach, statt abzubrechen. Bei Ausrüstung darf kein Gebot raus, solange eine Antwort aussteht, es ginge verloren (S-211): der Druck wartet auf die Antwort und geht beim Loslassen raus, und nie liegt mehr als ein Gebot in der Schlange. Eine Ware bleibt währenddessen kaufbar.
- [x] Check: Druck während einer ausstehenden Antwort führt nach ihr zum Gebot auf die gezeigte Auktion, nie auf eine andere und nie teurer
- [x] Check mit gestellter Uhr: Preissprung 400 ms vor dem Druck fragt nach, 600 ms davor kauft
- [x] Check: A losgelassen, bevor die Antwort da ist: das Gebot geht beim Loslassen von R2 raus, nur für dieselbe Auktion zum selben Preis und höchstens 1 s nach dem Druck; danach oder bei anderem Preis wird nichts gesendet

Decided: `PlaceBid` braucht einen echten Tastendruck (Hardware-Ereignis), eine Ware nur für die Preisanfrage, nicht für die Bestätigung. Ein losgelassener Druck auf Ausrüstung bleibt deshalb höchstens 1 s gemerkt und nutzt das Loslassen von R2 als nächstes Ereignis. Mit der Maus gibt es kein zweites Ereignis: dort sagt die Ansicht, dass ein weiterer Klick nötig ist. Die Rückfrage beim Preissprung nutzt das vorhandene Fenster `IF.AuctionConfirm` (A ja, B nein) mit altem und neuem Preis, keine neue Oberfläche.

Depends on: S-212

### S-214 Nach dem Kauf sofort der nächste
Die gekaufte Auktion verschwindet gleich aus der Liste, danach aktualisiert sich nur das Item. Die ganze Liste lädt erst neu, wenn der Fokus das Item verlässt.
- [x] Check: nach einem Kauf geht keine Listen-Suche raus, solange das Item im Fokus ist
- [x] Check: nach einem Kauf ist die gekaufte Auktion sofort aus der Liste und der nächste Druck gilt der nächsten gleichen Auktion, nie einer teureren

Depends on: S-213

### S-215 Suchlimit einhalten
Ein Zähler über die letzten 60 Sekunden hält Reserve für Suchen des Nutzers und bremst nur den Hintergrund.
- [x] Check mit gestellter Uhr: nie mehr als 100 in 60 s, eine Suche des Nutzers wartet nie auf den Hintergrund

Depends on: S-212

### S-261 Ein Kaufweg bis zum Höchstpreis
Händlerpreis, Schnäppchen-Grenze und „Max buy-in“ geben denselben Kaufweg vor (`AuctionDetail.lua`); die Sonderfälle für den Händlerpreis entfallen dort.
- [x] Check: gekauft wird nur bis zum Höchstpreis, höchstens die Menge und das Geld; jede Grenze einmal als die engste
- [x] Check: nennt der Server einen Stückpreis über der Grenze, wird nichts gekauft und nicht gefragt

Depends on: S-214

### S-262 Schnäppchen als eine Liste
Breite Zeilen mit günstigen Stücken, Gewinn und Kaufknopf, darüber die Menge je Druck; keine Artikelansicht daneben. Der Klick auf eine Zeile kauft, auch in „Bargains“.
- [x] Check: Zeile und Knopf nennen genau die Stücke und die Summe, die der Druck kauft
- [ ] Im Spiel: Ränder, Maus und Pad in beiden Listen (Tests 230, 233)

Depends on: S-261

### S-263 Haussuche ohne Ende
In beiden Listen beginnt die Haussuche nach dem letzten Teil neu; die Zeile unter der Maus oder Auswahl geht vor.
- [x] Check: nach dem letzten Teil geht der erste wieder raus, eine Zeile unter der Maus davor; außerhalb der beiden Listen keine

Depends on: S-262

### S-264 Merkliste: Daten und Runde
Artikel mit an/aus und „Max buy-in“, gespeichert für alle Charaktere; die aktiven werden reihum gesucht, solange der Tab offen ist.
- [x] Check: nur aktive Artikel, reihum, im Suchlimit; zu und ausgeschaltet keine Suche
- [x] Check: die Liste übersteht das Laden

Depends on: S-261

### S-265 Tab „Watchlist“
Tabelle nach Entwurf A; „Watch“ (X) und „Return to list“ (B) in der Artikelansicht des Kaufen-Tabs.
- [x] Check: A schaltet um, links / rechts ändert den Höchstpreis, R2 + A kauft, X entfernt; ohne Höchstpreis kauft nichts
- [ ] Im Spiel: Ränder, Maus und Pad (Tests 234, 235)

Depends on: S-264

### S-220 Varianten: Kaufen, Filter, Einstellungen und Statistik
Mehrere Varianten als Artefakt für den Kauf ohne Halten (Maus und Pad, Mengenwahl, Absicherung teurer Käufe), das Filtermenü (passt heute nicht ins Fenster und verdeckt seinen „Done“-Knopf), den Tab „Einstellungen“ und die Ansicht „Meine Verkäufe“ im Tab „Auktionen“. Dabei auch die offenen Punkte aus `auction-pad-map.md` (Y doppelt belegt, Grund für den Kauf mit einem Tipp).

Depends on: none
Kind: decision

### S-257 Kaufen mit Knopfreihe
Item-Ansicht nach Kaufen A: oben „alle zum günstigsten Preis“, darunter 1, 5, 10, 20 und eigene Menge, jeder Knopf mit Gesamtpreis. Ausrüstung: „Buy 1 of n“, der Knopf bleibt stehen. Am Pad kauft R2 halten + A, das Steuerkreuz wählt den Knopf; die dritte Kategorie-Ebene verlässt R2.
- [x] Check: der Gesamtpreis jedes Knopfs stimmt über mehrere Preisstufen; nicht genug da oder nicht genug Geld sperrt den Knopf
- [x] Check: A ohne R2 kauft nie
- [ ] Im Spiel: mit Maus und Pad je ein Kauf über „alle“, 5 und eigene Menge (Tests 181, 182, 184)

Depends on: S-220

### S-258 Verkaufen mit Knöpfen, Abbrechen ohne Halten
Verkaufen A: Preis (unterbieten, gleich, üblich, eigener), Menge und Dauer als Knöpfe; R2 + A stellt ein. Eigene Auktionen: R2 + A bricht ab, mit der Maus kommt die Rückfrage.
- [x] Check: A ohne R2 stellt nie ein und bricht nie ab
- [ ] Im Spiel: ein Item mit Maus und eins mit Pad einstellen und wieder abbrechen

Depends on: S-257

### S-259 Filter als Leiste
Filter B: die Leiste ersetzt links die Kategorien, L3 oder „Filters“ klappt sie auf und zu, die Liste folgt sofort. Über der Liste zeigt eine Zeile die aktiven Filter, nur zur Anzeige; ohne aktiven Filter fehlt sie.
- [x] Check: die Leiste passt mit allen Einträgen ins Fenster
- [ ] Im Spiel: jeder Filter mit Maus und Pad an und aus, die Liste folgt, nichts bleibt offen stehen

Depends on: S-220

### S-221 Tab „Einstellungen“
Alle Einstellungen des Moduls ins Auktionsfenster, im zentralen Fenster Schalter und Verweis. Ist das Auktionsfenster ausgeschaltet, stehen sie im zentralen Fenster, sonst wären sie nicht erreichbar.
- [x] Check: jede Einstellung steht in genau einer Gruppe, zentral nur Schalter und Verweis
- [ ] Im Spiel: Test 227

Depends on: S-220

### S-222 Ansicht „Meine Verkäufe“
Verkauft, abgelaufen, abgebrochen, Einnahmen und verlorene Einstellgebühren für 7 Tage, 30 Tage und insgesamt (eigene Verkäufe werden nie gelöscht) und je Item, dazu der Verlauf. Quelle sind die eigenen Auktionen, die das Modul je Tag zählt (`AuctionOwn.lua`, `A.Sales`), nicht das Geldbuch im Kern: das gibt es noch nicht. Die Einstellgebühr ist nur bei Auktionen bekannt, die in derselben Sitzung eingestellt und im Auktionen-Tab gesehen wurden.
- [x] Check: verkauft, abgelaufen, abgebrochen, Einnahmen und Gebühren je Tag stimmen
- [ ] Im Spiel: Test 228

Depends on: S-220

### S-268 Unterbieten lässt die Masse der billigsten Angebote nicht weg
`A.Market` streicht Einheiten unter Median minus 3 MAD (MAD mindestens 5 %), solange sie zusammen unter 20 % aller Einheiten liegen. Bei engen Preisen reichen so schon 15 % Abstand: beim Deviatfisch fielen 309 Stück zu 3 s (2 Angebote) weg, „Undercut“ schlug 3 s 38 vor, also über dem billigsten Angebot. `A.Suggest` nutzt diesen Schnitt für „Undercut“ und „Match“.
Decided: weit unter dem Rest heißt mindestens 30 % unter dem Median (MAD mindestens 10 %); die Grenze von 20 % der Einheiten bleibt, weil eine Grenze von 5 % kleine Listen mit zwei Ködern nicht mehr erkennt. Gilt für „Undercut“, „Match“ und „now“ gleich.
- [x] Check: der Fall Deviatfisch (162 × 3 s, 147 × 3 s 1 k, 36 × 3 s 39 k, 81 × 3 s 40 k …) schlägt unter 3 s vor
- [x] Check: ein einzelner Köder zu einem Zehntel des Preises bleibt weggelassen
- [ ] Im Spiel (Test 255): Unterbieten liegt beim Deviatfisch unter dem billigsten Angebot

Depends on: none

### S-269 Ansicht „Meine Käufe“
Gegenstück zu „Meine Verkäufe“ (S-222): gekauft, ausgegeben, Durchschnittspreis je Item und je Tag, 7 Tage, 30 Tage und insgesamt, mit Verlauf und Balken. Heute merkt sich das Modul gekaufte Auktionen nur für die laufende Sitzung (`bought` in `Auction.lua`); zu klären: eigene Zählung je Tag oder das Geldbuch aus `finances-diary-damage.md`.
Decided (19.12., Empfehlung im Plan-Run übernommen): eigene Zählung der Käufe je Tag und Item wie bei den Verkäufen, später auf das Geldbuch umstellen.
Decided (19.12.): Variante B als eine Liste „My trades“ statt „My sales“: Filter „All · Sold · Bought“ oben, Y wechselt ihn (in der Verkäufe-Ansicht frei), die Kopfzeile folgt dem Filter (All: eingenommen, ausgegeben, Saldo). Die Ansicht aus S-222 wird umgebaut, keine zweite. Look: Boards „Chosen“ (S269F1, S269F2) im Artefakt, bestätigt 19.12.
- [x] Varianten als Artefakt, der Nutzer hat gewählt
- [ ] Check: Käufe je Tag und Item stimmen, auch über `/reload`

Depends on: S-222

### S-270 Alter der Preise, wo gerade aktualisiert wird
Ein Hinweis wie „Preise höchstens 1 s alt“ (heute nur in der Merkliste) überall dort, wo gerade wirklich aktualisiert wird: am fokussierten Artikel, in der Runde der Merkliste, in einer Liste nur während die Haussuche sie erneuert. Wo nichts aktualisiert wird, steht keiner, oder das Alter des letzten Scans.
Decided (19.12.): Variante A, ein Abzeichen „live · ≤ 1 s“ nur während die Ansicht erneuert wird, sonst „scan 14 min ago“.
Plan-Run 19.12.: gebaut (91aa1d3, ddd2df6) und wegen eines Befunds in S-273 zurückgenommen (2b37b9a, 34ce7a1); der Befund ist behoben (09de147). Neu bauen auf dem Stand von `test/all`, die alten Commits als Vorlage.
- [x] Varianten als Artefakt, der Nutzer hat gewählt
- [x] Check: der Hinweis erscheint nur, solange die Ansicht wirklich erneuert wird
Umgesetzt (1ae7f8c, d347eb3). Im Spiel: Test 268.

Depends on: none

### S-271 Angebote auf einen Blick
Der Bereich unter dem Preisgraphen („Lowest · usually“ und die Zeile „731 × 3 · 852 × 4 · …“) wird sichtbar: je Preisstufe ein Balken mit der Menge, billigste oben, die eigenen markiert, „üblich“ als Linie; Kauf- und Verkaufen-Ansicht gleich.
Decided (19.12.): Variante A, waagrechte Balken je Preisstufe, billigste oben, „üblich“ als gestrichelte Linie.
Plan-Run 19.12.: gebaut (3d62265) und mit S-270 zurückgenommen (4e66a82). Neu bauen auf dem Stand von `test/all`; die Balken ersetzen im Verkaufen die Angebotszeile im Infoblock, den sich jetzt die Tempo-Zeile aus S-273 teilt: Höhe aus dem Inhalt, mit zehn Stufen und der längsten Tempo-Zeile prüfen.
Plan-Run 19.12. (2): wieder gebaut (9234063) und zurückgenommen (d211e66): im Verkaufen (linke Spalte 534 px, Graph mindestens 80 px) passen bei einzeiliger Tempo-Zeile nur 2 Stufen, bei der längsten keine; zehn brauchen 151 px.
Decided (19.12.): Variante A der Seite „S-271 Platz im Verkaufen“: im Verkaufen steht der Graph schmal links (rund ein Drittel der Breite), die zehn Stufen rechts daneben in der Höhe der Stufen (Zeilen 13 px, die Zeile „üblich“ darunter), kein Mindestmaß von 80 px unter dem Graphen mehr. Kaufen bleibt wie in 9234063 (Balken unter dem Graphen). Vorlage: 9234063. Check: zehn Stufen und die längste Tempo-Zeile (drei Zeilen umbrochen) passen in die linke Spalte (534 px), nichts überdeckt sich.
- [x] Varianten als Artefakt, der Nutzer hat gewählt
- [x] Check: zehn Preisstufen passen in den Bereich, nichts ragt über den Rand
Umgesetzt (3fd5817, f87d098, c35b6af). Damit es im längsten Fall passt: im Verkaufen fallen bei Balken die erste Infozeile und die Angebotszeile weg (die Balken zeigen „Lowest“ und „usual“), Abzeichen und „(checking...)“ stehen in der letzten Balkenzeile, „N with bids only“ nur noch ohne Angebote. Im Spiel: Test 270.

Depends on: none

### S-272 Schnäppchen von fallenden Preisen unterscheiden
Ein Preis unter dem üblichen ist oft kein Schnäppchen, sondern ein fallender Markt. Zu prüfen, mit den gespeicherten Scans: Trend der letzten Tage (fällt „üblich“ schon?), wie lange das Angebot schon liegt (bleibt es lange liegen, ist es keins), wie viele Stück zu dem Preis angeboten sind (sehr viele: das ist der Markt). Ergebnis: eine Regel mit Schwellen und an den Daten gezählt, wie viele heutige Schnäppchen sie streicht.
- [x] Regel und Zahlen stehen hier
- [x] Check: ein fallender Preis mit großer Menge ist kein Schnäppchen, ein einzelnes billiges Angebot bei stabilem Preis schon

Depends on: none
Ergebnis: `outcomes/S-272.md`, bestätigt 2026-12-18
Kind: research

### S-284 Schnäppchen-Regel umsetzen
Die Regel aus `outcomes/S-272.md`: Referenz ist min(üblich, now, now von heute); in `Bargain` ein zweites `A.Market(list)`.
Decided (18.12.): „üblich“ zählt Scantage statt Kalendertage. `bargainCut` bleibt vorerst; nach der Umsetzung neu zählen, ob es noch etwas streicht.
- [x] Check: Item 264054 (fallend, alle Stück billig) ist kein Schnäppchen, Item 248709 (wenige billig bei stabilem Preis) bleibt eins
- [x] Check: ein Item mit 3 Scantagen über mehr als 3 Kalendertage hat ein „üblich“
- [x] Zählung mit und ohne `bargainCut` steht hier

Zählung (18.12., Hausabbild H, `bargainShare` 50): neue Regel 114 Items / 999 Angebote, mit `bargainCut` 90 und 0 gleich; alter Stand 303 / 12.468 (Cut 90) und 313 / 12.236 (Cut 0). Die 37 aus S-272 sind anders gezählt und nicht vergleichbar.

Depends on: S-272

### S-287 `bargainCut` streichen
Mit der Regel aus S-284 ändert `bargainCut` nichts mehr (114 Items / 999 Angebote bei 90 und bei 0). Einstellung, Editor-Eintrag und Code fallen weg.
- [x] Kein Verweis mehr auf `bargainCut`; alte SavedVariables laden ohne Fehler
- [x] `luajit tools/loadcheck.lua each` grün

Depends on: S-284

### S-288 Fallender Preis: Schnäppchen nur als Ausreißer
Decided (18.12., Nutzer): Ein stetig fallender Preis ist kein Schnäppchen, außer der aktuelle Preis ist auch gemessen am üblichen Fall ein Ausreißer. Heute rutscht er durch, wenn ein Item nur wenige Angebote hat (2 oder weniger, oder unter 10 Stück): dann fällt „now von heute“ als Referenz weg (S-284). Vorschlag: aus den Tagespreisen den Trend fortschreiben und nur, was deutlich darunter liegt, gilt.
- [x] Check: Preis fällt über Tage gleichmäßig, das billigste Angebot liegt auf der Linie: kein Schnäppchen, auch bei wenigen Angeboten
- [x] Check: Preis fällt, ein Angebot liegt weit unter der fortgeschriebenen Linie: Schnäppchen
- [x] Check: stabiler Preis, ein einzelnes billiges Ausrüstungsteil: weiterhin Schnäppchen
Decided (18.12., Nutzer: sauber arbeiten): robuste Linie. Steigung als Median aller Paare (Theil-Sen) über die Scantage, fortgeschrieben nur bis zum letzten Tag mit Preis; ein Angebot ist ein Schnäppchen, wenn es um `bargainShare` unter der Linie liegt. Kommt die Referenz aus der Linie, nennt das Abzeichen „trend“ statt „usual“. Checks auch für: Tiefstwert nur am letzten Tag (Linie bleibt oben), flach mit Rauschen (keine Linie), leicht fallend stabil, `BargainLimit` im Trendfall.
Zweiter Versuch (Theil-Sen, d9b0ceb bis 00ad5b7, Revert 8086e4a) zurückgenommen: bei 3 oder 4 Tagen zieht ein einzelner Tiefstwert am letzten Tag die Linie mit; bei wenigen Angeboten steht das Angebot selbst schon als heutiger Preis in der Historie (300, 300, 100 ergibt Linie 100). Ab 5 Tagen hält die Regel.
Decided (18.12., Option b): die Linie nur aus Scantagen vor heute, erst ab 5 solchen Tagen; ein Preis gilt erst als fallend, wenn außerdem der Median der letzten zwei Tage unter dem der ersten Tage liegt. Darunter zählen nur „üblich“ und „now“. Checks zusätzlich: 3 und 4 Tage mit einem Tiefstwert am Ende ergeben keine Linie; 300, 300, 290, 300, 100 ergibt keine Linie und „usual“; das Angebot selbst als heutiger Preis in der Historie ändert die Linie nicht. Kein Test wird gelöscht oder gelockert.
Umgesetzt (1b67b08, f999368, 39d390a): Theil-Sen in log. Raum, die ersten und letzten zwei Fit-Tage als Vergleich; fallend erst, wenn beide letzten Tage unter dem Median der ersten zwei liegen (ein einzelner Tiefstwert gestern bleibt „usual“, eigener Check). Im Spiel: Test 259.
Versuch am 18.12. zurückgenommen (Commits 7be94e0 bis 9092f3a, Revert f582694): die Linie aus kleinsten Quadraten folgt einem einzelnen Tiefstwert am letzten Tag (Tage 300, 300, 290, 300, 100 ergeben Linie 124 statt 300) und rauschenden flachen Preisen; das Abzeichen „usual“ rechnete dann gegen die Linie, Diagramm und Detail gegen den Median.

Depends on: S-284

### S-286 Liegedauer je Angebot aufzeichnen
Für die Schnäppchen-Regel: wie lange ein Angebot schon liegt. Heute ist nur ein Abbild gespeichert. Ab jetzt je Angebot speichern, seit wann es zu sehen ist; in die Regel erst, wenn genug Daten da sind.
- [x] Check: ein Angebot, das über zwei Scans bleibt, behält seinen ersten Zeitpunkt; ein neues bekommt den des Scans
- [x] Speicherbedarf bei einem vollen Haus gemessen und hier notiert: höchstens 1,85 MB (+38 % auf 4,87 MB Abbild) bei 370.305 Auktionen; neue Angebote tragen kein Feld, daher in der Praxis weniger. Alter in Minuten als 6. Feld, nur über Scans bis 24 h Abstand.

Depends on: S-272

### S-273 „Sells fast“ überarbeiten
Heute (`A.SaleText`): verkauft je Tag geteilt durch angeboten; ab 1 „sells fast“ (an einem Tag geht weg, was angeboten ist), ab 0,25 „sells steadily“, darunter „sells slowly“, erst nach 2 Stunden beobachteter Scans. Das sagt nicht, wie schnell ein eigenes Angebot weggeht. Vorschlag: Zahl statt Wort („≈ 40 am Tag, eins zum billigsten Preis in ≈ 2 h“), dazu wie viele Stunden beobachtet sind.
Decided (19.12.): Mix aus A und C: im Kaufen die Zahlenzeile („≈ 40 sold a day · one at the lowest price in ≈ 2 h“, „watched 6 h“), im Verkaufen dazu die Dauer bis zum eigenen Verkauf beim gewählten Preis.
- [x] Varianten als Artefakt, der Nutzer hat gewählt
- [x] Check: die Angabe folgt aus Verkäufen und Angebot und fehlt bei zu wenig Daten

Depends on: S-272

### S-279 Aufgaben auffindbar machen
Heute: mit dem Pad in der Rezeptliste des Berufsfensters RT halten und A drücken (der Hinweis erscheint nur dann in der Legende), mit der Maus ein Knopf „Add Task“ unter dem Berufsfenster. Der Nutzer findet beides nicht. Die Aufgaben bleiben (Entscheidung 18.12.).
Decided (19.12.): Variante A, ein sichtbarer Knopf „+ Add Task“ am Rezept, die Legende nennt R2 + A immer.
- [x] Varianten als Artefakt (wo und wie „Aufgabe anlegen“ zu sehen ist), der Nutzer hat gewählt
- [ ] Check: im Berufsfenster ist der Weg zur Aufgabe ohne Vorwissen zu sehen, mit Pad und mit Maus

Depends on: none
