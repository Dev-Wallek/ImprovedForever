# Sammler und Börsen-Webseite

Ziel: ein kleiner Dienst holt stündlich die Auktionsdaten über die Blizzard-API, schätzt Verkäufe und zeigt sie auf einer Webseite, die beim Handeln hilft. Er erzeugt auch die Preisdaten für das Addon.

## Entschieden

- Eigenes Repo neben den Addons. Go, SQLite, Webseite eingebettet, ein Container. Erst dieser PC, später der Heimserver. Nur im Heimnetz, nur für den Nutzer, auch am Handy bedienbar.
- Regelwerk Normal, drei Häuser (Allianz, Horde, Blackwater).
- Marktdaten höchstens 30 Tage, danach gelöscht, auch berechnete Werte. Keine Monatswerte darüber hinaus, weil das nicht zweifelsfrei erlaubt ist.
- Zugangsdaten nur in einer `.env`, die der Nutzer ausfüllt; nie in Git, nie im Chat.
- **Verkauf, sicher:** die Menge einer laufenden Auktion sinkt. **Wahrscheinlich:** verschwunden, bevor sie ablaufen konnte (Rechnung in S-247), Preis im Bereich der billigsten 5 %, und kein neues Angebot gleicher Menge, egal zu welchem Preis; jedes neue Angebot hebt höchstens einen Verkauf auf. Alles andere zählt nicht. Beide Zahlen stehen getrennt.
- Zwei Graphen je Item: Preis, dazu Menge (neu eingestellt, sicher und wahrscheinlich verkauft).
- Signale: günstig, knapp, Überangebot, Herstellung lohnt, Hausunterschied. Jedes mit Begründung und erwartetem Gewinn nach Gebühr; Items mit wenig Absatz lösen nie eines aus. Später mit Trefferquote.
- Eigene Geschäfte aller Charaktere aus den SavedVariables, nur lesend.
- Keine Benachrichtigungen.

## Nutzungsbedingungen der API (gelesen am 15.12.2026)

- „You must implement a maximum 30-day TTL (time-to-live) policy for all Data obtained through our APIs.“ Grund laut Text: Spieler dürfen ihre Daten zurückziehen.
- Verkaufen, lizenzieren oder weitergeben ist verboten, ausdrücklich auch für „anonymous, aggregate or derived data“. Ob auch abgeleitete Werte nach 30 Tagen weg müssen, steht nicht ausdrücklich da.
- Höchstens 36.000 Abrufe pro Stunde. Blizzard als Quelle nennen, keine Blizzard-Marke im Namen.

## Phase 1: Klären

### S-244 Zugang testen
Der Nutzer legt die `.env` an und startet ein kleines Testprogramm, das Antworten in einen Ordner schreibt, ohne Zugangsdaten auszugeben.
- [x] Die drei Häuser von Normal (111, 114, 117) liefern Daten; Größe, Dauer und Zeitabstand der Aktualisierung notiert
- [x] Bleibt die Auktionsnummer über mehrere Abrufe gleich, und sinkt die Menge bei Teilkäufen?
- [x] Anteil der Items ohne Namen in der API, und woher der Name sonst kommt
- [x] Gibt es den Endpunkt für NPC-Aussehen in Forever?

Befund (22.12., ein Testprogramm, seit S-246 ersetzt, zwei Stände um 20:02 und 21:03 UTC):
- Alle drei Häuser liefern, zusammen rund 772.000 Auktionen, 74 MB (gepackt 7,7 MB) in etwa 1,6 s. Neue Daten kamen nach 60 Minuten, sie waren beim Abruf 10 bis 20 Minuten alt.
- Die Nummer bleibt gleich: rund 616.600 Auktionen standen in beiden Ständen, keine mit anderem Item, anderer Variante oder anderem Preis. In der Stunde kamen 188.000 dazu, 155.500 verschwanden.
- Bei 1.126 Auktionen sank die Menge (91.000 Stück), bei keiner stieg sie. Das gibt es nur bei Stapelware (`commodities`); in `auctions` hat jede Auktion Menge 1.
- `static-forever-eu` nennt 187 von 300 geprüften Items, `static-classic1x-eu` 95 der übrigen 113. Etwa 6 % bleiben ohne Namen; dafür bleibt das Spiel selbst als Quelle.
- NPC-Aussehen: die drei geprüften NPCs (68, 448, 3057) antworten in `static-forever-eu` mit 404.

