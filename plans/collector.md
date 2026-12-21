# Sammler und Börsen-Webseite

Ziel: ein kleiner Dienst holt stündlich die Auktionsdaten über die Blizzard-API, schätzt Verkäufe und zeigt sie auf einer Webseite, die beim Handeln hilft. Er erzeugt auch die Preisdaten für das Addon.

## Entschieden

- Eigenes Repo neben den Addons. Go, SQLite, Webseite eingebettet, ein Container. Erst dieser PC, später der Heimserver. Nur im Heimnetz, nur für den Nutzer, auch am Handy bedienbar.
- Regelwerk Normal, drei Häuser (Allianz, Horde, Blackwater).
- Marktdaten höchstens 30 Tage, danach gelöscht, auch berechnete Werte. Keine Monatswerte darüber hinaus, weil das nicht zweifelsfrei erlaubt ist.
- Zugangsdaten nur in einer `.env`, die der Nutzer ausfüllt; nie in Git, nie im Chat.
- **Verkauf, sicher:** die Menge einer laufenden Auktion sinkt. **Wahrscheinlich:** verschwunden mit noch deutlicher Restzeit, Preis im Bereich der billigsten 5 %, und kein neues Angebot gleicher Menge, egal zu welchem Preis; jedes neue Angebot hebt höchstens einen Verkauf auf. Alles andere zählt nicht. Beide Zahlen stehen getrennt.
- Drei Graphen je Item: Preis (gefordert und verkauft), neu eingestellt, verkauft (sicher und wahrscheinlich).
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
- [ ] Die drei Häuser von Normal (111, 114, 117) liefern Daten; Größe, Dauer und Zeitabstand der Aktualisierung notiert
- [ ] Bleibt die Auktionsnummer über mehrere Abrufe gleich, und sinkt die Menge bei Teilkäufen?
- [ ] Anteil der Items ohne Namen in der API, und woher der Name sonst kommt
- [ ] Gibt es den Endpunkt für NPC-Aussehen in Forever?

Depends on: S-243
Kind: spike

### S-245 Speicherform messen
Vorschlag: eine Zeile je Auktion mit „zuerst gesehen“, „zuletzt gesehen“ und Mengenänderungen statt einer Kopie je Stunde, dazu Tageswerte je Item und Haus. Gemessen mit echten Abrufen von mindestens 24 Stunden.
- [ ] Größe nach 24 Stunden, hochgerechnet auf 30 Tage
- [ ] Dauer der Abfrage für eine Item-Seite und die Übersicht

Depends on: S-244
Kind: spike

## Phase 2: Sammeln

### S-246 Abruf und Speicher
Holt, sobald neue Daten da sind, und löscht alles über 30 Tage. Ein ausgefallener Abruf hinterlässt eine erkennbare Lücke statt falscher Verkäufe.

Depends on: S-245

### S-247 Verkäufe erkennen
Die Regel von oben, mit Tests für jede Ausnahme: abgelaufen, neu eingestellt, Teilkauf, Lücke im Abruf.

Depends on: S-246

### S-248 Mit eigenen Auktionen eichen
Vergleicht die Schätzung mit dem wahren Ausgang der eigenen Auktionen aus dem Geldbuch und zeigt die Quote falscher Treffer.

Depends on: S-247, ImprovedForever/plans/finances-diary-damage.md S-231

## Phase 3: Webseite

### S-250 Suche, Item-Seite, Kategorien, Merkliste

Depends on: S-247, S-249

### S-251 Signale günstig, knapp, Überangebot, Hausunterschied
Schwellen sind einstellbar. Startwerte: üblicher Preis als gewichteter Schnitt über 14 Tage, dazu ein Mindestabsatz pro Tag.

Depends on: S-250

### S-252 Signal „Herstellung lohnt“
Rezepte aus den Daten des Addons. Berufe und Stufen aller Charaktere speichert das Addon schon (`charSkills`), der Sammler liest sie mit; von Hand änderbar. Zeigt, welcher Charakter es herstellen kann und wem wie viele Stufen fehlen. Vorher klären: ob gespeichert ist, welcher Charakter welches Rezept kennt.

Depends on: S-250

### S-253 Eigener Bestand
Alle Charaktere: Einkaufspreis, heutiger Wert, Gewinn, dazu „verkaufen oder halten“. Aktualisiert sich nach `/reload` und Logout.

Depends on: S-250, ImprovedForever/plans/finances-diary-damage.md S-231

## Phase 4: Ins Spiel und auf den Server

### S-254 Daten-Addon erzeugen
Schreibt je Item und Haus erzielbaren Preis, Absatz pro Tag, Trend und Stand als kleine Lua-Datei, ersetzt sie in einem Zug. Das Spiel liest sie bei Login und `/reload`. Nur für den eigenen Gebrauch: die Datei wird nie veröffentlicht.

Depends on: S-247

### S-255 Trefferquote je Signal
Prüft nach einigen Tagen, ob der erwartete Gewinn erreichbar war. Nur innerhalb der 30 Tage.

Depends on: S-251

### S-256 Umzug auf den Heimserver
Dabei klären, wie Daten-Addon und SavedVariables zwischen Server, PC und Steam Deck wandern.

Depends on: S-254
