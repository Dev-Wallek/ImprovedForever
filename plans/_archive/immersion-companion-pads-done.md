# Erledigt aus `immersion-companion-pads.md`

### S-1 Klon statt installierter Ordner

Die installierten Ordner `ImprovedForever`, `ImprovedForever_Auction`, `ImprovedForever_Immersion`, `ImprovedForever_Journal`, `ImprovedForever_QuestTracker` und `ImprovedForever_Wheel` in `/mnt/data/speedo/Games/Faugus/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns` werden durch Symlinks auf diesen Klon ersetzt. `tools/link.sh` verlinkt jedes Modul mit TOC, auch nicht installierte (Camp, Chat, Fishing, Junk, Map, Minimap, Vibration, Wiki); deshalb nur diese sechs von Hand. Jeder Ordner wird erst aus `AddOns` weggeschoben, dann verlinkt (`ln -s` in einen bestehenden Ordner legt den Link nur hinein). Der Link nimmt `ImprovedForever_Immersion/.claude/` mit ins Spiel; das stört nicht.

Vorab (Agent): Arbeitsbranch `fix/immersion-companion-pads` angelegt.

- [x] Du schiebst die sechs Ordner weg, legst die Symlinks an (Befehle stehen im Bericht des Schritts) und startest das Spiel neu
- [x] Im Spiel ist alles wie vorher

Depends on: none
Kind: human

### S-2 Rahmen der Begleiter-Pads

`/if padprobe` hilft hier nicht: `GB.Probe` (`GamepadBar.lua:1261-1296`) liest nur die Aktionsleisten und die acht Knöpfe der aktiven Leiste. Stattdessen: Immersions Pad ausschalten (Einstellung `pad`), mit Begleiter den Mauszeiger auf ein Begleiter-Pad und `/fstack`. Reicht das nicht, schreibt eine einmalige Sonde die Kinder von `GamepadMainActionBarFrame` rekursiv (Name, Eltern, sichtbar, Alpha) nach `IF.db`, wie `CLAUDE.md` unter "Debugging in game" beschreibt.

- [x] Name: `GamepadPetActionFlyout`, Ebene DIALOG, aus `Blizzard_GamepadActionBars/Camelot/PetClassFlyouts.xml:18` (per `/fstack`)
- [x] Mit Immersion-Pad an: `GamepadPetActionFlyout` hat keinen Eltern-Rahmen, ist versteckt (`shown=false`) bei Alpha 1. Die Alpha-Vermutung oben trifft also nicht zu; etwas versteckt ihn oder zeigt ihn nie
- [x] `GamepadPetActionFlyout` ist das Ausklappmenü der Begleiter-Befehle (Kinder `AttackButton`, `FollowButton`, `MoveToButton`, `PassiveButton`, `DefensiveButton`, `AssistButton`, `SelectionArrow`), ohne Anker, solange es zu ist; mit Pad an und aus gleich
- [x] Sichtbarkeit und Anker beim Drücken von LB+LT (und RB+RT): geht mit und ohne Immersion auf, immer bei `CENTER` → `UIParent:BOTTOMLEFT` 928.67,55.40; mit Immersion liegt dort dessen Leiste und verdeckt ihn teilweise

Depends on: S-1
Kind: research

### S-3 Darstellung festlegen

Drei Wege: Rauten wie die übrigen (in allen drei `padStyle`-Varianten); Forevers Pads an neuer Stelle sichtbar lassen; oder, falls sie Kinder der Klassenaktion sind, ein eigenes Ausklapp-Menü an der Klassenaktions-Kachel (`MirrorClass`, `GamepadBar.lua:1357-1361`).