Depends on: S-243
Kind: spike

### S-245 Speicherform messen
Prüft die Speicherform mit echten Abrufen von mindestens 24 Stunden. Ziel: höchstens 1 GB für 30 Tage.

Decided (22.12., Nutzer): Auktionen stehen nur einzeln in der Datenbank, solange sie laufen; danach bleiben Summen und ein gepacktes Archiv. Eine Zeile je Auktion über 30 Tage wären rund 4 GB (etwa 2,8 Mio. neue Auktionen am Tag, 48 Byte je Zeile mit Index), alle Rohstände 5,5 GB.

| Teil | Behalten | Erwartet |
|---|---|---|
| Laufende Auktionen, einzeln | bis sie enden | 0,05 GB |
| Stapelware je Stunde, Item und Haus: Preis, neu, verkauft | 30 Tage | 0,06 GB |
| Ausrüstung je Stunde, Variante und Haus | 7 Tage | 0,13 GB |
| Alles je Tag, Variante und Haus | 30 Tage | 0,1 GB |
| Archiv je Stunde: neue und verschwundene Auktionen, Mengenänderungen | 30 Tage | 0,2 bis 0,4 GB |

Eine Variante ist die Item-Nummer mit ihren `bonus_lists`. Die Byte je Zeile sind gemessen, die Mengen aus einem Stand hochgerechnet.
- [x] Größe jedes Teils nach 24 Stunden, hochgerechnet auf 30 Tage, zusammen höchstens 1 GB
- [x] Dauer der Abfrage für eine Item-Seite und die Übersicht
- [ ] Beeinflussen `context` und `modifiers` den Preis? Wenn nicht, werden sie nicht gespeichert
- [ ] Stimmen die Laufzeiten aus S-247? Bei stündlichen Ständen steht eine Auktion, die mit `MEDIUM` auftaucht, in höchstens 2 Ständen, mit `LONG` in höchstens 8, mit `VERY_LONG` in höchstens 24

Decided (24.12., Nutzer): höchstens 1 GB Arbeitsspeicher und 1 GB Daten; Verlauf aller Items je Stunde über 30 Tage, Archiv 7 Tage.

Befund (24.12., ein echter Tag 29-mal wiederholt): 424 MB, davon Archiv 242, Stundenwerte 134, Bewegungen je Preis 14, laufende Auktionen 5. Arbeitsspeicher 0,17 GB, beim Abruf kurz 0,33 GB. Übersicht 0,09 s, Item-Seite unter 0,01 s, Auswertung aller Häuser nach neuen Daten 2,4 s. Die Stundenwerte liegen gepackt in einer Zeile je Tag und Item statt in einer je Stunde.

Depends on: S-244
Kind: spike

## Phase 2: Sammeln

### S-246 Abruf und Speicher
Holt, sobald neue Daten da sind, und löscht alles über 30 Tage. Ein ausgefallener Abruf hinterlässt eine erkennbare Lücke statt falscher Verkäufe. Speichert in der Form von S-245: laufende Auktionen, Summen je Stunde, Archiv.
- [x] Check: aus dem Archiv entsteht jeder Stand wieder mit denselben Auktionen, Preisen und Mengen
- [x] Check: aus dem Archiv neu berechnete Summen sind gleich den gespeicherten
- [x] Check: Archiv über 8 Tage und alles über 30 Tage sind gelöscht
- [ ] Check: läuft mit der echten API mehrere Tage ohne Lücke

Depends on: S-245

### S-247 Verkäufe erkennen
Die Regel von oben, mit Tests für jede Ausnahme: abgelaufen, neu eingestellt, Teilkauf, Lücke im Abruf.

