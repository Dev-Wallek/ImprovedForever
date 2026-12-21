# Modul Beute (Loot)

Ziel: ein eigenes Modul `ImprovedForever_Loot` (im Spiel „Loot“) zählt den Wert gelooteter Items je Ort, Herkunft und Stunde, wie das Ledger des entfernten Journals, mit eigenem Fenster und einem Feld in der Leiste.

Entschieden 20.12. (Interview, Artefakt „Hearthpad: Varianten 19.12.“, Seiten „Beute (Loot-Modul)“ A und „Beute: Panel-Feld“ a). Alte Logik zum Nachlesen: `ImprovedForever_Journal/Ledger.lua` und `Book/LedgerPage.lua` in Commit 4265e26.

### S-327 Tests im Spiel eintragen
In `ForeverTestPad/tests/tests.md` und `next-tests.md`: gibt es `GetLootSourceInfo` in Forever und was liefert es für Leiche, Truhe, Kraut; Autoloot; Gegner, Kraut, Fisch, Truhe je in ihrer Herkunft, Questbelohnung, Kauf und Post zählen nicht; gewonnener Wurf in der Gruppe; Zeit im Ruhebereich; Tasten des Fensters A/B/X/Y/rechts (S-309); Wert und Gold/h des Leisten-Felds, Feld fehlt ohne Modul (S-310); Layout des Felds mit langem grobem Wert.

Depends on: S-310
