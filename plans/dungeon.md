# Dungeon-Begleiter

Ein eigenes Modul zeigt je Dungeon die Bosse mit ihrer Beute, die Quests dafür und den Fortschritt.

Decided (01.01., Nutzer): keine Texte zur Taktik. Beim Betreten eine kleine Meldung, das Fenster öffnet über das Rad, auch außerhalb und für jeden Dungeon. ▲ markiert Upgrades für den Charakter. Quests: die im Log und die noch annehmbaren mit Ort.

Entwurf (Werte sind Beispiele):
```
┌ The Deadmines ─ 2/8 ▇▇▁▁▁▁▁▁ ─────────────────────┐
│ BOSSES               │ Mr. Smite                  │
│ ✓ Rhahk'Zor          │ ▲ Smite's Hammer   upgrade │
│ ✓ Sneed              │   Thief's Blade            │
│ ▸ Mr. Smite      ▲   │                            │
│ QUESTS               │                            │
│ ◆ Red Silk Bandanas  │                            │
│ ! Collecting Memories│                            │
├──────────────────────┴────────────────────────────┤
│ A Wiki    LB/RB Dungeon    LT/RT Group   B Close  │
└───────────────────────────────────────────────────┘
```

### S-395 Daten: Bosse je Dungeon
Aus der Client-Tabelle `DungeonEncounter` (Name, Karte, Reihenfolge, Kampf-Nummer), dazu der passende NPC für die Beute. Kämpfe mit mehreren Gegnern heißen anders als ihre NPCs und brauchen eine kleine Handliste.
- [ ] Die Todesminen haben 8 Bosse in der Reihenfolge der Tabelle
- [ ] Kämpfe ohne passenden NPC stehen hier mit Zahl und Namen

Depends on: ImprovedForever/plans/data-sync.md S-376, S-377

### S-396 Beute und Quests
Beute je Boss mit dem vorhandenen Upgrade-Urteil (`Upgrades.lua`), Quests über die Auswahl aus `what-now.md`.

Depends on: S-395, ImprovedForever/plans/what-now.md S-381

### S-397 Fortschritt
`ENCOUNTER_END` nennt die Kampf-Nummer aus S-395. Ob Forever das Ereignis in allen Dungeons schickt, zeigt eine Sonde im Spiel; sonst zählt der Tod des NPCs.

Depends on: S-395

### S-398 Fenster
Nach dem Entwurf, aufgebaut wie Learn.

Depends on: S-396, S-397, ImprovedForever/plans/learn.md S-389

### S-399 Meldung beim Betreten und Platz im Rad

Depends on: S-398

### S-400 Tests im Spiel
Tests in `ForeverTestPad/tests/tests.md` und `next-tests.md`.

Depends on: S-399