Decided (22.12., Nutzer): Ob eine verschwundene Auktion abgelaufen sein kann, folgt aus ihrer Laufzeit, nicht aus einer festen Restzeit.
- Laufzeit aus der Restzeit im ersten Stand: `SHORT` oder `MEDIUM` heißt 2 Stunden, `LONG` 8, `VERY_LONG` 24.
- Eingestellt wurde sie zwischen dem Stand davor und dem ersten Stand mit ihr; beide Zeiten plus Laufzeit ergeben das Fenster, in dem sie abläuft.
- Verschwunden heißt: im letzten Stand noch da, im nächsten nicht mehr. Liegt der nächste Stand vor dem Beginn des Fensters, war es kein Ablauf, und Preis und neue Angebote entscheiden; sonst zählt sie nicht. Bis 5 Minuten nach dem Beginn gilt noch als davor: die Stände kommen nicht auf die Sekunde stündlich (20:02:54, 21:03:02), sonst fiele jede 2-Stunden-Auktion heraus.
- Fehlt ein Abruf, wird das Fenster von selbst breiter. Fehlen Stände über 6 Stunden, ist die Laufzeit unbekannt.
- Bei unbekannter Laufzeit, auch bei allen Auktionen des allerersten Stands, gilt das Ende der letzten Restzeit: frühester Ablauf ist der letzte Stand plus 2 Stunden bei `LONG`, plus 12 bei `VERY_LONG`; `SHORT` und `MEDIUM` zählen nicht.
- [x] Check je Laufzeit: verschwunden im letzten Stand vor dem Fenster zählt, im Fenster nicht, auch wenn die Stände um einige Sekunden schwanken
- [x] Check: Lücke im Abruf und Auktion aus dem allerersten Stand

Depends on: S-246

### S-248 Mit eigenen Auktionen eichen
Vergleicht die Schätzung mit dem wahren Ausgang der eigenen Auktionen aus dem Geldbuch und zeigt die Quote falscher Treffer.

Depends on: S-247, ImprovedForever/plans/finances-diary-damage.md S-231

## Phase 3: Webseite

### S-345 Übersicht, Item-Seite und Suche mit den Daten aus dem Testlauf
Decided (23.12., Nutzer): Die Oberfläche entsteht vor der Datenbank. Sie liest direkt aus `hearthmarket/data` und läuft nur auf diesem PC. Verkäufe schätzt sie mit der Regel aus S-247 und weist sie als geschätzt aus.
- [x] Übersicht: Items nach Umsatz der letzten 24 Stunden mit Preis, Angebot, neu und verkauft (sicher und wahrscheinlich), umschaltbar zwischen den drei Häusern
- [x] Item-Seite: Preis in allen drei Häusern, die drei Graphen, Link zum Item in der Forever-Datenbank von Wowhead
- [x] Suche nach deutschem und englischem Namen
- [x] Check: auf PC und in Handybreite nichts abgeschnitten, Schrift am Handy mindestens 14 px
- [x] Check: Tests für die Regel aus S-247 an kleinen, nachgebauten Ständen

Depends on: S-244, S-249

### S-346 Verkaufsquote
Zeigt je Item und Haus, wie viel vom neu Eingestellten verkauft wurde: (sicher + wahrscheinlich) geteilt durch neu eingestellt, über dieselben Stunden wie die Übersicht. Sagt, ob sich Einstellen lohnt. Wer abbricht und neu einstellt, drückt die Quote; sie heißt deshalb „geschätzt“.
- [x] Die Item-Seite zeigt die Quote des gewählten Hauses
- [x] Ohne neu Eingestelltes steht ein Strich; mehr als 100 % (Verkauf aus altem Bestand) steht als „über 100 %“
- [x] Check: Test je Fall; bei 390 px nichts abgeschnitten, Schrift mindestens 14 px