Entscheidung (Agent): Forevers Ausklappmenü bleibt, wo Forever es hinsetzt; solange `GamepadPetActionFlyout:IsShown()`, zeichnet `Watch` Immersions eigenen `holder` per `IF.Focus.Fade` (Alpha-Animation auf unserem Rahmen) bei 0. Gründe: Der Rahmen des Spiels wird nur gelesen, nie verschoben (`SetPoint` auf Spiel-Rahmen taintet laut `CLAUDE.md`, seine Knöpfe sind vermutlich geschützt und im Kampf gesperrt); `holder` hat keine geschützten Kinder (Fänger hängen an `UIParent`), eine Alpha-Animation darauf geht auch im Kampf; eigene Begleiter-Kacheln bräuchten Spiegelung geschützter Knöpfe. Das Menü ist modal (LB+LT/RB+RT), die Leiste wird währenddessen nicht gebraucht. Ausweg, falls das Ganz-Ausblenden stört: nur Kacheln im Bereich des Menüs ausblenden.

Neuer Wunsch: das Menü soll bei Immersions eigener LB+LT- bzw. RB+RT-Kachel aufgehen. Nicht umgesetzt, offen für dich: Dafür müsste `GamepadPetActionFlyout` per `SetPoint` verschoben werden. Das verbietet `CLAUDE.md` (Spiel-Rahmen taintet), und im Kampf, wo Begleiter-Befehle gebraucht werden, ist das Verschieben eines Rahmens mit (vermutlich) geschützten Knöpfen gesperrt; außerhalb des Kampfs verschoben, im Kampf an Forevers Stelle, läge es je nach Lage an zwei Orten. Empfehlung: Ausblenden der Leiste lassen. Alternative auf deinen Wunsch: nur außerhalb des Kampfs bei jedem Öffnen verschieben, mit Taint-Prüfung.

- [x] Du entscheidest: weder noch. Die Leiste soll nicht verschwinden; die Befehle sollen bei Immersions Klassen-Kachel erscheinen

Entscheidung (Auftrag, ersetzt die Ausblendung oben): `GamepadPetActionFlyout` wird per `IF.Focus.Fade` bei 0 gezeichnet (Alpha-Animation, erlaubt), Immersions Leiste bleibt sichtbar. Ein eigener, nicht geschützter Rahmen (`petRing` im `do`-Block in `GamepadBar.lua`, eigener `IN.Watcher` "pet command flyout") kopiert jedes Bild den offenen Zustand: Hintergrund, leere Slots, `SelectionIndicator`, je Befehl Slot, Icon (mit der Maske aus `flyout.style.maskAtlas`), Checked/Highlight und `SelectionArrow`, jeweils Atlas/Textur, Größe, Drehung und Lage relativ zur Mitte des Spiel-Menüs. Er sitzt über der Kachel, von deren Klassenaktion das Menü aufging (`flyout.flyoutButton`; laut Forever-Quelle `Camelot/PetActionFlyout.lua` nur `LeftClassAction`, Jäger und Hexenmeister), mit Abstand für die Tasten-Glyphen, am Bildschirm geklemmt. Eingaben bleiben beim Spiel-Menü (rechter Stick wählt, Loslassen löst aus). Quelle: Forevers `FlyoutRadial.lua` (`GamepadFlyoutMixin`) und `PetClassFlyouts.xml` (Ketho/wow-ui-source-forever).

Fehlende LB+LT-Kachel, Ursache: `padProbe` zeigt `classL special=true/RTPortrait1`. Forevers Pet-Knopf malt das Porträt des Begleiters mit `SetPortraitTexture(self.SpecialActionIcon, "pet")` (`Camelot/PetActionFlyout.lua`); `GetTexture()` liefert dafür nur den Namen eines Render-Ziels ("RTPortrait1"), den nur die Textur des Spiels zeigt. `Mirror` setzte diesen Namen per `SetTexture` auf unsere Kachel, die so leer blieb. Jetzt erkennt `Mirror` den Fall (`^RTPortrait` und `native.HasAvailablePetActions`) und ruft selbst `SetPortraitTexture(b.icon, "pet")`, neu nur bei anderer Begleiter-GUID.

- [x] `padProbe` gelesen, Ursache behoben (Code; im Spiel offen, siehe S-4)
- [x] Der `chore(probe)`-Commit ist aus `fix/immersion-companion-pads` entfernt (Entscheidung: fällt); `/if padprobe` bleibt wie auf `main`
- [x] Im Spiel: Pet-Flyouts alle in Ordnung (Test 4)

Depends on: S-2
Kind: decision
