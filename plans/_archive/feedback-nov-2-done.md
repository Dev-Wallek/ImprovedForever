# Erledigt aus `feedback-nov-2.md`

### S-153 Auktionshaus: Tagesstand ist der letzte, nicht der niedrigste
Branch `fix/auction-store`. `A.Record` überschreibt den Tag. Jede Suche schreibt die ganze Liste des Items (ein Ausrüstungs-Schlüssel hält alle Versionen; die Verkaufssuche filtert nur ihre Anzeige nach Stufe), ohne die in diesem Besuch gekauften Auktionen (`A.MarkBought`); Kopfzeile von Bargains / Below vendor price zeigt das Scan-Alter (Test 168); eine leere Antwort speichert `"-"` („none listed“, Tooltip zeigt es, `A.Latest` überspringt es). Lange Listen: weitere Teile werden angefordert (`RequestMore…SearchResults`, Ereignisse `…_ADDED`), erst die ganze Liste zählt.
- [x] Code und Selbsttest
- [ ] Test 160 (Nutzer; der frühere Test 157 steht darin)
Depends on: none

### S-154 Auktionshaus: Preis „now“ nach TSMs Regel
Branch `feat/auction-now-price` (gemergt). `A.Market`: (1) untere Ausreißer gegen alle Stück (unter Median − 3·MAD, MAD mindestens 5 % des Medians), nur wenn zusammen unter 20 % der Stück; (2) vom Rest die günstigsten 30 %, ab 15 % Abbruch beim Sprung ≥ 20 %; (3) Stück über 1,5 σ vom Mittel des Fensters weg, Mittel des Rests. Unter 3 Angeboten oder 10 Stück: der niedrigste, „few“. Gespeichert als `lowest:now:qty[:f]`, alte Strings lesen sich (Viertel-Mittel als „now“). Tooltip „usually / now / lowest (few listed)“, Detail „avg. cheapest“, `A.Price` gibt „now“, Diagramm-Linie „Avg. cheapest“ und waagerechte „Usual“-Linie. Verkaufen unterbietet den niedrigsten, den der Schnitt behält, mit Hinweis „Left out N listed far under the rest“.
- [x] Selbsttest „auction now“: TSMs Beispiel (14,5), 2 von 12 (Bargain), 3 von 12 (Markt), ein Preis, dünner Markt
- [x] Anzeigen, Diagramm, Verkauf, Texte
- [ ] Test 160 (Nutzer)
Depends on: S-153

### S-155 Auktionshaus: Bargain „now“ und „usual“
Branch `feat/auction-bargain-now` (auf S-154, gemergt). Was `A.Market` unten abschneidet und mindestens `bargainShare` unter „now“ liegt, ist ein Bargain „now“ (ab dem ersten Scan); sonst gegen „usual“ ab 3 Tagen. Abzeichen „-99% now“ / „-40% usual“, `A.BargainAgainst` für die anderen Kategorien; Einstellung „Bargains at“ mit neuem Tip.
- [x] Code und Selbsttest
- [ ] Test 161 (Nutzer)
Depends on: S-154

### S-156 Auktionshaus: Preisstufen bei Waren
Branch `feat/auction-tiers` (auf S-155, gemergt). Unter der Menge bis zu 6 Stufen („12 × 1c“), die gekauften hell, ein Bargain „now“ markiert.
- [x] Code
- [ ] Test 181 (Nutzer; der frühere Test 162 steht darin)
Depends on: S-155

### S-157 Auktionshaus: Kauf nur zum geplanten Preis oder günstiger
Branch `feat/auction-buy-guard` (mit S-158, gemergt). `BuyStart` merkt `Cost(qty)` als `D.plan`; liegt das Angebot des Servers darüber, wird nicht gekauft: `CancelCommoditiesPurchase`, Chat „not bought: … now cost …, planned …“, `BY.SearchItem()`, ein neues Halten kauft zum neuen Plan. Günstiger: die Chatzeile von `Bought()` nennt Plan und Unterschied.
- [x] Code
- [ ] Test 231 (Nutzer; der frühere Test 158 steht darin)
Depends on: none

### S-158 Auktionshaus: „Below vendor price“ sofort kaufen
Branch `feat/auction-buy-guard`. `StartCommoditiesPurchase` ist laut Forevers API-Doku eingeschränkt (`HasRestrictions`: braucht den Tastendruck), ein Vorab-Angebot beim Öffnen geht also nicht; `ConfirmCommoditiesPurchase` ist es nicht. Darum: der Druck holt das Angebot wie bisher, das Loslassen kauft sofort (`TapBuys`: im Buy-Tab, Kategorie „Below vendor price“, Stückpreis unter dem Händlerpreis); ist das Angebot noch nicht da, kauft es beim Eintreffen (`D.buyOnQuote`), sofern S-157 nicht sperrt. Einzelne Auktionen: `PlaceBid` beim Loslassen. Legende und Haltefeld „Buy“.
- [x] Code
- [ ] Test 182 (Nutzer; der frühere Test 159 steht darin); blockiert `ConfirmCommoditiesPurchase` aus dem Ereignis doch, Rückfall: auf das Angebot warten und das zweite Tippen kaufen lassen
Depends on: S-157

### S-159 Aufgaben: Reagenzien zum Preis „now“
Branch `feat/task-reagent-cost` (auf S-154, gemergt). `TaskCraft.lua`: Kosten aus `A.Price` („now“ des letzten Scans) × Menge, „usually X · now Y“.
- [x] Code
- [ ] Test 229 (Nutzer; der frühere Test 163 steht darin)
Depends on: S-154

### S-160 Bedrohung pro Gegner auf der Plakette
Branch `feat/threat-plates` (gemergt). `Nameplates.lua` `Threat`: Linie 2 px unter der Lebenslinie in `GetThreatStatusColor`, nur im Kampf und ab Status 1; `Holder`: Punkt in der Klassenfarbe dessen, auf dem der Gegner ist (Pet: sein Besitzer). Schalter „Nameplate threat“ (an) und „Nameplate threat: who has it“ (aus).
- [x] Code
- [x] nach `test/all` gemergt
- [ ] Test 165 mit Taint-Log (Nutzer)
Depends on: none

### S-161 Bedrohung auf den Gruppenkarten
Branch `feat/threat-cards` (gemergt). `PartyCards.lua` `ThreatEdge`: dünner Rand 3 px außerhalb der Karte, ab Status 1, nicht im Tank-Modus (dort die Bänder). Schalter „Party cards threat“ (an).
- [x] Code
- [x] nach `test/all` gemergt
- [ ] Test 166 (Nutzer)
Depends on: none

### S-162 Bedrohungsleiste: Platz, Look, Option
Branch `feat/threat-meter` (gemergt). Standard aus, gespeichertes `meter = true` bleibt. Mit Immersions Gruppenkarten rechts neben der letzten Karte und der Gruppen-Raute, bündig unten, die Cooldowns dahinter (passen dort weniger als 4: über ihrer Reihe; `PC.RightOfParty`, `BT.CooldownRow`, `TM.LowRight`); ohne Gruppe unten Mitte; reicht es nicht bis vor `GB.Rect()`, versteckt; sonst unter dem Ziel. Ohne Hintergrund, Balken 6 px, Schrift 11, Alpha 0,6, voll bei Warnung; Option „Only when close“.
- [x] Code
- [ ] Test 167 (Nutzer)
Depends on: S-160, S-161