Decided: (23.12., Nutzer) Eine Textzeile unter den Preisen der Item-Seite, zusammen mit S-347: „22 % verkauft · Angebot reicht 25 Std.“. Die Übersicht bleibt unverändert.
Decided: Die Textzeile steht auf der Item-Seite direkt unter der Preisleiste (nav.prices) und beginnt mit „Geschätzt 22 % verkauft“, die Prozentzahl auf ganze Prozent gerundet.
Decided: Die Quote ist (Sure + Probable) geteilt durch Listed, summiert über die Stände der letzten 24 Stunden vor dem neuesten Stand (dieselbe Konstante period wie die Übersicht), nur für das gewählte Haus.
Decided: Ohne neu Eingestelltes steht „– verkauft“ ohne das Wort „Geschätzt“; bei mehr als 100 % steht „Geschätzt über 100 % verkauft“.
Decided: Die Schrift der Zeile ist mindestens 14 px groß, und die Zeile bricht auf schmalen Bildschirmen um, statt abgeschnitten zu werden.
Decided: Die Übersicht und die Suche bleiben unverändert.

Depends on: S-345

### S-347 Reichweite
Zeigt, wie lange das Angebot beim jetzigen Absatz reicht: Angebot geteilt durch verkaufte Stück pro Tag. Der Absatz pro Tag wird aus den vorhandenen Stunden hochgerechnet; Grundlage für „knapp“ und „Überangebot“ in S-251.
- [x] Die Item-Seite zeigt sie, unter 2 Tagen in Stunden, sonst in Tagen
- [x] Ohne Verkauf steht ein Strich; bei weniger als 24 Stunden Daten steht dabei, aus wie vielen Stunden sie stammt
- [x] Check: Test je Fall, auch mit einer Lücke in den Ständen

Decided: (23.12., Nutzer) In derselben Textzeile wie S-346, nur auf der Item-Seite.
Decided: Die Reichweite steht in derselben Zeile hinter der Quote, getrennt durch „ · “: „Angebot reicht 25 Std.“, ab 48 Stunden in ganzen Tagen: „Angebot reicht 3 Tage“, unter einer Stunde „Angebot reicht unter 1 Std.“.
Decided: Angebot sind alle Stück des Items im neuesten Stand des gewählten Hauses; Absatz sind Sure + Probable der letzten 24 Stunden vor dem neuesten Stand.
Decided: Der Absatz pro Tag wird mit der Zeit zwischen dem ältesten und dem neuesten Stand hochgerechnet, höchstens 24 Stunden; eine Lücke zwischen zwei Ständen zählt als Zeit mit.
Decided: Ohne Verkauf oder ohne Angebot steht „Angebot reicht –“.
Decided: Liegen weniger als 24 Stunden Daten vor, endet die Zeile mit „ · aus 19 Std. Daten“ (auf ganze Stunden gerundet); ab 24 Stunden fehlt dieser Teil.

Depends on: S-346

### S-348 Preisstufen
Die Item-Seite zeigt für das gewählte Haus, wie viele Stück im neuesten Stand zu welchem Preis angeboten sind, dazu die Kosten, alles bis zu dieser Stufe aufzukaufen. Zeigt, was ein Aufkauf kostet und zu welchem Preis man einsteigt. Angebote ohne Sofortkauf zählen nicht.
- [x] Die günstigsten 10 Stufen mit Preis, Stück und Summe bis hierher; der Rest steht als eine Zeile „darüber“
- [x] Die Zeile „Alles aufkaufen“ nennt Stück und Kosten des ganzen Angebots mit Sofortkauf
- [x] Check: Test mit gleichen Preisen, Angeboten ohne Sofortkauf und mehr als 10 Stufen; Stückzahl aller Stufen gleich dem Angebot mit Sofortkauf
- [x] Check: bei 390 px nichts abgeschnitten, Schrift mindestens 14 px

