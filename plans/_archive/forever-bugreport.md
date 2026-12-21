# Fehlermeldung an Blizzard: D-Pad links im Questlog

Wohin: im Spiel über das Hilfe-Menü „Fehler melden“, oder im Blizzard-Forum im Bereich für Fehlermeldungen von WoW Forever. Englisch, damit es beim QA-Team ohne Übersetzung ankommt.

## Deutsch (zum Prüfen)

**Titel:** Gamepad: D-Pad links auf einer Questbelohnung springt im Questlog zur Weltkarte

In „Karte & Questlog“ mit Gamepad-UI: Steht der Cursor in den Questdetails rechts auf einer Belohnung, springt D-Pad links zur Weltkarte, statt die Belohnung links daneben zu wählen. Die Legende zeigt „✚ Weltkarte“ auch während der Cursor in den Belohnungen steht. Mit allen Addons aus genauso.

Schritte: Gamepad-UI an, Karte & Questlog öffnen, eine Quest mit zwei Belohnungen zur Wahl öffnen, mit dem D-Pad auf die rechte Belohnung, D-Pad links.

Erwartet: Fokus auf die linke Belohnung. Tatsächlich: Fokus wechselt zur Weltkarte.

## English

**Title:** Gamepad: D-pad left on a quest reward in the quest log jumps to the world map

In "Map & Quest Log" with the Gamepad UI on: with the cursor on a reward in the quest details on the right, D-pad left jumps to the world map instead of selecting the reward to its left. The button legend keeps showing "✚ World Map" while the cursor is in the rewards. Same with all addons disabled.

Steps: enable the Gamepad UI, open Map & Quest Log, open a quest with two reward choices, move the D-pad cursor to the right reward, press D-pad left.

Expected: focus moves to the left reward. Actual: focus moves to the world map.

From the UI code: the details legend binds D-pad left to its map focus unconditionally, and entering the rewards cursor turns off only the cursor's bindings, not the legend's, so left always reaches the map.
