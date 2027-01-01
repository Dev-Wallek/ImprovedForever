# Charaktere am vollen Namen erkennen

Charaktere werden überall nach Vor- und Nachnamen gespeichert, damit zwei mit gleichem Vornamen sich keinen Eintrag teilen.

Decided (01.01., Nutzer): alte Einträge werden beim Login des jeweiligen Charakters auf den vollen Namen umbenannt. Die vorhandenen Charaktere haben verschiedene Vornamen, vermischt ist also nichts.

### S-373 Kern und Geldbuch: Schlüssel aus dem vollen Namen
`GD.Key` nimmt `GD.FullName`; `GD.Character`, `GD.AltSkills` (schließt den eigenen Charakter nach Vornamen aus), der Ereignis-Handler in `GameData.lua`, `Ours` in `LedgerSources.lua`, `BG.Gear` in `ImprovedForever_Bags/Record.lua` und `Finances.lua` ziehen nach. Das Geldbuch verweist per Index auf `chars`, dort reicht das Umbenennen des Eintrags. Der Realm kann ein leerer Text sein.
- [ ] Check (`tools/loadcheck.lua`): zwei Charaktere mit gleichem Vornamen haben je einen eigenen Eintrag in `charSkills` und im Geldbuch
- [ ] Check: ein alter Eintrag `-Olaaf` heißt nach dem Login von „Olaaf Faalo“ nach dem vollen Namen, seine Buchungen bleiben bei ihm, kein zweiter Eintrag entsteht
- [ ] Check: ein anderer Charakter mit gleichem Vornamen gilt in `AltSkills` als Twink
- [ ] Check: `BG.Gear` findet die Ausrüstung eines Twinks über den vollen Namen

Depends on: none

### S-374 Loot: Schlüssel aus dem vollen Namen
`Me()` in `ImprovedForever_Loot/Loot.lua` nimmt denselben Namen wie der Kern; alte Einträge werden beim Login umbenannt.
- [ ] Check: zwei Charaktere mit gleichem Vornamen haben getrennten Loot
- [ ] Check: alter Loot eines Charakters steht nach seinem Login unter dem vollen Namen

Depends on: S-373

### S-375 Auktionshaus: eigener Verkäufername
`OwnSeller` in `Auction.lua` vergleicht mit dem Vornamen. Offen ist, ob das Spiel bei Auktionen den Vornamen oder den vollen Namen als Verkäufer nennt: in den gespeicherten Daten (`owners` im letzten Vollscan) nachsehen, dann angleichen.
- [ ] Form des Verkäufernamens steht hier, mit Fundstelle
- [ ] Check: das Angebot eines Fremden mit gleichem Vornamen gilt nicht als eigenes, sofern das Spiel volle Namen nennt

Depends on: S-373