Decided: (23.12., Nutzer) Ein waagerechter Balken je Stufe, Länge nach Stück, dahinter Stück und Summe bis hierher; darunter eine Zeile mit Stück und Kosten für das ganze Angebot mit Sofortkauf.
Decided: Der Abschnitt „Preisstufen“ steht auf der Item-Seite unter der Textzeile mit Quote und Reichweite und vor den Graphen; ohne Angebot mit Sofortkauf fehlt er.
Decided: Eine Stufe ist ein Stückpreis, aufs Kupfer genau; alle Varianten (Bonuses) eines Items stehen in einer gemeinsamen Liste.
Decided: Die Daten kommen aus den laufenden Auktionen des neuesten Stands im Paket market (Book.live), nicht aus einem neuen Speicher.
Decided: Je Stufe stehen Preis, Balken, Stück und Summe bis hierher; der längste Balken ist die Stufe mit den meisten Stück unter den gezeigten 10, die anderen sind im Verhältnis dazu.
Decided: Bei mehr als 10 Stufen zeigt eine Zeile „darüber“ nur die Stück des Rests, ohne Balken und ohne Summe; bei höchstens 10 Stufen fehlt sie.
Decided: Die letzte Zeile „Alles aufkaufen“ zeigt Stück und Kosten des ganzen Angebots mit Sofortkauf.
Decided: Stückpreise stehen mit money (Gold, Silber, Kupfer), Summen und Kosten mit gold (ab 1 Gold ganzes Gold), also mit den farbigen Münzen.
Decided: Die Balken entstehen auf dem Server mit HTML und CSS, ohne neues JavaScript.
Decided: Bei 320 px und 390 px Breite wird nichts abgeschnitten und nichts überlappt; jede Schrift ist mindestens 14 px groß.

Depends on: S-345

### S-353 Spieldaten: Kategorien, Händlerpreise, Rezepte, deutsche Namen
Die Webseite kennt je Item Klasse, Unterklasse, Platz, Qualität, Stufe und den Händlerpreis (nur wenn Händler es unbegrenzt führen), dazu die Rezepte aller Berufe. Fehlende deutsche Namen kommen aus den Spieltabellen.
- [x] `go run ./cmd/items` schreibt die Listen; Test für je ein bekanntes Item
- [ ] Check: höchstens 1 % der gehandelten Items ohne Kategorie oder deutschen Namen (23.12.: 297 von 7.898, also 3,8 %; auch der neueste Stand der Spieltabellen kennt sie nicht)

Question: Reicht „Item <Nummer>“ unter „Sonstiges“ für diese 297 Items?

Depends on: S-345

### S-354 Häuser als Schalter
Allianz, Horde und Blackwater sind einzeln an und aus; mindestens eines bleibt an.
- [x] Liste: Preis, Änderung, Gewinn und Flip-Rating je Haus in der Farbe des Hauses, der günstigste Preis markiert; Angebot und Absatz addiert
- [x] Item-Seite: eine Karte je Haus, Preisstufen je Haus, im Preisgraph eine Linie je Haus
- [x] Check: Test mit einem, zwei und drei Häusern

Decided: (23.12., Nutzer) Schalter statt Umschalter, Preise aller gewählten Häuser gleichzeitig.

Depends on: S-345

### S-355 Startseite als sortierbare Liste mit Verlauf und Kategorien
Decided: (23.12., Nutzer) Die Startseite ist direkt die große Liste. Jede Spalte sortiert auf- und absteigend, auch nach fallendem Preis. Ohne Auswahl zeigt sie alles.
Decided: Umsatz steht nicht mehr in der Liste, weil viel Umsatz kein Gewinn ist. Dafür zeigt sie Preisänderung, Gewinn je Stück nach Gebühr und Absatz pro Tag.
- [x] Verlauf als kleine Linie je Item, Balken für das Flip-Rating
- [x] Klick auf den Spaltenkopf sortiert, erneuter Klick dreht um; am Handy ein Auswahlfeld
- [x] Kategorie und Unterkategorie, dazu Filter für Qualität, Stufe und Platz
- [x] Mehr als 100 Treffer stehen auf mehreren Seiten
- [x] Bild je Item, vom Browser direkt von Blizzards Server geladen
- [x] Spalte „Verkauft von neuen“ (n / m), sortierbar nach dem Anteil
- [x] Check: Tests für Sortierung und Filter; bei 320, 390 und 1000 px nichts abgeschnitten, Schrift mindestens 14 px

Depends on: S-353, S-354

