# CarefreeBag – handleiding voor Claude

Bag-addon voor WoW Forever (retail-client, interface 16001). Laadt ook in retail, MoP Classic,
TBC Anniversary en Classic Era. Eigenaar: Johan (praat Nederlands, ADHD: korte, scanbare
antwoorden met emoji). Code-commentaar is Nederlands, teksten in het spel zijn Engels + vertalingen.

**Gedeelde basis** (werkwijze, Lua/Forever-regels, testen, installeren, desktop/laptop, commit, rond-af):
@../werkplek/addons/CLAUDE-addons.md
Hieronder alleen wat specifiek is voor CarefreeBag.

## Bestanden (laadvolgorde = `CarefreeBag.toc`)
| Bestand | Wat |
|---|---|
| `Locales.lua` | Vertalingen `ns.L.nl/de/fr/es/pt/it/ru`. Engels = de tekst in `T("...")`. |
| `Core.lua` | Versie, `T()`, `Log()`, `Try()`, events (`ns.OnEvent(event, naam, fn)`: elk bestand registreert zelf; pas live na `ns.StartEvents()` bij PLAYER_LOGIN), `Defaults()`, kant-en-klare groepen (`PRESETS`), namen, `CharEntry()`/`CS()`/`Assign()`/`Hidden()`. |
| `Data.lua` | Tassen uitlezen (`Scan`, `MakeEntry`), indeling (`SectionOf`), onthouden per karakter (`SnapBags`/`SnapBank`), tooltip "waar heb je dit nog meer". |
| `BagWindow.lua` | Het tassenvenster: knoppen, menu's, `Layout()`, `Refresh`, slepen. Grootste bestand. |
| `BankPanel.lua` | Paneel naast de tassen: bank + tassen/bank van andere karakters (alleen bekijken). |
| `Blizzard.lua` | Tassen openen/vervangen (bindings, hooks), aan/uit, andere tassen-addons herkennen. |
| `Chores.lua` | Stapels samenvoegen, Auto Sell bij de vendor, clams openen. |
| `Stock.lua` | "Keep N" per item (`ch.stock[itemID]`): Shift + muiswiel, vendor koopt bij, bank vult aan/neemt de rest (0 = alles naar de bank), "Running low", lijstje bij het AH. |
| `Mail.lua` | Post naar alts per groep (vraag Ja/Overslaan, of "zonder vragen"). Rechtsklik bij mail of trade = alle stapels van het vakje (`MailAttachRest`, `TradeAddRest`). |
| `BlizzBagBar.lua` | WoW's eigen tassenbalk: vulbalk op de rugzakknop, andere tasvakjes + sleutelring verbergen zolang CFB dicht is (per karakter), eenmalige vraag. |
| `QuestItems.lua` | Questlog uitlezen (geen database), `ns.QuestState` per tasvak, tooltip, markering op de vakjes, altijd houden (`ch.questKeep`), herinner me volgend level (`ch.questSnooze[itemID] = level`). Geen Alt-klik meer. |
| `QuestStart.lua` | Venstertje "Quest found" met beveiligde knop (item gebruiken) bij loot die een quest start. |
| `QuestReminder.lua` | Lijstje quest-restjes: bij inloggen, en via "Leftovers: N" in de kop van de groep Quest (`ns.QuestReminderOpen`, dan ook gehouden/uitgestelde items met "Remind me"). Per item "Always keep" / "Next level", onderaan "All next level" / "Remind me later". |
| `MiniBag.lua` | Kleine tas "Recent loot": laatste N items die erbij kwamen (`ch.miniRecent`, nieuwste eerst, max 10; op = weg), open/dicht via icoontje in de grote tas + kruisje (`ch.miniOpen`), plek `DB.miniPos`, aantal `DB.miniSlots` (3-10). Eigen tasvak-knoppen `CarefreeBagMini1..10`, vooraf gemaakt. B blijft alleen de grote tas. |
| `Stats.lua` | Gebruiksstatistieken met toestemming: vraag bij de start, lokaal tellen, via verborgen kanaal naar de maker, `/cfb stats`. |
| `Options.lua` | Optievenster, minimapknop. |
| `Start.lua` | Opstarten (ADDON_LOADED, PLAYER_LOGIN: vensters bouwen, dan `ns.StartEvents()`) en `/cfb`-commando's. Andere events staan onderaan het bestand waar ze bij horen. |

