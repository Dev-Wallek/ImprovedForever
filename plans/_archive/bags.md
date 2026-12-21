# Taschen und Bank aller Charaktere

Ziel: ein neues Modul `ImprovedForever_Bags` zeigt Taschen, Bank und Ausrüstung jedes eigenen Charakters, auch fern der Bank und von Twinks, in einem Fenster, das aussieht wie die Taschen des Spiels und sich mit dem Pad so leicht bedienen lässt wie sie. Es ersetzt BagSync. Nur ansehen: Items von Twinks oder in der fernen Bank lassen sich nicht benutzen oder verschieben; mit den echten Taschen und der Bank vor Ort bleibt alles beim Spiel.

Regeln:

- Aussehen wie Forevers Taschen (`ContainerFrameCombinedBags`) und Bank: ein Fenster aus `PortraitFrameTemplate` (hat `FrameGlow`, CLAUDE.md), Item-Plätze mit Qualitätsrand und Anzahl wie im Spiel, Gold unten wie in der Rucksack-Leiste. Eigene Frames; die Fenster des Spiels selbst werden nie verändert.
- Pad wie in unseren anderen Fenstern: `IF.Focus.Dock`, `IF.Focus.Switch` (L2/R2), `IF.Focus.Glow`, Cursor und Legende. Maus und Tastatur gehen überall mit.
- So wenig Bedienelemente wie möglich: Charakter wählen, Taschen, Bank oder Ausrüstung, fertig. Suche und Tooltip-Zeile sind eigene, spätere Schritte.
- Die Tests im Spiel kommen beim Bauen jedes Schritts in `ForeverTestPad/tests/tests.md`.

Fakten zu Forever (aus dem Code von BagSync, das auf Forever läuft, gelesen, nicht übernommen):

- Forever nutzt die Retail-API: die Bank besteht aus Taschen in Bank-Reiter-Plätzen, `Enum.BagIndex.CharacterBankTab_1` bis `_9` (die Zahl aus `Enum.BagIndex` lesen, nicht fest eintragen); `C_Bank.ShouldUsePlayerBagsInBank` zeigt das an. Die Konto-Bank-API ist da, aber gesperrt (`C_Bank.CanViewBank`): nicht anzeigen.
- Taschen: `Enum.BagIndex.Backpack` bis `Bag_4`, dazu die Reagenzientasche, wenn `Constants.InventoryConstants.NumReagentBagSlots` > 0.
- Die Bank ist beim ersten `BANKFRAME_OPENED` nicht immer geladen: beim Öffnen und beim Schließen lesen. `PLAYERBANKSLOTS_CHANGED` kommt auch, wenn eine Tasche in einen Bank-Reiter gelegt oder herausgenommen wird.
- Forever-Charaktere haben Vor- und Nachnamen; `GetUnitName("player", false)` gibt beide. Der Schlüssel eines Charakters ist der volle Name samt Realm.
- Alts Forever (CurseForge) erwähnte einen Fehler, durch den Addons andere Charaktere nach einem Neustart vergessen; auf seiner Seite nicht mehr zu finden. S-82 prüft es mit zwei Charakteren.

Stand: S-82 bis S-85 gebaut (`feat/bags` aced0e0, auf `fix/focus-last-opened`, weil es `switch:Take()` braucht; in `test/all`). Abweichungen vom Plan: Taschen/Bank als Seitenreiter (`IF.UI.SideTabs`, L1/R1) statt Reiter unten; der D-Pad-Cursor ist ein eigenes Raster im Fenster statt `IF.Navigator` (kein Umbau des Navigators nötig, A und X tun nichts); Öffnen per `/if bags` und Wheel-Knopf (`ImprovedForeverBagsToggle`), noch keine eigene Pad-Kombination; Modul-Symbol vorerst das Taschen-Symbol des Spiels. Im Kampf geöffnet: nur mit der Maus bedienbar (unser Catcher wird im Kampf nie eingeschaltet), nach dem Kampf mit dem Pad.

### S-82 Aufzeichnung

Jeder Charakter schreibt beim Spielen seine Taschen und, an der Bank, seine Bank in eine kontoweite Tabelle. Eigene SavedVariables `ImprovedForeverBagsDB`, damit `ImprovedForeverDB` klein bleibt.

- [x] Format: je Charakter Name, Klasse, Level, Gold, Zeit der letzten Taschen- und Bank-Aufnahme; je Tasche bzw. Bank-Reiter die Item-ID der Tasche selbst, die Größe und die Plätze (`"6948"`, `"2589:20"`, mit Verzauberung, Edelsteinen oder Zufallswerten der Item-String samt `#Anzahl`)
- [x] Taschen: bei `BAG_UPDATE_DELAYED` und beim Login, gebündelt (eine Sekunde danach)
- [x] Bank: bei `BANKFRAME_OPENED`, `BANKFRAME_CLOSED`, `PLAYERBANKSLOTS_CHANGED` und `BAG_UPDATE` eines Bank-Reiters, solange die Bank offen ist
- [x] Gold bei `PLAYER_MONEY`
- [x] Rechnung (`BG.Slot`/`BG.Unslot`) ohne Spiel-API, Wegwerf-Check in `luajit`
- [ ] Im Spiel: zwei Charaktere, Neustart des Spiels, beide noch da (Test 100)

Depends on: none

### S-83 Fenster im Look der Spieltaschen