### S-356 Flip-Rating
Decided: (23.12., Nutzer) 0 bis 100, das geometrische Mittel aus drei Teilen: Gewinn nach Gebühr gegenüber dem günstigsten Preis (voll ab 30 %), Absatz pro Tag (voll ab 20 Stück), Verkaufsquote (voll ab 30 %). Ist ein Teil null, ist es null.
Decided: Üblicher Verkaufspreis ist der Durchschnitt aller geschätzten Verkäufe in den vorhandenen Daten. Gebühr 5 % im Fraktionshaus, 15 % in Blackwater.
Decided: Ausrüstung mit wechselnden Boni bekommt weder Gewinn noch Rating, weil sich ihre Preise nicht vergleichen lassen. Bei gleichem Rating steht der höhere Gewinn pro Tag oben.
- [x] Die Item-Seite zeigt je Haus das Rating und die drei Teile als Balken
- [x] Check: Test je Teil und für den Fall ohne Verkauf
- [ ] Vom Nutzer im Spiel zu prüfen: die Gebühren

Depends on: S-354

### S-357 Neu eingestellt und verkauft in einem Graphen
Decided: (23.12., Nutzer) Ein Graph mit drei Stufen statt zwei Graphen. Eingestellt steht über der Nulllinie, verkauft (sicher, wahrscheinlich) darunter, im selben Maßstab: das Verhältnis ist direkt ablesbar.
- [x] Bei mehreren Häusern stehen die Summen darin
- [x] Check: bei 320 und 390 px nichts abgeschnitten

Depends on: S-354

### S-358 Herstellen
Decided: (23.12., Nutzer) Eigene Seite je Beruf mit Verlauf, sortierbar, zuerst nach Gewinn.
Decided: Material kostet den günstigsten Preis im selben Haus oder beim Händler. Als Verkaufspreis zählt der niedrigere aus üblichem und jetzigem Preis. Gezeigt werden nur Produkte, die schon verkauft wurden und deren Material zu haben ist.
- [x] Balken je Haus: Material, Gebühr und Gewinn; bei Verlust als solcher erkennbar
- [x] Das Material steht mit Menge dabei
- [x] Check: Test für Kosten, Händlerpreis, fehlendes Material und mehrere Stück je Rezept

Depends on: S-353, S-356

### S-359 Vorsichtiger Verkaufspreis und neues Flip-Rating
Decided: (23.12., Nutzer) Der Durchschnitt aller Verkäufe taugt nicht als Verkaufspreis, weil er bei fallendem Preis und nach Events zu hoch liegt. Wichtigstes Ziel: nicht auf Ware sitzen bleiben. Ersetzt Verkaufspreis und Rating aus S-356 und den Verkaufspreis aus S-358.
Decided: Verkaufspreis ist der niedrigere der mittleren Preise von 24 Stunden und 7 Tagen, minus 10 %, und nie höher als das, was nach dem Kauf noch angeboten wird. Beim Herstellen zählt der niedrigere aus ihm und dem jetzigen Preis.
Decided: Höchster Einkaufspreis lässt nach der Gebühr 15 % übrig; unter 7 Tagen Daten rechnet er mit 20 % statt 10 % Abschlag.
Decided: Das Rating ist das geometrische Mittel aus Gewinn in % (voll ab 30 %), Verkaufsquote (voll ab 30 %) und Wartezeit (voll bis 1 Tag). Jeder Einwand halbiert es: Event, Preis fällt oder ist ungewöhnlich hoch, Hauspreise in Bewegung, zu viel Angebot, zu wenige Verkäufe, zu viel günstigeres Angebot davor, Preis schwankt mehr als der Gewinn, unter 1 Silber Gewinn.
Decided: Alle Schwellen sind Startwerte ohne Messung an diesem Spiel; S-255 prüft sie. Die Einstellgebühr fehlt, weil sie unbekannt ist.
- [x] Check: Test je Einwand, für beide Gebühren und für ein einzelnes Stück, das nicht mit sich selbst konkurriert

Depends on: S-356

### S-360 Item-Karte und Prozente
Decided: (23.12., Nutzer) Gewinn auch in Prozent, eigene Sortierung in Markt und Herstellen. Balken, die nur voll oder leer sind, entfallen.
Decided: Je Haus eine Linie mit Kauf, Nullpunkt und Verkauf, der Absatz als 24 Stundenbalken, die Verkaufsquote auf echter Skala bis 100 %, dazu Wartezeit, höchster Einkaufspreis und Einwände.
- [x] Check: Test der Linie bei Gewinn und Verlust; bei 320, 390, 780 und 1280 px nichts abgeschnitten

