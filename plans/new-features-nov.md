# Neue Funktionen: Bedrohung, Glitzern, Bank-Post, XP-Boni, Layer-Hop

Fünf voneinander unabhängige Funktionen. Je Funktion wird erst geklärt, was Forever zulässt, dann gebaut. Bedrohung wirkt mit und ohne Immersion gleich gut.

## Klären

### S-131 Bedrohungs-API in Forever
Prüft, ob `UnitDetailedThreatSituation` (Prozent, Rohwert) und `UnitThreatSituation` im Kampf geheim sind (`Secret`), für Ziel, Gruppe und Begleiter, und wie oft `UNIT_THREAT_LIST_UPDATE` kommt; dazu Forevers eigene Bedrohungsanzeige (UI-Quellcode, Ketho/wow-ui-source-forever).
- [ ] Liste: welche Bedrohungs-Funktionen es gibt und welche im Kampf geheim sind (Sonde im ForeverTestPad)
- [x] Gibt es eine native Bedrohungsanzeige, die wir nur einschalten müssen (CVar, Option)?
- [x] Reicht der Rohwert, um „verliert gleich Aggro“ zu erkennen (ein anderer nah an der Bedrohung des Tanks, Pull-Schwelle 110 % / 130 %)?

Befund aus dem UI-Quellcode (1.60.1, Build 70938):
- Funktionen: `UnitThreatSituation(unit, mob?)` (Stand 0–3), `UnitDetailedThreatSituation(unit, mob)` (isTanking, status, scaledPercentage, rawPercentage, rawThreat), dazu `UnitThreatLeadSituation(unit, mob)` (0–3: wie weit der Tank vor dem Zweiten liegt; wer nicht vorn ist, bekommt immer 3) und `UnitThreatPercentageOfLead(unit, mob)` (Vorsprung in Prozent). Ereignisse `UNIT_THREAT_LIST_UPDATE`, `UNIT_THREAT_SITUATION_UPDATE`.
- Geheim: Stand und Werte sind laut Doku nicht geheim, wenn Spieler, Begleiter oder Verbündeter gegen ein normales Ziel abgefragt werden. Bei Bossen sind die Werte geheim, der Stand meist nicht. `C_Secrets.ShouldUnitThreatStateBeSecret` / `ShouldUnitThreatValuesBeSecret` sagen es vorher.
- „Verliert gleich Aggro“: `UnitThreatLeadSituation` (Stand, auch bei Bossen) und `UnitThreatPercentageOfLead` lösen das direkt, ohne eigene Rechnung mit 110 / 130 %. „Zieht gleich Aggro“ (DD, Heiler): `scaledPercentage` gegen 100.
- Nativ: Zielfenster mit Ampel und Prozent (`UnitFrame_UpdateThreatIndicator`; Prozent nur mit CVar `threatShowNumeric`, ohne Einstellung im Menü), `threatWarning` schaltet beides; Namensplaketten per Einstellung `nameplateThreatDisplay` (fortlaufend, Blinken, Balkenfarbe).
- Sonde: `/tp probe threat` loggt je Sekunde alle Abfragen für Spieler, Begleiter und Gruppe gegen das Ziel, mit `<hidden>` für Geheimes.
Depends on: none
Kind: research

### S-132 Was Lootbares sichtbar machen kann
Addons zeichnen nicht in die Welt. Kandidaten: Soft-Target-Symbole (`SoftTargetIconInteract`, `SoftTargetIconGameObject`, `SoftTargetLowPriorityIcons`, `SoftTargetNameplateInteract` …), das native Glitzern lootbarer Leichen, die Sammel-Ortung der Minikarte. Ziel: alles Lootbare (Leichen, Truhen, Questobjekte), Sammelbares nur für die eigenen Berufe, ungeachtet der Stufe.
- [ ] Liste der CVars in Forever und was jede zeigt (Leichen, Kräuter, Erz, Truhen), mit Screenshot
- [ ] Lässt sich Sammelbares nach Beruf filtern (Typ des Objekts, Namensplakette, Tooltip), oder nur alles oder nichts?
- [ ] Bleibt der Wert über einen Wechsel Maus ↔ Pad und einen Neustart?

