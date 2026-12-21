# Panel und Einstellungsfenster: neues Aussehen

Ziel: beide sehen aus wie ein Teil von Forevers eigener Oberfläche. Das Panel passt vor allem zu Immersion und funktioniert auch ohne.

## Entschieden

- Das zentrale Einstellungsfenster behält seine Bedienung und bekommt ein neues Aussehen.
- So nah an Blizzard wie möglich: Vorlagen, Farben und Schriften des Spiels statt eigener Grafiken.
- Immer erst mehrere Varianten als Artefakt, dann Code.
- Panel: mit und ohne Immersion gleich (19.12.).
- Einstellungsfenster: so einheitlich mit Forevers Optionsfenster wie möglich; wo etwas dagegenspricht, ein deutlicher Gegenvorschlag, der für alle ähnlichen Fälle gilt (19.12.).

## Schritte

### S-237 Was das Spiel mitbringt
Sammelt aus Forevers UI-Quellcode die Vorlagen, Atlanten, Farben und Schriften für Fenster, Listen, Reiter, Schalter und Leisten, dazu was unser Code heute davon nutzt und was er selbst zeichnet.
- [x] Liste mit Name, Fundstelle und Verwendung im Spiel
- [x] Liste der eigenen Grafiken, die dadurch entfallen können, mit Größe

Depends on: none
Ergebnis: `outcomes/S-237.md`, bestätigt 2026-12-18
Kind: research

### S-238 Varianten Panel
Mehrere Varianten mit und ohne Immersion, auf den Bildschirmgrößen von PC und Steam Deck. Dabei auch, welche Anzeigen hineingehören und wo das Panel sitzt.
Decided (19.12.): Stil A, Lederstreifen mit goldener Zierlinie über die volle Breite, Symbol je Anzeige, Rauten als Trenner, mehr Abstand links und rechts jeder Anzeige; mit und ohne Immersion gleich. Rand an beiden Enden (2 × Schriftgröße), Fortschritt links, Geld und Haltbarkeit rechts. Anzeigen: Erfahrung, Quest-Erfahrung zum Abgeben (ob sie zur nächsten Stufe reicht), Zeit bis zur nächsten Stufe aus der Erfahrung pro Stunde der Sitzung, die niedrigste Waffenfertigkeit der getragenen Waffen unter ihrem Höchstwert, Geld, Haltbarkeit. Taschenplatz, Post, Munition, Ruhestein, Reparaturkosten, Gold pro Stunde und Uhr kommen nicht hinein. Keine weiteren Extras (reichere Tooltips, Warnpulsieren, Ausblenden im Kampf, Sitzungszeile, Stufen-Hervorhebung).
- [x] Der Nutzer hat eine Variante für beide Fälle gewählt
- [x] Die Anzeigen sind entschieden

Depends on: S-237
Kind: decision

### S-239 Panel umbauen
Stil und Anzeigen nach S-238, im Artefakt „Hearthpad: Varianten 19.12.“ Seite S-238.
- [x] Check: Quest-Erfahrung zum Abgeben summiert nur fertige Quests; Zeit bis zur Stufe fehlt ohne gewonnene Erfahrung; Waffenfertigkeit verschwindet auf Höchstwert
- [ ] Im Spiel auf PC und Steam Deck: nichts unter dem Rand, nichts überlappt

Depends on: S-238

### S-240 Varianten Einstellungsfenster
Decided (19.12.): eigenes Fenster, aufgebaut wie Forevers Optionsfenster (920 × 724): Module als Köpfe in der Liste links statt Reiter rechts, Suchfeld, Hilfe als Tooltip neben der Zeile, Tastenfelder wie in Forevers Tastenbelegung, Defaults je Seite. Gegenvorschläge bestätigt: zentriert wie Forever (die Regel zur Platzierung in `ImprovedForever/CLAUDE.md` ändert S-241 mit), LB/RB springt zum nächsten Modul, Zurücksetzen je Feld (X) bleibt, nur Close ohne Apply, eigene Legende im Stil von Forevers Legende.
- [x] Der Nutzer hat eine Variante gewählt

Depends on: S-237
Kind: decision

### S-241 Einstellungsfenster umbauen
Aufbau nach S-240 (Artefakt „Hearthpad: Varianten 19.12.“, Seite S-240): 920 × 724, zentriert wie Forevers Optionsfenster, Module als Köpfe in der Liste links mit ihren Kategorien darunter (die Modulreiter rechts fallen weg), Kategorie-Titel mit Trenner und „Defaults“, flache Zeilen mit Hover-Hintergrund, Hilfe als Tooltip neben der fokussierten Zeile statt Text darunter, Tastenfelder wie in Forevers Tastenbelegung, unten nur „Close“, eigene Legende im Stil von Forevers Legende. Spielvorlagen, -farben und -schriften aus `outcomes/S-237.md`, Farben über Forevers Farbkonstanten zur Laufzeit. Die Bedienung bleibt: LB/RB springt zum nächsten Modul, X setzt ein Feld zurück. Die Platzierungsregel in `ImprovedForever/CLAUDE.md` („This includes the Improved Forever config window“) wird auf „zentriert“ geändert. Löst dabei, soweit noch vorhanden, den Hänger aus S-149 und S-150 (`feedback-nov-2.md`).
- [x] Check in `tools/loadcheck.lua`: Fenster 920 × 724 und mittig; die Liste hat je Modul einen Kopf mit seinen Kategorien; LB/RB springt zum Kopf des nächsten Moduls; die fokussierte Zeile zeigt ihre Hilfe im Tooltip; X setzt nur dieses Feld zurück; kein Modulreiter, kein „Apply“
- [x] Längste Kategorie und längster Modulname: nichts ragt über den Rahmen (Check der Höhen)

Depends on: S-240

Decided (20.12.): zurückgenommen (e03a83d, mit S-304): sah aus wie Forevers Optionsfenster, bediente sich aber wie Auktionshaus und altes Fenster; Einheitlichkeit geht vor. Das Fenster ist wieder das alte (Modulreiter, angedockt). Die gemeinsame Bildschirmtastatur `UI.TypeInto` bleibt.

### S-304 Suchfeld im Einstellungsfenster
Decided (20.12.): entfällt mit S-241, die Einstellungen bekommen keine Suche.
Suchfeld über der Liste wie in Forevers Optionsfenster: filtert die Zeilen aller Module nach Name und Hilfe, ein Treffer zeigt sein Modul und seine Kategorie.
- [x] Check: ein Suchwort findet Zeilen aus zwei Modulen; leeres Feld zeigt wieder die Liste
- [ ] Pad: das Feld ist mit dem Steuerkreuz erreichbar, A öffnet die Bildschirmtastatur bzw. Eingabe

Depends on: S-241