Depends on: S-359

### S-361 Einkaufsliste
Decided: (23.12., Nutzer) Eigene Seite mit Budget über viele Items, je Haus, ohne Höchstanteil je Item: Hunderte Stück von einem Item sind erlaubt. Begrenzt wird die Menge durch den Absatz: höchstens 25 % eines vorsichtigen Tages, unter 7 Tagen Daten 10 %.
Decided: Statt einer Grenze steht je Item da, was es bringt und was bei 40 % niedrigerem Preis bleibt; steckt über die Hälfte des Einkaufs in einem Item, steht das dabei. Ein Tipp bringt mindestens 1 Silber.
Decided: Nur stapelbare Ware ohne Einwand. Unter 3 Tagen Daten nur beobachten, bis 7 Tage Probekäufe, bis 14 Tage unter Vorbehalt. Günstiges mit Einwand steht mit Grund darunter.
- [x] Check: Test für Budget, Menge und aussortierte Items

Depends on: S-359

### S-362 Warnung bei wenig Verkäufen
Decided: (23.12., Nutzer) Markt, Herstellen, Item-Karte und Einkauf warnen, wenn sich zuletzt wenig, sehr wenig oder nichts verkauft hat. In den Listen steht die Zahl am Gewinn, auf Karte und Einkauf ein ganzer Satz.
Decided: „Zuletzt“ sind 24 Stunden: ein voller Tagesablauf und die längste Laufzeit einer Auktion. Gezählt werden verkaufte Auktionen, nicht Stücke. Stufen: 0 nichts, 1 bis 2 sehr wenig, 3 bis 9 wenig.
Decided: Nichts und sehr wenig halbieren das Rating, sperren den Einkauf und stehen beim Sortieren nach Gewinn hinten; wenig warnt nur. Ab 7 Tagen Daten warnt auch ein Absatz unter einem Viertel des Üblichen.
Decided: Ersetzt aus S-359 den Einwand „zu wenige Verkäufe“; „Kaum Verkäufe zu diesem Preis“ (unter 3 am Tag) deckt Ware ab, die sich nur billiger verkauft. Ersetzt aus S-358 die Regel, nie Verkauftes nicht zu zeigen: es steht mit Warnung hinten.
Decided: Grundlage ist ein Tag Daten: nach 0, 1, 2 und 10 oder mehr Verkäufen in 12 Stunden kam in den nächsten 12 bei 37, 60, 73 und über 90 % der Items ein weiterer. S-255 prüft die Grenzen.
- [x] Check: Test je Stufe, für den Einbruch gegenüber der Vorwoche, für Rating und Einkauf und für die Reihenfolge; bei 320, 390, 780, 1280 und 1600 px nichts abgeschnitten

Depends on: S-359, S-361

### S-250 Merkliste, Anbindung an die Datenbank
Die Seiten lesen aus der Datenbank von S-246 statt aus den Rohständen (gebaut am 24.12. mit S-246); offen ist die Merkliste.

Depends on: S-247, S-345

### S-251 Signale günstig, knapp, Überangebot, Hausunterschied
Schwellen sind einstellbar. Startwerte: mittlerer Preis nach S-359, dazu ein Mindestabsatz pro Tag.

Depends on: S-250

### S-252 Eigene Berufe auf der Seite Herstellen
Berufe und Stufen aller Charaktere speichert das Addon schon (`charSkills`), der Sammler liest sie mit; von Hand änderbar. Zeigt, welcher Charakter es herstellen kann und wem wie viele Stufen fehlen. Vorher klären: ob gespeichert ist, welcher Charakter welches Rezept kennt.

Depends on: S-250, S-358

### S-253 Eigener Bestand
Alle Charaktere: Einkaufspreis, heutiger Wert, Gewinn, dazu „verkaufen oder halten“. Aktualisiert sich nach `/reload` und Logout.

Depends on: S-250, ImprovedForever/plans/finances-diary-damage.md S-231

