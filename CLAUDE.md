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
| `Invest.lua` | "Keep it!" in de tooltip + vaste groene rand op het vakje (`ns.InvestMark`; quest-markering gaat voor), alleen Forever: lijst met verwachte prijzen per moment (`MOMENTS`, `ITEMS`), factor t.o.v. AH/vendor, `ns.InvestAdvice`/`ns.InvestLine`. |
| `Mail.lua` | Post naar alts per groep (vraag Ja/Overslaan, of "zonder vragen"). |
| `BlizzBagBar.lua` | WoW's eigen tassenbalk: vulbalk op de rugzakknop, andere tasvakjes + sleutelring verbergen zolang CFB dicht is (per karakter), eenmalige vraag. |
| `QuestItems.lua` | Questlog uitlezen (geen database), `ns.QuestState` per tasvak, tooltip, markering op de vakjes, altijd houden (`ch.questKeep`), herinner me volgend level (`ch.questSnooze[itemID] = level`). Geen Alt-klik meer. |
| `QuestStart.lua` | Venstertje "Quest found" met beveiligde knop (item gebruiken) bij loot die een quest start. |
| `QuestReminder.lua` | Lijstje quest-restjes: bij inloggen, en via "Leftovers: N" in de kop van de groep Quest (`ns.QuestReminderOpen`, dan ook gehouden/uitgestelde items met "Remind me"). Per item "Always keep" / "Next level", onderaan "All next level" / "Remind me later". |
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
- **🖥️ EERST op de desktop: cloudwerk van 2026-12-02 nakijken** (Johans wens; daarna dit blok weghalen):
  1. Commits `48594c0` en `e977721` (gamepad-logging, statistieken, versie 1.15.3) doorlezen: klopt het, geen onnodige complexiteit?
  2. In het spel met 1.15.3: tas open/dicht zoals altijd, geen nieuwe meldingen/vragen, instellingen behouden, `/cfb stats` toont de regel "Gamepad: ...".
  3. Is de release `v1.15.3` gemaakt en staat "Success" in het log?
  4. Die twee commits hebben `Co-Authored-By: Claude` (cloud volgt jouw pc-instelling niet) en auteur "Claude". Beslissen: instelling in de repo zetten?
  5. Cloudomgeving "ClaudeCloud" mag nu `www.curseforge.com` en `addons.wago.io` (werkte niet door Cloudflare): laten staan of weghalen?
  6. Bericht aan de gebruiker in issue #29 plakken op CurseForge.
- **Offhand (2026-12-03):** Johan speelt op ZOLDER met de addon Offhand (2 schermen). CFB werkt er goed mee (Johan, in het spel). `CHANGELOG.md` heeft al een kop `1.15.4` met die regel; `VERSION` is nog 1.15.3. Gaat mee met de volgende release, geen eigen release nodig.
- **Tassen + bind-vraag (2026-12-04, op `main`, nog niet uitgebracht, nog niet in het spel getest):** log 11:35: reagent bag 254079 (BoE, van het AH) → vak 5 "stopped": WoW vraagt bij een BoE-tas "Bind to you?" (`EQUIP_BIND_CONFIRM`) en onze `ClearCursor()` direct na `PutItemInBag` annuleerde dat. Nu wacht BagSwap.lua op het antwoord (`job.askBind`); Nee of geweigerd = die tas deze sessie niet meer vanzelf (`skipAuto`), dan volgende tas. Log: "bag swap: WoW asks to bind ...", "WoW says: ...", "not tried again automatically (...)". Test 36. Changelog staat onder 1.15.4.
- **Open na 2026-12-01:** #31 (restock-regel korter), #28, #29, #26.
  - #29 (2026-12-02): gebruiker vraagt gamepad-ondersteuning, "tas sluiten is lastig". Versie/ConsolePort/wat precies: Johan vraagt het na. Johans keuze: alleen logging + WoW's eigen gamepad-stand, niets nabouwen. In 1.15.3: `ns.NotePadState`/`ns.NotePad` (Blizzard.lua) loggen alleen met gamepad of ConsolePort: `DB.events` "pad: gamepad on/off, ConsolePort ..., pad buttons for bags: ..." en "pad: open/close: <reden>" (zonder reden = Escape/menu). Bij `GAME_PAD_ACTIVE_CHANGED` knoppen opnieuw koppelen. Statistieken (alleen bij "Help improve", geen nieuwe vraag, Johans keuze): O-regel `gp`/`cp`/`pb`, F-regel `po/pk/px/pw/pe`, regel "Gamepad: ..." in `/cfb stats`. Bericht aan de gebruiker staat in #29 (Johan plakt het thuis). CurseForge-reacties zijn niet te lezen vanuit de cloud (Cloudflare).
  - #30: log (2026-12-01) bevestigt het: item 279960 stond onder "Naam-" (oud, bags 21-11) en "Naam-Realm". Op `main` (nog niet uitgebracht): `ns.StaleKey` (Data.lua) verbergt een "Naam-"-kopie die niet nieuwer is dan een "Naam-Realm"-sleutel (tooltip + bankpaneel), niets gewist; tooltip is nu subtiel en grijs ("+4 in bank", "+5 on Naam (bank)"). Log: `DB.events` "owners: old copy not shown". Johan: werkt in het spel (2026-12-01), #30 gesloten. In 1.15.3.
