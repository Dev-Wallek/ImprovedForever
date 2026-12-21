# Verkauf nur, was weder jetzt noch später gebraucht wird

Das Urteil `IF.ItemValue.Judge` behält auch Rüstung und Waffen, die ein Rezept eigener Berufe braucht. Es zählt außerdem die Berufe der anderen Charaktere desselben Realms und derselben Fraktion.

### S-110 Rüstung und Waffen als Reagenz behalten
`UsedBy` läuft heute nicht für die Klassen 2 und 4 (`ItemValue.lua`). Rund 30 Items sind Reagenzien in Forevers Rezepten (Linen Cloak, Fine Leather Tunic, Arcanite Reaper …), darunter weiße niedrigstufige, die das Urteil von selbst Schrott nennt. Die Prüfung kommt vor die Prüfung auf Upgrade und Schrott.
Gebaut in `fix/junk-gear-reagents`, in `test/all`; außerhalb des Spiels mit Stubs geprüft (ohne den Fix: Schrott).
- [ ] Linen Cloak bei einem Ingenieur: „keep“, „Used by your Engineering“ (Test 114)
- [ ] Linen Cloak ohne Ingenieurskunst: Urteil wie bisher (Test 114)
- [x] loadcheck grün
Depends on: none

### S-111 Berufe aller Charaktere im Account-DB
Jeder Charakter trägt beim Login und bei Berufsänderung Realm, Fraktion, Berufe und das Datum ins Account-DB (`IF.db`) ein. Einträge ohne Login seit 90 Tagen fallen weg.
Gebaut in `feat/junk-alt-professions` (`GameData.lua` `RecordSkills`, `AltSkills`; `IF.db.charSkills`), in `test/all`.
Depends on: S-110

### S-112 Urteil zählt die Berufe der Twinks
Reagenzien und Rezepte für einen Beruf eines Charakters gleichen Realms und gleicher Fraktion bleiben („Für Tailoring von <Name>“). Einstellung im Junk-Tab, Standard an. Seelengebundenes zählt nicht (lässt sich nicht verschicken).
Gebaut in `feat/junk-alt-professions` (Einstellung „Other characters“), in `test/all`; Test 115.
Depends on: S-111

### S-113 Tests im Spiel eintragen
Tests zu S-110 und S-112 in `ForeverTestPad/tests/tests.md`, `next-tests.md` nachziehen.
- [x] Tests 114–116 eingetragen, `TestData.lua` neu erzeugt
Depends on: S-112

### S-281 Urteil: auf einen Blick, für welchen Charakter
S-112 behält schon Reagenzien und Rezepte für die Berufe der Twinks, aber auf einen Blick ist nicht zu sehen, für wen. Das soll sich ändern. Dazu kommen Ausrüstungs-Upgrades für Klasse und Stufe eines anderen Charakters gleichen Realms und gleicher Fraktion.
Decided: erst Upgrades, Quest-Items und Taschen später. Der Charakter ist an der Markierung des Items zu erkennen, nicht erst im Tooltip.
Decided (19.12.): Variante A, der Anfangsbuchstabe des Twinks im Punkt in Klassenfarbe, oben links an der Stelle der Junk-Münze. Ein Item hat nie beides: `IV.Judge` gibt ein Urteil, für einen Twink ist es „keep“, die Münze nur bei „junk“.
- [x] Varianten als Artefakt (Markierung am Item in Taschen und Händlerfenster), der Nutzer hat gewählt
Decided (19.12.): Daten der Twinks für Upgrades (`charSkills` hat nur Realm, Fraktion, Name, Berufe; `Upgrades.lua` rechnet fest für „player“: Talentbaum, getragene Items, rote Tooltip-Zeilen): (1) `GD.RecordSkills` speichert dazu Klasse, Stufe, Talentbaum und getragene Links je Slot (Events Ausrüstung, Stufe), Ausrüstung damit doppelt zu Bags, Todo: Bags liest später aus dem Kern; (2) erst Rüstung, Umhang, Schmuck, Waffen später (keine Tabelle Klasse → Waffentyp); (3) passt es mehreren Twinks: der mit dem größten Gewinn, nur Ungebundenes.
- [x] Check: ein Upgrade für einen Twink wird nicht als Schrott verkauft und nennt ihn
- [x] Check: Reagenz für den Beruf eines Twinks zeigt an der Markierung, welcher Twink
Umgesetzt (af195c0, 72b0adc): Upgrades für Rüstung, Umhang, Hals, Ring, Schmuck (Slots 1–3, 5–15); ein Twink zählt erst nach einem Login mit dem Update. Im Spiel: Test 269.

Depends on: S-112

### S-299 Bags liest die Ausrüstung der Twinks aus dem Kern
Seit S-281 speichert der Kern (`IF.db.charSkills[..].worn`) die getragenen Links jedes Charakters, `ImprovedForeverBagsDB.chars[key]` (Bags `Record.lua`) dieselben noch einmal. Bags liest sie aus dem Kern und speichert sie nicht mehr selbst.
Decided (19.12.): der Kern speichert alle Plätze (1–19, auch Hemd, Waffen, Wappenrock), da Bags sie zeigt und S-300 die Waffen braucht; Twinks, die der Kern nach 90 Tagen vergisst, zeigen in Bags keine Ausrüstung mehr. Alte `chars[key]`-Ausrüstung wird beim Laden gelöscht.
- [ ] Check: Equipment in Bags & Bank zeigt die Ausrüstung eines Twinks aus dem Kern, die eigene Kopie ist weg

Depends on: S-281

### S-300 Waffen-Upgrades für Twinks
S-281 lässt Waffen aus: es fehlt eine Tabelle Klasse → Waffentyp (die Tooltip-Zeilen gelten nur für den eingeloggten Charakter).
- [ ] Check: eine Waffe, die ein Twink führen kann und die besser ist, bleibt für ihn; eine, die er nicht führen kann, nicht

Depends on: S-281

### S-301 Quest-Items und Taschen für Twinks
Aus S-281 („Quest-Items und Taschen später“): ein Quest-Item, das ein Twink für eine offene Quest braucht, und eine größere Tasche als seine kleinste bleiben für ihn, mit seinem Punkt.
Decided (19.12.): der Kern speichert je Charakter die Item-Ziele seiner offenen Quests (Zieltext → Quest-Titel, wie `QuestNeeds` in `ItemValue.lua`), gespeichert beim Login und bei `PLAYER_LOGOUT` (ein Twink wird nur gelesen, solange er ausgeloggt ist); nach einem Absturz gilt der Stand vom Login.
- [ ] Check: je ein Fall bleibt und nennt den Twink

Depends on: S-281

### S-302 Tests im Spiel für S-299 bis S-301 eintragen
Tests zu S-299, S-300 und S-301 in `ForeverTestPad/tests/tests.md`, `next-tests.md` nachziehen.
- [x] Tests 271–273 eingetragen, `TestData.lua` neu erzeugt
Depends on: S-299, S-300, S-301