### S-349 Beste Verkaufszeit
Mittlerer Preis und Absatz je Wochentag und Stunde auf der Item-Seite, aus den höchstens 30 Tagen der Datenbank. Erst ab 14 Tagen Daten; vorher steht dort, wie viele Tage noch fehlen. Form erst dann entwerfen.

Depends on: S-250

### S-350 Quellen für Händlerpreise und Entzaubern
Sucht je eine Quelle, die für Forever stimmt und für den eigenen Gebrauch nutzbar ist: Verkaufspreis beim Händler (`SellPrice` der Spieltabelle `ItemSparse`, gegen das Spiel geprüft) und Ausbeute beim Entzaubern nach Qualität und Itemstufe.
- [ ] Je Quelle: Abdeckung der angebotenen Items und Stichprobe von 10 Werten gegen das Spiel

Depends on: none
Kind: research

### S-351 Signal „unter Händlerpreis“
Angebote mit Sofortkauf unter dem Preis, den der Händler zahlt, mit Gewinn je Stück und insgesamt. Keine Hausgebühr, weil nicht im Auktionshaus verkauft wird.

Depends on: S-350, S-251

### S-352 Signal „Entzaubern lohnt“
Erwarteter Wert der Materialien nach Hausgebühr (5 % Fraktionshaus, 15 % Blackwater) gegen den Kaufpreis der Ausrüstung; nur Materialien mit genug Absatz.

Depends on: S-350, S-251

## Phase 4: Ins Spiel und auf den Server

### S-254 Daten-Addon erzeugen
Schreibt je Item und Haus erzielbaren Preis, Absatz pro Tag, Trend und Stand als kleine Lua-Datei, ersetzt sie in einem Zug. Das Spiel liest sie bei Login und `/reload`. Nur für den eigenen Gebrauch: die Datei wird nie veröffentlicht.

Dabei klären, wie Daten-Addon und SavedVariables zwischen Server, PC und Steam Deck wandern.

Depends on: S-247

### S-371 Verkäufe und Preise je Version von Ausrüstung
Der Sammler erkennt Verkäufe an der festen Auktionsnummer und trennt dabei Versionen schon nach `bonus_lists`, summiert sie aber je Item; Ausrüstung mit verschiedenen Boni bekommt weder Gewinn noch Rating. Das Daten-Addon braucht Preis und Absatz je Version für Bargains (`auction-rebuild.md` S-372).
Zuerst klären: ob `bonus_lists` in Forever das Suffix enthält und wie es sich dem Suffix im Spiel zuordnen lässt; ohne Zuordnung bleibt es bei S-366.
- [ ] Ergebnis der Klärung steht hier, mit 10 Auktionen gegen das Spiel geprüft
- [ ] Speicherbedarf je Version für 30 Tage steht hier, vor dem Bau gemessen
- [ ] Check: zwei Versionen eines Items ergeben je eigenen Preis und Absatz im Daten-Addon

Depends on: S-254, S-256

### S-255 Trefferquote je Signal
Prüft nach einigen Tagen, ob der erwartete Gewinn erreichbar war. Nur innerhalb der 30 Tage. Gilt auch für die Tipps von S-361: aus den Schnappschüssen nachgerechnet, ohne sie zu speichern, ab 14 Tagen Daten. Danach die Schwellen aus S-359 anpassen.

Depends on: S-251, S-361

### S-256 Umzug auf den Heimserver
Sammler und Oberfläche laufen im Container; sie brauchen das Daten-Addon nicht.

Vorbereitet (24.12.): `hearthmarket/deploy/` mit Anleitung, Dienst und `deploy.sh`, für einen Container mit 512 MB Arbeitsspeicher und 2 GB Platte.

Decided (24.12., Nutzer): Gesammelt wird erst wieder, wenn der Server eingerichtet ist, nicht auf dem PC. Er beginnt mit leerer Datenbank, die ersten 25 Stunden sind gelöscht. Der Umzug kommt vor S-248 bis S-254.

- [ ] Proxmox und Container eingerichtet, der Dienst übersteht einen Neustart
- [ ] Der Server sammelt einen Tag ohne Lücke

Depends on: S-246
