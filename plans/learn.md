# „Learn“: was es noch zu lernen gibt

Ein Fenster mit einem Reiter für die Klasse und je einem pro Beruf zeigt, was der Charakter noch lernen kann, wo und für wie viel.

Decided (01.01., Nutzer):
- Zauber und Stufen kommen aus Forevers Client-Tabellen, nur die Kosten aus cMaNGOS mit „~“. Ein Besuch beim Lehrer ersetzt sie durch die echten.
- Berufe in drei Gruppen: „Now at the trainer“, „Now as a recipe“, „Later“, sortiert nach Skill. Rezepte ohne bekannte Quelle stehen mit „source unknown“ am Ende ihrer Gruppe.
- A öffnet die Wiki-Seite mit dem Ort. Im Kopf der Berufe steht ein Skill-Balken.
- Beim Stufenaufstieg eine kurze Meldung mit Anzahl und Summe, nur wenn es etwas zu lernen gibt.

Entwurf (Werte sind Beispiele, Geld mit Münzsymbolen):
```
┌ Learn ─ [Warlock] Tailoring  Enchanting ──────────┐
│ NOW AT THE TRAINER (3)   42s  │ Shadow Bolt       │
│ ▸ Shadow Bolt 5     20    12s │ Rank 5 · Level 20 │
│   Drain Mana 1      24    15s │ Trainer: Orgrimmar│
│ LATER                         │ Cost: 12s         │
│   Fear 2            32   ~40s │                   │
├───────────────────────────────┴───────────────────┤
│ A Wiki    LB/RB Tab    LT/RT Group    B Close     │
└───────────────────────────────────────────────────┘
```

### S-386 Daten: Zauber der Klassen
Der Generator schreibt je Klasse die Zauber beim Lehrer mit Stufe, Kosten und Lehrern. Die Tabelle `SkillLineAbility` nennt je Klasse 186 bis 427 Zauber, darunter auch Talente und passive; zu klären ist, woran man die vom Lehrer erkennt. In cMaNGOS sind es 99 bis 180 je Klasse. Kosten und Lehrer stehen im Daten-Addon (S-201), Zauber und Stufen in unseren Daten.
- [ ] Die Regel, was ein Lehrerzauber ist, steht hier, mit Gegenprobe gegen cMaNGOS je Klasse
- [ ] Jeder Zauber hat eine Stufe; fehlt er in cMaNGOS, fehlen die Kosten statt null zu sein
- [ ] Größe der neuen Daten steht hier

Depends on: ImprovedForever/plans/data-sync.md S-377, ImprovedForever/plans/hearthpad-fork.md S-201

### S-387 Lehrerbesuch merkt sich die echten Kosten
Beim Öffnen des Lehrerfensters werden Zauber, Stufe und Kosten gelesen und für alle Charaktere gespeichert.
- [ ] Check: nach einem Besuch gilt der echte Preis, ohne „~“
- [ ] Check: ein Zauber, den nur der Lehrer kennt, erscheint in der Liste

Depends on: S-386

### S-388 Liste der Berufe
Was das Spiel als gelernt meldet, steht nur bei offenem Berufsfenster bereit und wird je Charakter gemerkt. Vor dem ersten Öffnen sagt der Reiter, dass man das Berufsfenster einmal öffnen soll.
Decided: This step is the list only, without a window; S-389 draws it.
Decided: Three groups: "Now at the trainer", "Now as a recipe", "Later", each sorted by required skill.
Decided: A recipe is "Now" when the character has the profession and its current skill reaches the required skill; character level or money do not matter.
Decided: A recipe with both a trainer and a recipe item counts as the trainer's.
Decided: A recipe whose required skill is unknown goes into "Later", at its end.
Decided: A known source is a trainer, a starter recipe or a recipe item; any other recipe is marked "source unknown" and stands at the end of its group. Where the recipe item drops is not checked.
Decided: Learned recipes are remembered per character when the player's own profession window opens; linked or other players' professions never count.
Decided: A newly learned recipe leaves the list at once if the game reports it, else at the next opening of the profession window.
Decided: Before a profession's window was opened once on this character, the list says so instead of listing recipes.
- [ ] Check: ein Rezept steht in genau einer Gruppe, gelernte fehlen
- [ ] Check: ohne bekannte Quelle steht es am Ende seiner Gruppe

Depends on: none

### S-389 Fenster
Nach dem Entwurf, eigenes Modul, Steuerung wie im Auktionshaus.

Depends on: S-387, S-388

### S-390 Meldung beim Stufenaufstieg

Depends on: S-387

### S-391 Tests im Spiel
Tests in `ForeverTestPad/tests/tests.md` und `next-tests.md`.

Depends on: S-389, S-390
