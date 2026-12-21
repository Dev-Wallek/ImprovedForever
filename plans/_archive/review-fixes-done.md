# Erledigt aus `review-fixes.md`

### S-59 `NpcDialog.lua:1314`: zweiter Knopf wird nie ausgeblendet

`ipairs({ rawget(..), rawget(..) })` endet beim ersten `nil`: ohne `DialogPlayButton` wird `ContributeButton` nie ausgeblendet. Außerdem entsteht je Frame eine Tabelle, weil `FadeSubtitle(true)` in jedem Tick läuft. Lösung: feste Schlüsselliste, `rawget` in der Schleife.

- [x] `ContributeButton` wird auch ohne `DialogPlayButton` ausgeblendet
- [x] Kein Tabellenaufbau je Frame
- [x] Eine Prüfung in `tools/loadcheck.lua` schlägt ohne die Änderung fehl

Depends on: none

### S-62 Sonde im Addons-Modul entfernen

`/if addons dump`, die `skipped`-Weitergabe und `addonsLog` (`ImprovedForever_Addons/Commands.lua:228-256`, `Module.lua:11`) sind eine Sonde, die mit ausgeliefert und nie geleert wird; `Commands.lua:119-121` schreibt einen gelisteten Eintrag als "skipped". `Page.lua:5` nennt im Kommentar "(D-10)", eine Plan-Nummer ohne Bedeutung im Code.

- [x] Sonde und Log sind entfernt, `addonsLog` wird geleert
- [x] Der Kommentar steht für sich

Depends on: S-29 (die Sonde hilft noch bei den Vorlagen)

### S-63 Lücken in `tools/loadcheck.lua`

`:912` prüft `IN.Settings() == s`, was mit und ohne Cache gilt. Kein Fall für `GB.ClearCooldown` und keiner für die Ziel-Markierung (der Fall "party cards" feuert nur das Ereignis). `C_AddOnProfiler` (`:915`) wird nicht zurückgesetzt.

- [x] Der Settings-Fall schlägt ohne den Cache fehl
- [x] Je ein Fall für `GB.ClearCooldown` und die Ziel-Markierung, der ohne den Code fehlschlägt
- [x] Der Profiler-Stub wird nach seinem Fall zurückgesetzt

Depends on: none
