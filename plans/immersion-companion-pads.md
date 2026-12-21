# Immersion: Begleiter-Pads

Mit ImprovedForever_Immersion fehlen die Begleiter-Pads (LB+LT und RB+RT) auf dem Bildschirm, die Forevers Controller-Leiste ohne Immersion zeigt. Die Tasten funktionieren weiter, an der alten Stelle. Ziel ist ein Pull Request an `markgravity/ImprovedForever`, der sie im Stil von Immersion anzeigt.

Die Pläne liegen nur auf `test/all` und landen nie im PR.

Stand aus dem Code: Immersion kennt keine Begleiter- oder Pet-Rahmen. `Watch` blendet jeden Teil aus `NativeParts` (`GamepadBar.lua:1301-1307`) per Alpha-Animation aus (`GamepadBar.lua:1823`, `Focus.lua:72`), und Alpha wirkt auf Kind-Rahmen. Die Begleiter-Pads sind also vermutlich Kinder eines dieser Teile, am ehesten `LeftClassAction`/`RightClassAction` (L1+L2/R1+R2, Vorlage `GamepadClassActionButtonTemplate`, daneben `GamepadPetActionFlyoutButtonTemplate` in `tpl.lua:1481-1495`). Sie liegen außerhalb der Mausabdeckung (`NativeBars`, `GamepadBar.lua:1310-1313`) und nehmen deshalb an der alten Stelle Klicks an. Forevers eigener Quellcode liegt nicht auf diesem Rechner.

Die installierten sechs Ordner entsprechen dem Klon (`diff -rq`: nur Packaging-Dateien wie `LICENSE`, `README.md`, `CHANGELOG.md` weichen ab; TOC-Versionen gleich, Immersion 0.13.0).

### S-4 Begleiter-Pads anzeigen

- [x] Ausblenden von `holder` entfernt; stattdessen Spiel-Menü bei 0 und unser Abbild über der Klassen-Kachel (Code, S-3)
- [x] LB+LT-Kachel zeigt das Porträt des Begleiters (Code, S-3)
- [x] Befund Test 3: unser Abbild erscheint und geht (auch im Kampf), aber Forevers Menü blitzt einmal an seiner Stelle auf, weil der Watcher erst 0,05 s später ausblendete. Jetzt blendet ein `HookScript("OnShow")` am Menü im selben Bild aus und zeigt unser Abbild sofort (Code)
- [x] Befund Test 3: RB+RT öffnet Forevers zweites Menü `GamepadPetSpellFlyout` (Zauber des Begleiters, nur Jäger/Hexenmeister mit mehreren Zaubern, `Camelot/PetSpellFlyout.lua`, an `PageUnit.RightClassAction`) noch groß unten links. Jetzt gleich behandelt: jedes der beiden Menüs hat ein eigenes Abbild über seiner Kachel (Code)
- [x] Im Spiel: kein Aufblitzen unten links beim Öffnen von LB+LT und RB+RT
- [ ] Im Spiel: RB+RT (Jäger/Hexenmeister mit 2+ Begleiter-Zaubern) öffnet unser Abbild über der RB+RT-Kachel, Loslassen wirkt den Zauber; offen: Autocast-Leuchten (`AutoCastOverlay`) wird nicht kopiert
- [x] Im Spiel: LB+LT mit Begleiter öffnet unser Abbild über der LB+LT-Kachel, Forevers Menü unten ist unsichtbar, Immersions Leiste bleibt sichtbar
- [x] Im Spiel: der rechte Stick lässt Pfeil und Hervorhebung in unserem Abbild mitlaufen, Loslassen löst den Befehl aus, Checked-Zustand (z. B. Passiv/Verteidigen) stimmt
- [ ] Im Spiel: Lage und Größe der Icons passen zu den Slots (Skalierung über `GetEffectiveScale` der Texturen; falls der Client keine hat, die des Elternrahmens)
- [x] Im Spiel: LB+LT-Kachel zeigt das Porträt, wechselt mit dem Begleiter
- [ ] Mit allen drei `padStyle`-Werten und mit `padSame` gleich
- [ ] Der Bearbeitungsmodus und ausgeschaltete Controller-UI unverändert (dort ist `padShown` falsch, das Spiel-Menü wird wieder sichtbar)
- [ ] Ein Kampf ohne `ADDON_ACTION_BLOCKED`, Taint-Prüfung dreimal wie in `CLAUDE.md`
- [x] Der Kopfkommentar von `GamepadBar.lua` nennt das Verhalten
- [x] `luajit -bl`, Globals-Abgleich und `luajit tools/loadcheck.lua each` laufen sauber (Hauptchunk von `GamepadBar.lua` steht an Luas Grenze von 200 Locals, daher der `do`-Block)

Depends on: S-3

### S-6 Begleiter-Pads im Aussehen von Immersion

Nur optisch: unser Abbild der Begleiter-Menüs (LB+LT, RB+RT) bekommt Rahmen, Slots und Hervorhebung im Stil von Immersions Leiste statt Forevers Look. Verhalten, Lage und Tasten bleiben. Erst nach dem Test von S-4 besprechen, wie genau es aussehen soll.

Depends on: S-4
Kind: decision