- [x] Modul `ImprovedForever_Bags` (`Dependencies: ImprovedForever`, `OptionalDeps: ImprovedForever_Wiki`), Eintrag im Konfig-Fenster
- [x] Fenster aus `PortraitFrameTemplate`: Porträt (eigener Charakter) bzw. Klassen-Symbol, Titel „Name - Bags“ bzw. „- Bank“, Gold und „Seen … ago“ unten
- [x] Platz wie unsere Seitenfenster (`IF.Focus.Dock`); Esc und das Schließen-Kreuz schließen es
- [x] Öffnen: `/if bags`, Wheel-Knopf; eigene Pad-Kombination und Eintrag im Addons-Tab offen
- [x] Eigener Catcher für D-Pad, L1/R1, Y, R3, B, L2/R2
- [x] Maus: Reiter per Klick, Charakter per Klick aufs Porträt, Wiki per mittlerer Maustaste
- [x] `luajit tools/loadcheck.lua each` (mit eigener Prüfung „bags window“: Zeichnen und jede Taste einmal)
- [ ] Taint-Log mit Kampf (Test 101)

Depends on: S-82

### S-84 Inhalt: Plätze wie im Spiel

- [x] Taschen: alle Plätze in der Reihenfolge des Spiels, je Tasche eine dünne Überschrift mit ihrem Symbol und Namen, leere Plätze leer, Reagenzientasche zuletzt
- [x] Bank: je Bank-Reiter ein Block mit Überschrift; ein nie geöffneter Charakter zeigt „Bank not seen yet“
- [x] Item-Plätze: Symbol, Anzahl, Qualitätsrand; Maus oder Cursor darauf zeigt den Tooltip des Spiels; Namen und Qualitäten füllen sich bei `GET_ITEM_INFO_RECEIVED` nach
- [x] Ein langer Inhalt scrollt (Mausrad; mit dem Pad folgt die Ansicht dem Cursor), die Fensterhöhe passt sich bis 80 % der Bildschirmhöhe an
- [x] Gezeichnet wird immer aus den gespeicherten Daten, neu bei jedem Schreiben

Depends on: S-83

### S-85 Controller

- [x] D-Pad über die Plätze (hoch/runter: nächste Zeile, nächste Spalte; links/rechts: der Reihe nach), Tooltip am gewählten Platz
- [x] L1/R1: Taschen ↔ Bank
- [x] Y: Charakterliste (`IF.Dropdown`), eigener Charakter zuerst, dann nach Name; Zeile: Name in Klassenfarbe, Level, Gold
- [x] R3 auf einem Item: Wiki-Seite (`IF.Wiki.Open`), wenn das Wiki-Modul an ist
- [x] B schließt das Fenster; L2/R2 zu den Spielfenstern daneben und zurück
- [x] Legende im Look des Spiels: Wiki nur, wenn ein Item gewählt ist
- [x] Kampf: bei `PLAYER_REGEN_DISABLED` schließt das Fenster, außer es wurde im Kampf geöffnet
- [ ] Im Spiel: Test 102

Depends on: S-84

### S-96 Select und Knopf an den Spieltaschen

- [x] Select schickt das Fenster in den Hintergrund (wie das TOGGLEUIFOCUS des Spiels): mit einem Spielfenster daneben übernimmt es per Switch (zurück mit L2/R2), sonst geht das Pad an die Figur, zurück mit Select (Select solange per eigenem Knopf stumm, wenn kein Spielfenster offen ist)
- [x] Ein Knopf mit Taschen-Symbol links neben den Taschen des Spiels öffnet das Fenster (Maus; nie Kind der Spieltaschen, deren Pad-Navigation bleibt unberührt)
- [ ] Im Spiel: Test 105

Depends on: S-85

### S-186 Ausrüstung

Ein dritter Seitenreiter „Equipment“ zeigt, was jeder Charakter trägt. Gebaut in `test/all` (5a967a0), noch nicht in `feat/bags`.

- [x] Aufzeichnung: `gear = { [Platz] = … }` je Charakter, im Format der Taschenplätze, zusammen mit den Taschen geschrieben, dazu bei `PLAYER_EQUIPMENT_CHANGED` und `UNIT_INVENTORY_CHANGED`; Munition (Platz 0, die Nummer teilt sie mit dem Rucksack) nur, wenn `UnitUsesAmmo`
- [x] Zwei Spalten in der Reihenfolge des Charakterfensters, Waffen und Munition darunter; neben jedem Platz Name in Qualitätsfarbe, Platzname und Itemlevel, leere Plätze mit dem Platzsymbol des Spiels
- [x] Ein Charakter ohne Aufnahme zeigt „Equipment not seen yet“
- [x] `tools/loadcheck.lua`: „bags window: equipment“ und „bags: equipment written down“
- [ ] Im Spiel: Test 211
- [ ] Im Spiel, mit einem Charakter, der Munition nutzt: Test 212 (ist die Munitionszahl im Kampf lesbar? Wenn nicht, `ReadGear` absichern)

Depends on: S-85

## Entschieden

- Name im Spiel und im Konfig-Fenster: „Bags & Bank“.
- Kampfbeginn schließt das Fenster; im Kampf geöffnet bleibt es offen.
- Bags & Bank bleibt ein reines Ansichtsfenster; Suche, Tooltip-Zeile, Charaktere löschen und „als normale Tasche“ sind verworfen (`_archive/bags-verworfen.md`).
- Ausrüstung mit Namen neben den Plätzen, nicht nur Symbole; Bonus-IDs im Item-String werden behalten, auch wenn bisher kein Item eine hat.
- Gleiche Items werden nicht zu einem Platz zusammengefasst: Ziel ist das Bild der Spieltaschen. Leidet die Übersicht bei voller Bank, kommt es als Einstellung nach.
- Items an der Bank mit dem Pad in die Taschen holen (X): Forevers eigene Bank kann das mit dem Controller nicht; wir warten auf Forever, kein Eingriff in deren Fenster.