## Gedeelde namen via `ns`
Zie de gedeelde basis. Waarden die later veranderen hier: `ns.DB`, `ns.main`, `ns.Refresh`, `ns.searchText`. In latere bestanden staan vaste functies bovenaan onder "uit eerdere bestanden" (`local Scan = ns.Scan`).

## Opgeslagen gegevens (`CarefreeBagDB`, account-breed)
- `chars[sleutel]`: **per karakter**. Sleutel = volledige naam + "-" + realm (Forever: "Thrall Frostwolf-Realm"; nooit alleen de voornaam, twee karakters kunnen dezelfde voornaam hebben).
  - `assign[itemID] = groepsleutel` (geleerd door slepen), `hidden[itemID]`, `seen`, `manual`
  - `cats` (eigen groepen: `key, name, preset?, mailTo?, mailAuto?`), `order`, `sort`, `collapsed`
  - `snap = { name, class, bags = {...}, bank = {...}, bagsTime, bankTime }` voor het bankpaneel/tooltip
  - `legacy = true`: oude voornaam-sleutel van vóór 1.5.0, niet tonen
- Realm kan leeg zijn bij het inloggen (Forever): `CharEntry()` maakt dan nooit een nieuwe sleutel met een geraden realm; `DB.lastRealm` = laatst bekende realm (zie 1.10.3 hieronder).
- Account-breed: `lang`, `enabled`, `autoSell`, `fixedOn` (vaste groepen aan/uit), `boeMail`, `boeMailAuto`, `maxCols`, `showSort`, `pos`, `log`, `lastError`.
- `cats`/`order`/`sort`/`assign`/`hidden` op het hoogste niveau = sjabloon van vóór 1.3.0; nieuwe karakters beginnen daarmee. Niet meer wijzigen.

## Vaste afspraken (CarefreeBag)
- **Eén bewuste uitzondering op "geen verborgen trucjes"** (Johans keuze, 2026-11-27): Shift + muiswiel op een item = "Keep N" (Stock.lua). Daarom staat het in de tooltip van elk stapelbaar item en staat het getal op het vakje.
- Voorbeeld van "eerst standaard WoW": `BagBarExpandToggle`/CVar `expandBagBar` bestaan in Forever, maar zijn onzichtbaar en klappen niets in; Edit Mode heeft bij de tassenbalk geen optie om tassen te verbergen. Dus: verbergen, niet nabouwen.
- **Elke tekst in alle 8 talen tegelijk** (en, nl + 6 in `Locales.lua`). Controle: `python3 tests/check_locales.py`.
- Gedrag dat per karakter hoort, ook echt per karakter (`CharEntry()`), nooit over `DB.chars` heen lopen om bij alle karakters iets te wissen.
- Test altijd met **twee karakters met dezelfde voornaam** als het om karakterdata gaat (Johans main en bank-alt hebben dezelfde voornaam; echte namen staan niet in de repo).
- Stijl: standaard Blizzard-rood (`RedButton`). `/reload` via de macroknop (`AskReload`).
- Menu's hangen aan `UIParent` met de klikvanger (`NewMenu`/`ShowMenu`), anders vallen ze achter vensters met `SetToplevel`.
- Teksten in het spel zijn Engels + vertalingen (code-commentaar Nederlands).

## Testen
- `lua5.1 tests/run.lua`, `python3 tests/check_locales.py` en `python3 tests/check_globals.py` (alle drie moeten slagen).
- `tests/run.lua`: alle scenario's in `tests/scenarios/`, elk in een schone omgeving met de nagebootste WoW-API (`tests/mock.lua`, `LoadAddon()` leest de `.toc`).
- Een scenario met `-- flavors: classic retail` als eerste regel draait per WoW-versie (`FLAVOR`).
- GitHub Actions draait de tests bij elke push; de release-workflow test eerst en brengt alleen uit als alles slaagt.

