# Bags & Bank: verworfene Schritte

Entschieden (22.11.): Bags & Bank bleibt ein reines Ansichtsfenster. Verworfen sind S-95 (unser Fenster als normale Tasche mit Benutzen, Verschieben, Suchen), S-86 (Charaktere löschen), S-87 (Suche) und S-88 (Tooltip-Zeile).

Gründe für S-95 aus dem Review: B an die Taschen des Spiels durchzureichen ist eine belegte Taint-Quelle; Select-weg und L2/R2 landen auf den ausgeblendeten Spieltaschen (sie stehen in `shownFrames`); Junk-Münzen, Upgrade-Pfeile und das Suchfeld sitzen auf den Spielknöpfen und verschwinden mit ihnen. Die risikoarme Alternative wäre das Muster des Quest-Trackers gewesen (das Spiel behält das Pad, wir zeichnen nur den Cursor).

Stattdessen gebaut: Select schickt das Fenster in den Hintergrund, ein Knopf neben den Taschen des Spiels öffnet es.
