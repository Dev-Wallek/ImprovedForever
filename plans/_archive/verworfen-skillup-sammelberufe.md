# Verworfen: SkillUp-Anbindung und Sammelberufe

### S-70 SkillUp liest `ImprovedForever_Auction`

Pull Request an `cjber/skillup-forever`: SkillUp hat inzwischen fünf Quellen (Auctionator, TSM, AHDB, Naowh Forever, Forever Ledger) mit Auswahl „Auction prices from“; `improvedforever` kommt als sechste dazu, nach dem Muster von Forever Ledger. Nur `source = "improvedforever"` zählt; was `Price` von Auctionator weiterreicht, holt SkillUps eigene Auctionator-Quelle. Auffrischen beim Schließen des Auktionshauses wie bei Ledger, TSM und Naowh.

Stand: auf Branch `feat/improved-forever-prices` in `skillup-forever` neben diesem Repo, committet. Geändert: `Integrations/Prices.lua`, `UI/Tooltip.lua` (Hinweis, Quellenzeile), `Core/Core.lua` (Auswahl), `Core/Model.lua`, `Core/Report.lua`, `types/`, `.luacheckrc`, TOC (`OptionalDeps`), `tools/screenshots.py`, `Locales/phrases.txt`, README, `docs/curseforge.md`, `changes/improved-forever-prices.md`; Specs in `tests/price_source_spec.lua` und `tests/client.lua`. Alle 106 Specs grün (mit ForeverCore v1.16.2). stylua, luacheck und der Typcheck sind hier nicht installiert, die laufen erst in SkillUps CI. Nicht angefasst: die langen Sätze „Auction prices need Auctionator, …, Forever Ledger“ in Einstellungen und Hinweisen, weil jede Änderung daran neun Übersetzungen ungültig macht; im PR erwähnen.

- [ ] Ohne Auctionator: SkillUps Rezeptzeilen, Tooltip und Route zeigen Auktionspreise mit Quelle „Improved Forever, …“ (Test 89)
- [ ] Mit Auctionator: SkillUp nimmt weiter Auctionator zuerst, „Auction prices from: Improved Forever“ dreht das um (Test 89)
- [ ] Commit, Fork und PR (du); Antwort hier eingetragen

Depends on: S-69

### S-81 Sammelberufe

Bergbau, Kräuterkunde, Kürschnerei, Angeln: keine Rezepte, sondern Gebiete und Vorkommen.

- [ ] Bergbau: Verhüttung als Route wie S-78 (Verhüttungsrezepte sind in `RecipeData`)
- [ ] Gebiete pro Skill-Abschnitt aus QuestieDBs Vorkommen; A öffnet die Weltkarte auf dem Gebiet
- [ ] Angeln: Verweis auf `ImprovedForever_Fishing`, keine eigene Logik

Depends on: S-76