## Uitbrengen
0. **Een update mag nooit instellingen resetten** (Johans afspraak, 2026-11-21), tenzij het echt niet anders kan (dan in de changelog zeggen). Test `24_update_keeps_settings.lua` laadt opgeslagen gegevens van een speler (ook zonder realm) en moet slagen. Nieuwe instelling, nieuwe vraag of omzetting van oude gegevens? Zet hem in `SAVED()` en controleer hem in `KeptAll()`. Na installeren in het spel: groepen en items nog op hun plek, geen eerste-keer-vragen.
1. `CHANGELOG.md` bijwerken, `VERSION` in `Core.lua`.
   **Changelog-stijl (Johans afspraak, issue #11):** per versie eerst `### ✨ New` (wat spelers merken, belangrijkste bovenaan), dan `### 🔧 Fixes` en andere kleine wijzigingen onderaan. Elke regel begint met een emoji en een **dikgedrukte** kern van een paar woorden, daarna één of twee korte zinnen in makkelijk Engels. Geen interne namen of technische details.
2. Commit en push volgens de gedeelde basis. De changelog op GitHub/CurseForge/Wago komt uit `CHANGELOG.md` (`.pkgmeta` → `manual-changelog`), niet uit de commits.
3. GitHub-release maken met tag `vX.Y.Z` (via de browser: `releases/new?tag=vX.Y.Z&target=main&title=CarefreeBag%20X.Y.Z`).
4. De workflow test, pakt in en uploadt naar CurseForge (project 1803698) en Wago (n6VYpWNd). Controleer het log op "Success".
5. CurseForge keurt elk bestand handmatig goed (meestal binnen een paar uur).
- Releasen kan ook met alleen een tag: `git tag vX.Y.Z && git push origin vX.Y.Z` (de workflow start op elke tag). De cloud mag geen tags pushen (403).

## Stand van zaken (bijwerken na elke sessie, kort houden)
Oudere versies en naslag (promotie, projectpagina's, rewards): `GESCHIEDENIS.md`.
- **"Keep it!" (prijsvoorspelling, Invest.lua) weggehaald (2026-12-08, Johans keuze):** AH-log 30-11 → 8-12 liet zien dat de doelprijzen 2-15x te hoog waren en de helft van de items daalde. Ook uit de changelog gehaald. `DB.invest` wordt bij het laden gewist (Core.lua). Niet opnieuw bouwen zonder echte prijsdata.
- **#34 "Show stacks together" : 1.17.0 uitgebracht (2026-12-08, CurseForge + Wago "Success", CurseForge keurt nog goed; #34 gesloten; Johan: werkt in het spel).** Gebruikersverzoek. Vinkje in Advanced settings, per karakter (`ch.stacksApart = true` = uit; `ns.StacksTogether()`, Core.lua), standaard aan. Uit = elke stapel een eigen vakje in tas (`GroupItems`) én bankpaneel (snapshot onthoudt losse stapels in `r.st`; oude snapshots pas na opnieuw bezoeken). Halve stapels samenvoegen (Chores.lua) blijft. Log "stacks together: on/off", stats `sa`. Test 41 + 24.
- **#32 vaste groep "To Bank": Johan: werkt in het spel (2026-12-08); #32 gesloten. **1.18.0 uitgebracht (2026-12-08, tag `v1.18.0`, CurseForge + Wago "Success"; CurseForge keurt nog goed)**, samen met het weghalen van Keep it!.** Sleutel `toBank` (hoofdletter: botst nooit met een eigen groep `tobank` van spelers). Interview: groep standaard uit (`DB.fixedOn.toBank`, account), "Move automatically" per karakter standaard aan (`ch.bankAutoOff = true` = uit; `ns.BankAuto()`), geen handmatige knop. Verplaatsen = "Keep N"-logica (Stock.lua `Wants()`: To Bank = 0, tenzij eigen Keep N). Alleen de eigen groep `tobank` van de **maker** (stats-hash) wordt omgezet (`ns.ToBankUpgrade`, Core.lua; pas met zekere realm); bij anderen blijft hun groep. Log "to bank: ..." (reden alleen bij verandering), events "to bank: own group ...", stats `tb`/`tm`. Test 42 + 24.
- **"Nieuw"-markering = WoW's eigen rand: 1.18.1 uitgebracht (2026-12-10, CurseForge + Wago "Success", CurseForge keurt nog goed; Johan: werkt in het spel).** onze gele knipper-gloed (+ "stapel groeit"-logica) is weg uit de grote tas; `b:UpdateNewItem` doet het, weg bij aanwijzen, `ClearNew` bij sluiten. Mini bag en quest-gloed verbergen WoW's rand (`ns.HideNewLook`, Core.lua); log "recent loot: hid new-item glow (...)".
- **Recent loot "spookjes": 1.19.0 uitgebracht (2026-12-10, CurseForge + Wago "Success", CurseForge keurt nog goed).** Johan: eerste versie te vaag → icoon alpha 0.75, klein merkje linksonder, tooltip-uitleg. Interview: verkocht (vendor open) of opgebruikt = vakje blijft grijs met muntje/kruisje (`ch.miniGone[id] = {k, n, name}`, onthouden na reload) tot nieuwe loot het eruit duwt; bank/post/handel/AH/aantrekken = gewoon weg. Rechtsklik bij de vendor = terugkopen (`BuybackItem`), stats `mb`. Log "recent loot: N sold/used up ... / left your bags (reden)". Test 39 + 24.
- **Logs + stats + CurseForge bekeken (2026-12-11), **1.19.1 uitgebracht (2026-12-11, CurseForge + Wago "Success", CurseForge keurt nog goed; Johan nog te testen in het spel):**
  - Blokkade-melding krijgt context `[combat; open: vendor,...; click: ...; before: ...]` (Start.lua `BlockContext`), gaat ook zo mee in de stats; geen "free slots"-getal meer (stats tellen per unieke tekst). Aanleiding: Paco Pacoa (deDE, 1.18.0) 71× `UNKNOWN()`; bij Johan niets meer sinds 05-12.
  - Log-ruis weg: AH-regels één keer per reden in `DB.log` (niet `DB.events`), set-wissel = één regel, `pad:`-regels pas als de controller echt gebruikt wordt (`padActive`; gp=1 staat bij iedereen aan).
  - #29 één poging: B (PAD2) of controller-tasknop sluit de open tas (`ns.PadListen`, `OnGamePadButtonDown`), log "pad: button X while bag open", stats `pc`. Johans keuze: verder geen controller-werk (niet te testen). Antwoord op CurseForge geplaatst (2026-12-11): test of B nu werkt, anders "werkt niet met een controller". **Reactie afwachten**; werkt het niet, dan stoppen met controller-werk.
  - Weinig gebruikt (nu niets mee doen): zoeken, CFB-mail, Bank & alts, To Bank (bij niemand aan).
- **🖥️ Cloudwerk van 2026-12-02 nakijken** (Johans wens; daarna weghalen): commits `48594c0`/`e977721` (gamepad-logging, stats) doorlezen; in het spel `/cfb stats` toont "Gamepad: ..."; release `v1.15.3` "Success"?; cloudomgeving "ClaudeCloud" (curseforge/wago toegestaan) laten of weghalen; bericht uit #29 op CurseForge plakken. (Claude-attributie: opgelost in `ab7b12f`.)
- **Taint-blokkade (2026-12-05):** rechtsklik op questitem (Untested samples, 9437/9439) gaf `UseContainerItem` geblokkeerd; na `/reload` weer goed. Vermoeden (2×: tas voor het eerst open in combat): vakjes in combat gemaakt. Nu vooraf gemaakt (`WarmButtons`, BagWindow.lua, test 37), **Johan nog te testen**; "blocked:"-regel zegt "button made in combat". Start.lua logt bij elke blokkade een regel "taint: slot fields: ... | globals: ..." in `DB.events`: **bij de volgende keer eerst die lezen**. Zegt die "none": `/console taintLog 1` en `Logs\taint.log` (bekende route die de regel niet ziet: onze vensters in `UISpecialFrames`). Johan: na `/reload` gewoon spelen.
- **Open:** #33 (tas resizen), #31 (restock-regel korter), #28 (aanvullen niet boven N), #29, #26.
  - #29 gamepad: Johans keuze = alleen logging + WoW's eigen gamepad-stand. Log `DB.events` "pad: ..."; Johan vraagt de gebruiker na wat precies.
  - #26 Uldaman rechtsklik: **geparkeerd** (geen testitem). Werkte in Blizzards tas, niet in CFB. Verdacht: velden op de knop (`b.count`, BagWindow.lua SetupItemButton). Snelle test later: alleen CFB aan, rechtsklik op een item dat iets doet; `/console taintLog 1` → `_forever_\Logs\taint.log`.
- Nog niet gedaan: Warband-bank (retail), een verwijderd karakter uit de lijst halen.