Befund aus dem UI-Quellcode:
- Soft-Target-Symbole stehen nur über dem einen Ziel, das die Interaktionstaste gerade trifft (Reichweite `SoftTargetInteractRange`, Bogen `SoftTargetInteractArc`), nicht über allem in Sicht. „Alles glitzert“ im wörtlichen Sinn gibt es per Addon nicht; das Glitzern lootbarer Leichen zeichnet der Client selbst.
- Forevers Pad-Modus setzt die Soft-Target-CVars beim Wechsel der Eingabe selbst (`Blizzard_Gamepad/Core.lua` `SetupTempCVar`: `SoftTargetIconGameObject` 1, `SoftTargetLowPriorityIcons` nicht). Was wir setzen, muss danach neu gesetzt werden.
- Die Spieloption „Interaktionssymbole: alle“ (`Accessibility.lua`) setzt `SoftTargetIconEnemy`, `…Interact`, `…GameObject`, `…LowPriorityIcons` auf 1. CVars sind keine Rahmen: kein Taint-Weg.
- Sammelbares je Beruf: die Ortung der Minikarte (`C_Minimap.GetTrackingInfo`, Kräuter- und Erzsuche) gibt es nur mit dem Beruf, ungeachtet der Stufe. Das passt zur Vorgabe.
- Sonde: `/tp probe loot` (CVars, Ortungsarten, jedes Soft-Ziel mit Art und tot/lebend), `/tp probe loot all` schaltet alle Symbole an, ein zweites `/tp probe loot` stellt zurück und loggt, ob das Spiel sie zurückgesetzt hat.
Depends on: none
Kind: research

### S-133 Post aus der Tasche per Addon
Prüft, ob `C_Container.PickupContainerItem` + `ClickSendMailItemButton` und das Setzen des Empfängers ohne Hardware-Ereignis und ohne Taint laufen; dazu 12 Anhänge und wer das Pad bei offener Post hat.
- [ ] Sonde: Item per Addon-Aufruf in einen Brief gelegt, Empfänger gesetzt
- [ ] Ergebnis: welcher Aufruf einen Knopfdruck braucht, und welcher Knopf in der Tasche frei ist (gespeicherte Belegungen lesen)
- [ ] Welche Namensform nimmt die Post als Empfänger (Forever-Charaktere haben Vor- und Nachnamen)?
- [ ] Hat Forever eine Account-Bank (`Enum.BankType`)? Dann braucht es den Bank-Twink vielleicht nicht.
- [ ] Taint-Log: Empfänger gesetzt, dann Postfenster mit dem Pad geschlossen, dann ein Kampf, 3-mal ohne `ADDON_ACTION_BLOCKED`

Befund aus dem UI-Quellcode:
- `SendMail` ist eingeschränkt (`C_SecureTransfer`, `HasRestrictions`). Ohne Belang, wir schicken nicht ab: das tut der Knopf des Spiels (`SendMailFrame_SendMail`, liest `SendMailNameEditBox:GetText()`).
- Anhängen: `C_Container.PickupContainerItem` + `ClickSendMailItemButton(slot)`, wie der Knopf des Spiels (`MailFrame.lua:1493`); freie Plätze per `GetSendMailItem(i)`, `ATTACHMENTS_MAX_SEND` = 12.
- Empfänger eintragen heißt `SendMailNameEditBox:SetText`, eine Eigenschaft eines Spielrahmens. Nach `CLAUDE.md` verboten, bis es auf der Ausnahmeliste in `docs/taint.md` steht (Quellcode-Begründung, Taint-Log 3-mal). Ohne Ausnahme bleibt nur: Item anhängen, den Namen tippt der Spieler.
- Sonde: `/tp probe mail [Name]` bei offenem Senden-Reiter hängt das erste ungebundene Item des Rucksacks an und trägt den Namen ein; sie loggt die Namensformen und die Bankarten.
Kind: research