- **1.15.2 uitgebracht (2026-12-01, tag `v1.15.2`; Johan: werkt in het spel):** Auctionator (v357) kijkt alleen naar het soort item en toonde "Auction" op soulbound BoE-gear. CFB wikkelt `Auctionator.Tooltip.AddAuctionTip/MeanTip/AgeTip` in (`Data.lua`) en slaat ze over op onze tasvakjes als `ns.NoAH` (Johans keuze, 2026-12-01). Log: `DB.events` "ah: Auctionator ...".
- **1.15.1 uitgebracht (2026-12-01, tag `v1.15.1` op 79216ef, CurseForge + Wago "Success"; CurseForge keurt nog goed):** wat niet op het AH kan (`ns.NoAH` in `Data.lua`: gebonden, quest, account-gebonden, loot die bij oppakken bindt) krijgt geen verkoopregel, "Keep it!" of groene rand; sorteren en "Bags full" rekenen dan met de vendorprijs (Johans keuze na interview; ongebonden BoE houdt het advies). In het spel nog testen. Let op: ook een ongebonden item met quest-vlag telt als niet te veilen. Log: `DB.events` "ah: no sell advice ...".
- **1.15.0 uitgebracht (2026-11-30, tag `v1.15.0` op 66cb7f2, release-workflow geslaagd, CurseForge + Wago "Success"; CurseForge keurt nog goed).** "Keep it!"-tooltip + vaste groene rand op het vakje (issue #27 gesloten: Johan vond het goed in het spel). De vier nieuwe ID's nog niet in de log nagekeken (`DB.events` "invest: ..."). Na een week: SavedVariables lezen en voorspelling vergelijken met echte AH-prijzen (`DB.invest`; uitleg in `GESCHIEDENIS.md`). Auctionator offline lezen: `AUCTIONATOR_PRICE_DATABASE` = CBOR-teksten per realm, sleutel = itemID, `m` = laagste prijs.
- **2026-11-29:** issues #22-#25 gesloten (Johan: afronden). **Open: #26** (Uldaman: rechtsklik op items om te combineren doet niets). Johans eis: een item aanklikken werkt gewoon, niet alleen deze twee.
  - Log 27-11 21:01 (rond 1.14.1): `blocked: UseContainerItem()` na RightButton op item 7741 en 7740, niet wachtend op doel, geen clam. Het weghalen van `self.count` uit PreClick was dus niet genoeg.
  - Blizzards code (Gethe/wow-ui-source, branch `forever` = gametype camelot, `Mainline/ContainerFrame.lua`): in het rechtsklikpad geen veld gezien dat CFB op de knop schrijft (`GetBagID` leest `self.bagID`, die zet CFB niet). Oorzaak **niet** gevonden; niet blind repareren.
  - **GEPARKEERD (2026-12-02, Johan):** Johan heeft de Uldaman-staff niet meer, dus geen testitem. Wel bevestigd: staff werkte in Blizzards tas, niet in CFB (dus onze code). Met `taintLog 1/2` en klikken + reload kwam er geen `taint.log` en geen "blocked" in `DB.events`. "How to Make Friends" is waarschijnlijk niet leesbaar (geen "Right Click to Read" in de tooltip): geen testgeval. Snelle test voor later: alleen CFB aan, rechtsklik op een item dat iets doet. Blizzard-code (`ContainerFrameItemButton_OnClick`) is gewone Lua; verdacht: velden die wij op de knop zetten (`b.count`, BagWindow.lua SetupItemButton).
  - Eerdere stap: Johan typt in het spel `/console taintLog 1`; komt de blokkade terug, dan `/reload` en `_forever_\Logs\taint.log` lezen (noemt de besmette variabele). Op 29-11 stond taintLog nog uit.
- Nog niet gedaan: Warband-bank (retail), een verwijderd karakter uit de lijst halen.