### S-134 Layer-Hop: erlaubt und machbar?
Kein Addon wechselt den Layer direkt. Bekannter Weg: Einladung in eine Gruppe mit einem Spieler auf einem anderen Layer (Layer-Hopper-Kanäle), mit Abklingzeit. Klären: Blizzards Aussagen und Regeln (ToS, Strafen gegen Layer-Dienste), Forevers Layering, ob die ganze Gruppe mitwechselt.
- [x] Quellen (Blizzard-Bluepost, ToS-Abschnitt) mit Link
- [x] Antwort: erlaubt, verboten oder Grauzone, und welcher Teil automatisch laufen darf
- [ ] Sonde in Gruppe: wechselt die ganze Gruppe, wenn ihr Leiter einem Helfer beitritt oder einen einlädt?

Befund (Netz, Stand 24.11.2026):
- Weg: einer Gruppe beitreten, deren Leiter auf dem Ziel-Layer ist; der Leiter bleibt, wer beitritt, wechselt nach einer Abfrage zum Neuladen der Welt (nicht im Kampf annehmbar). Verlassen der Gruppe kann zurückversetzen. Quellen: [wowforeveraddons.com](https://wowforeveraddons.com/articles/layer-addons-wow-forever) (zitiert Blizzards Beta-Notizen), [Forever Layer Hop](https://www.curseforge.com/wow/addons/forever-layer-hop), [Wowhead](https://www.wowhead.com/forever/news/whats-going-on-with-layering-in-wow-forever-383412).
- Regeln: kein Bluepost und kein ToS-Satz gegen Layer-Wechsel oder Layer-Addons gefunden. In Classic 2019 antwortete Blizzard auf Missbrauch (Farmen) mit einer wachsenden Abklingzeit, nicht mit Strafen ([BlizzardWatch](https://blizzardwatch.com/2019/09/09/wow-classic-layer-hopping-abuse-hotfix/)). Urteil: geduldet, solange jede Einladung eine normale Spieleinladung bleibt; Layer-Hopping zum Farmen gilt Spielern als Ausnutzen.
- Machbar per Addon: nur einen Helfer finden (Addon-Nachrichten), der normal einlädt. Den Layer liest man aus der GUID eines NPCs (Ziel, Mouseover), eine Layer-Liste gibt es nicht. Ob eine ganze Gruppe mitwechselt, sagt keine Quelle: das klärt die Sonde `/tp probe layer` (GUID-Teile des Ziels bei jedem Gruppenwechsel, mit Leiter).
- Forever Layer Hop macht genau das, ist aber „All Rights Reserved“: nur Ideen, kein Code. Alternative: das Addon für das Pad erreichbar machen statt nachbauen.
Depends on: none
Kind: research

### S-135 XP-Boni in Forever
Welche XP-Boni es gibt außer Erholung: Essen (Wohlgenährt und Essen mit XP-Bonus), Tränke, Erbstücke, Gilden- oder Event-Buffs. Wie erkennt man sie (Buff-IDs, `C_UnitAuras`, Items in der Tasche), sind Auren geheim?
- [ ] Liste der Boni mit Buff- oder Item-IDs aus Forevers Spieldaten
- [ ] Sonde: Bonus-Buffs am Spieler lesbar, auch im Kampf

Befund bisher: Forevers Item-Daten (`WikiItems.lua`) haben „Potion of Experience - Level 23/38/57/60“ (274709–274712; Bonus oder Sprung auf die Stufe?) und „Elixir of Endless Experience“ (289334). Das Camp Tent gibt Erholung, einmal je Stunde (`ImprovedForever_Camp`). Die Zaubertabellen (wago.tools) erreicht die Sandbox nicht. Sonde: `/tp probe xp` loggt Erholung, Ausruhen, jede Aura mit Tooltip und die Tooltips der Items; einmal ohne, einmal mit Essens- oder XP-Buff laufen lassen.
Kind: research

## Bedrohung

### S-137 Bedrohungsmesser mit `IF.Threat`
`IF.Threat` im Kern (eine Quelle: je Einheit Stand, Prozent, „verliert gleich Aggro“ aus `UnitThreatLeadSituation`, „zieht gleich Aggro“ aus `scaledPercentage`; Geheimes ergibt nil), gebaut mit seinem ersten Nutzer: Liste der Bedrohung am Ziel, eigenes Prozent und Warnung; eigenes Fenster, auch ohne Immersion. Bei Bossen nur Farben. Pad: nichts zu bedienen. Look und Ort vor dem Bau zeigen.
Gebaut in `feat/threat`, in `test/all`: `ImprovedForever/Threat.lua`, Modul `ImprovedForever_Threat` (Messer unter `TargetFrame` oder Immersions Zielkopf, Tab „Threat“: Messer, allein, Warnungen). Außerhalb des Spiels mit Stubs geprüft (`T.Warning`). Icon `ic_mod_threat` (Schild mit „!“, `tools/draw_module_icons.py`).
- [ ] Messer im Kampf in Gruppe: Reihenfolge, Prozent, Farben; bei Bossen nur Farben
- [ ] „Losing aggro!“ als Tank, „Pulling aggro!“ als DD
Depends on: S-131

### S-138 Bedrohung in Immersion
`TargetHeader` zeigt das eigene Prozent, `PartyCards` warnen bei „verliert gleich Aggro“, beide lesen `IF.Threat` statt eigenem `UnitThreatSituation`; mit Immersion fügt sich der Messer aus S-137 in deren Look oder entfällt.
Gebaut in `feat/threat`: der Messer steht mit Immersion unter deren Zielkopf in ihrer Schrift (statt Prozent im Zielkopf selbst), `PartyCards` lesen `IF.Threat.Status`. Die Gruppenkarten zeigen Ziehende schon per Rand; „verliert gleich Aggro“ zeigt der Messer.
- [ ] Mit Immersion: Messer unter dem Zielkopf, Gruppenkarten-Rand wie vorher
Depends on: S-137

## Glitzern

### S-140 In der Welt markieren, was nicht von sich aus glitzert
Kind: decision
Ziel des Nutzers: Dinge, mit denen man interagieren kann und die nicht von sich aus glitzern, in der Spielwelt markieren, nicht auf der Karte. Truhen und Leichen zum Häuten ja, Leichen zum Looten nein (die glitzern schon). Nach Test 323 entscheidet der Nutzer, welche Wünsche gebaut werden.

Heute im Code: `ImprovedForever_Minimap/Highlight.lua` mit „All interact icons“ (Symbole des Spiels über dem Ziel in Reichweite) und „Track your gathering“ (Ortung der eigenen Sammelberufe).

Wünsche:
- [ ] Truhen, Kräuter und Erz
- [ ] Leichen zum Häuten, sobald sie gelootet sind
- [ ] Questgegenstände und Questobjekte
- [ ] Türen, Hebel, Bücher und andere Objekte, geheime Stellen eingeschlossen, soweit das Spiel sie als Ziel meldet; Stühle nicht
- [ ] Briefkästen
- [ ] je Art ein Schalter
- [ ] in Städten und Gasthäusern automatisch aus: nur die Markierung, die Interaktionstaste bleibt unberührt (Vorschlag: an)
- [ ] in Dungeons an, abschaltbar; Truhen dort am Symbol erkennen, falls das Spiel ihre Namen versteckt (Questkisten zählen dann mit)
- [ ] im Kampf aus, abschaltbar
- [ ] alle Einstellungen mit dem Pad bedienbar
- [ ] Markierung rund um die Figur, nicht nur in Blickrichtung

Befund (Quellcode und Beschreibungen fremder Addons, im Spiel ungeprüft):
- Alles in Sicht zu markieren geht nicht: ein Addon erfährt nur von Objekten in der Nähe, laut Node Sight etwa 15 Meter; `SoftTargetInteractRange` 30 oder 40 hilft darüber nicht hinaus. Ob mehrere Objekte zugleich gehen, ist offen; bei Leichen wohl nur die, welche die Interaktionstaste trifft.
- Node Sight Sparkles hängt sein Glitzern an die Namensplakette des Objekts und liest die Art am Symbol des Spiels ab. Leichen haben nur mit `SoftTargetNameplateInteract` 1 und gezeigten gegnerischen Plaketten eine. `SoftTargetInteractArc` 2 trifft rundum.
- Risiko: Zugriffe auf Namensplaketten können die Interaktionstaste am Pad blockieren (`CLAUDE.md`, `docs/taint.md`). Blockiert Test 323 etwas, bleibt nur das Symbol des Spiels über dem Ziel, ohne Plaketten.
- Eine geheime Stelle ohne eigenes Objekt bleibt unsichtbar.

Question: Welche Wünsche werden gebaut, selbst oder mit dem fertigen Addon? Erst nach Test 323; vor dem Bau das Aussehen als ASCII zur Wahl.
Depends on: S-132

## Bank-Post

### ~~S-141 Bank-Twink wählen~~

Entfällt: die Bank-Post geht (S-296 in `module-review.md`).
Einstellung: Empfänger aus den Charakteren des Accounts (`GameData.lua` `GD.AltSkills`, gleicher Realm und gleiche Fraktion). Den Namen in der Einstellung selbst speichern: `charSkills` vergisst Charaktere nach 90 Tagen ohne Login, ein Bank-Twink loggt selten ein.
Depends on: S-133

### ~~S-142 Item per Knopf in den Brief~~

Entfällt: die Bank-Post geht (S-296 in `module-review.md`).
Bei offener Post legt ein Knopf am Taschen-Item es in den Brief und setzt den Bank-Twink als Empfänger. Nichts wird abgeschickt: weitere Items und das Senden bleiben beim Spieler.
Gebaut in `feat/bank-mail` (mit S-141, auf `feat/junk-alt-professions`), in `test/all`: `ImprovedForever/BankMail.lua`, Bindung „Mail to Bank“ (Pad frei wählbar, Maus Strg + Rechtsklick), General-Tab „Mail“ (an/aus, Bank-Twink). `J.FocusedSlot` liegt jetzt als `IF.FocusedBagSlot` in `Bags.lua`. Der Empfänger wird nicht eingetragen, nur „Bank: Name“ neben dem Feld angezeigt, bis S-133s Taint-Ausnahme steht.
- [ ] Bei offenem Senden-Reiter: Taste und Strg + Rechtsklick legen das Item in den nächsten freien Platz; 13. Item: „The mail is full“
- [ ] „Bank: Name“ neben dem Empfänger, nur mit gewähltem Bank-Twink; läuft er in die Portokosten, unter das Feld verschieben (Review 24.11., Befund 3)
- [ ] Postfenster mit dem Pad schließen, dann Kampf: kein `ADDON_ACTION_BLOCKED`
Depends on: S-141

## XP-Boni

### S-143 Erinnerung an XP-Boni
Baut S-136; Details hinter einer Einstellung.
Gebaut in `feat/xp-reminder` (auf `feat/panel`), in `test/all`: `ImprovedForever_Panel/Rested.lua`, `P.RestFull` in `XP.lua`, Panel-Tab „Rested“ (Erinnerungen an, Tipps aus).
- [ ] Erholung voll: eine Zeile im Chat je Sitzung, XP-Baustein „(full)“
- [ ] `/logout` außerhalb von Gasthaus oder Stadt: Zeile im Chat; mit „Rested tips“ samt Tipp
Depends on: S-136

## Layer-Hop

### S-144 Layer-Hop der Gruppe
Nur wenn S-134 „erlaubt“ ergibt, sonst ⏭️.
Depends on: S-134

## Tests

### S-146 Überwachte Tasten an einer Stelle
`IF.Binds.Watch` / `IF.Binds.IsDown` in `Binds.lua`: ein Frame liest alle überwachten Tasten, jede unter „key watch: …“ in `/if perf`. Junk (Markieren, Verkaufen), Minimap, Fischsammlung, Recent loot, Chat-Tastatur, Mail to Bank nutzen `Watch`, Destroy `IsDown`.
Gebaut in `refactor/key-watch` (auf `perf/core-profiling`, braucht `IF.Prof`), in `test/all`; `feat/bank-mail` hat ihn hineingemerged und hängt damit auch an `perf/core-profiling`. Test 154.
Dazu `refactor/secret` (auf `main`): `IF.Secret` in `Core.lua`, genutzt von PartyCards, NodeScan und, hineingemerged, von `feat/threat`, `feat/xp-reminder`, `feat/loot-highlight`. Rund 30 weitere eigene `Secret`-Kopien und 40 Stellen mit `issecretvalue and issecretvalue(…)` in den übrigen Modulen nutzen es noch nicht; das kommt ganz am Ende (`prs.md`, S-148).
Depends on: none
