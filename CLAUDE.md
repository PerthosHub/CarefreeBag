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
| `Stock.lua` | "Keep N" per item (`ch.stock[itemID]`): Shift + muiswiel, vendor koopt bij, bank vult aan/neemt de rest (0 = alles naar de bank), "Running low" in de chat. |
| `AuctionList.lua` | Lijstje "Running low" naast het AH: klik = zoeken (Auctionator, anders WoW), "Search all", gekocht maar nog in de post (`ch.ahMail[itemID]`), plek na slepen `DB.ahListPos`. |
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
- Account-breed: `lang`, `enabled`, `autoSell`, `fixedOn` (vaste groepen aan/uit), `boeMail`, `boeMailAuto`, `maxCols`, `maxViewH`, `showSort`, `pos`, `log`, `lastError`.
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
- Lokaal op Windows: `node tools/test-local.js` (fengari, geen Lua nodig; de vertaal- en globals-check draaien dan in de CI).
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
- **⚠️ REMINDER volgende chat (desktop ZOLDER, 2026-12-19): Johan moet nog testen vóór de release van 1.20.0.** Meld dit meteen aan het begin van de chat. Nog niet getest: (2) de tas groter slepen rechtsonder, en AH-lijstje deel 2 (a)-(e). Shift + scrollen (7) werkt (log 20-12). Eerst `git pull` + `tools\install.ps1`. Na de test: log lezen (`grep "ah list: keep\|resize:"`), dan `VERSION` naar 1.20.0, uitbrengen, #31 en #33 sluiten.
- **▶️ HIER VERDER: 1.20.0 in opbouw (2026-12-16, op main, niet uitgebracht; deels getest, zie "Johan test"):**
  - #31 tooltip kort: `ns.TipBrand()` (Data.lua) geeft "CFB:", met Shift "CarefreeBag:" + de hele zin. Quest- en lootregels beginnen nog met "CarefreeBag:".
  - #33 slepen rechtsonder (`CarefreeBagResizeGrip`, BagWindow.lua): breedte = `DB.maxCols`, hoogte = maximum `DB.maxViewH` (nil = vanzelf, tot 80%; ook weer nil als je hem zo groot sleept dat alles past). Log "resize: ...". Test 44.
  - AH-lijstje (`AuctionList.lua`, interview 2026-12-16): los venster naast het AH (naast `CarefreeBuddyShopping` als die open is), altijd in beeld, na wegklikken volgende bezoek weer open; de chatregel is weg. Kopen telt via `COMMODITY_PURCHASE_SUCCEEDED` / `AUCTION_HOUSE_PURCHASE_COMPLETED`, de mailbox telt daarna wat er echt in zit (oude AH: alleen de mailbox). Log 18-12 (Forever): shown, search (Auctionator), bought, "no longer in the mail" werken allemaal. Test 45.
  - **Shift + muiswiel in het AH-lijstje (gebouwd 2026-12-18, interview zelfde dag):** Keep N veranderen via `ns.StockStep` (Stock.lua, zelfde stappen als de tas: … 1 → 0 → uit). Veranderde items (`touched`) blijven staan tot het venster dicht gaat; volgorde ligt vast zolang het open is (`order`), zodat er niets onder de muis wegschuift. 0 of uit: grijs + doorgestreept, rechts "bank"/"off", regeltje "Not on this list next time."; terugscrollen zet hem weer aan. Volgende bezoek weg. Uitleg in tweede grijze regel bovenaan én in de itemtooltip. Vendor-items niet meer weglaten: grijs regeltje "Also sold by a vendor" (`DB.vendorItems`; pas na één vendorbezoek bekend). Log "ah list: keep <id> = <n|off>". Test 45.
  - **AH-lijstje deel 2 (interview + gebouwd 2026-12-20, test 45 + 24):** Shift + scrollen getest en werkt (log 20-12 "ah list: keep ..."). Gebouwd:
    - Achtergrond dicht (niet doorzichtig), **alleen** dit venster; andere CFB-vensters blijven zoals ze zijn.
    - Groep onderaan **"Enough (N)"**, uitklapbaar (klik op de kop), open/dicht onthouden (eerste keer dicht). Erin: genoeg in je tas (20/20 of meer) én gekocht-in-de-post (groen). Bovenaan alleen wat je nog moet kopen. Uitgezet (0/uit) blijft grijs onderaan tot het venster dicht gaat.
    - Niets tekort maar wel Keep N-items: venster opent tóch, met alleen de groep (dus geen "not shown: nothing low" meer zolang er Keep N > 0 is).
    - Te lang: scrollen in het venster (gewoon muiswiel; Shift + wiel blijft het aantal). Sleephoek rechtsonder om de grootte aan te passen (grootte onthouden).
    - Verslepen mag, maar **elk AH-bezoek opent hij weer naast het AH** (`DB.ahListPos` niet meer gebruiken).
    - Log: "ah list: Enough opened/closed", "ah list: resized to WxH", "ah list: moved (this visit)", "shown: ... (Enough open/closed)", "not shown: no items with Keep N".
    - Groep vast voor items die je dit bezoek veranderde (`sect`), anders schuift er iets onder de muis weg.
    - **Johan test:** (a) achtergrond dicht; (b) Elixir of Greater Agility 20/20 onder "Enough", kop klikken open/dicht, na `/reload` onthouden; (c) iets kopen: regel gaat naar Enough; (d) hoek rechtsonder slepen, muiswiel scrollt, Shift + wiel verandert het aantal; (e) venster verslepen, AH dicht en open: weer naast het AH.
  - Bekend en klein (review 16-12, bewust gelaten): mailbox dicht vóór WoW de post bijwerkt = "in your mail" blijft staan tot het volgende mailboxbezoek.
  - **Johan test** (log 18-12: 3-6 gezien en goed; 1, 2 en 7 nog niet in de log; Johan 19-12: "lijkt te werken")**:** (1) tooltip met en zonder Shift; (2) tas slepen rechtsonder, hoek linksboven blijft staan, na `/reload` zelfde grootte; (3) vendor met reagents openen, dan het AH: lijstje naast Buddy, vendor-items met "Also sold by a vendor" (Symbol of Divinity); (4) klik op item, "Search all"; (5) iets kopen: regel groen "in your mail"; (6) post ophalen: regel weg; (7) Shift + scrollen op een regel: getal verandert, onder 0 grijs doorgestreept "off", terugscrollen = weer aan; AH dicht en open: item weg.
  - **Claude daarna:** log lezen (`grep "ah list:\|resize:"`: is (2) tas slepen gebruikt, en (a)-(e) hierboven?), `lastErrorTime` nakijken. Goed? `VERSION` naar 1.20.0, uitbrengen, #31 en #33 sluiten.
- Kort: "Keep it!" weg (niet opnieuw bouwen zonder echte prijsdata), 1.17.0-1.19.0 uitgebracht en werken; details in `GESCHIEDENIS.md`.
- **Logs + stats + CurseForge bekeken (2026-12-11), 1.19.1 uitgebracht (2026-12-11, CurseForge + Wago "Success", CurseForge keurt nog goed; Johan nog te testen in het spel):**
  - Blokkade-melding krijgt context `[combat; open: vendor,...; click: ...; before: ...]` (Start.lua `BlockContext`), gaat ook zo mee in de stats; geen "free slots"-getal meer (stats tellen per unieke tekst). Aanleiding: Paco Pacoa (deDE, 1.18.0) 71× `UNKNOWN()`; bij Johan niets meer sinds 05-12.
  - Log-ruis weg: AH-regels één keer per reden in `DB.log` (niet `DB.events`), set-wissel = één regel, `pad:`-regels pas als de controller echt gebruikt wordt (`padActive`; gp=1 staat bij iedereen aan).
  - #29 één poging: B (PAD2) of controller-tasknop sluit de open tas (`ns.PadListen`, `OnGamePadButtonDown`), log "pad: button X while bag open", stats `pc`. In 1.19.2: controller-tasknop opende de tas meteen weer, ook bij het loslaten (`ns.padClosedAt`, alleen voor de tasknop), stats-tekst zonder seconden. Onzeker: gaan andere controllerknoppen door naar WoW terwijl de tas open is? De log zegt het. Johans keuze: verder geen controller-werk (niet te testen). Antwoord op CurseForge geplaatst (2026-12-11): test of B nu werkt, anders "werkt niet met een controller". **Reactie afwachten**; werkt het niet, dan stoppen met controller-werk.
  - Weinig gebruikt (nu niets mee doen): zoeken, CFB-mail, Bank & alts, To Bank (bij niemand aan).
- **Stapel vast bij de bank: in 1.19.2 (2026-12-16; Johan: ga ervan uit dat het werkt, niet getest ná het versturen van post):** na het mailen blijft `SendMailFrame:IsShown()` waar, ook met de mailbox dicht. Rechtsklik bij de bank stopte de tweede stapel (Dark Iron Residue, 18945) dan in een onzichtbare mail en die bleef op slot, ook na `/reload`. Nu `SendTabOpen()` in Mail.lua (test 17). Een bestaand slot gaat pas weg als WoW helemaal opnieuw start. Log: `not added, mailbox is closed` = de fix greep in; `waiting for locked item <id>` = er zit toch iets vast.
- **Verdwenen item (2026-12-13, in 1.19.2; GEPARKEERD tot Johan het in het spel test):** Alcaz Willcrusher (276732) gewonnen met need om 09:23:06, 13 s later weg zonder vendor/bank/handel/aantrekken; geen log zei hoe (CarefreeChat-log had de roll). Nu logt MiniBag.lua `destroyed: [naam] after WoW's question / no question (by Addon/Bestand)` en `gear: on ... | off ...` (één regel per wissel); spookje zegt dan "destroyed". Bij een volgende verdwijning: `grep "destroyed:\|gear:"` in de log.
- **🖥️ Cloudwerk van 2026-12-02 nakijken** (Johans wens; daarna weghalen): commits `48594c0`/`e977721` (gamepad-logging, stats) doorlezen; in het spel `/cfb stats` toont "Gamepad: ..."; release `v1.15.3` "Success"?; cloudomgeving "ClaudeCloud" (curseforge/wago toegestaan) laten of weghalen; bericht uit #29 op CurseForge plakken. (Claude-attributie: opgelost in `ab7b12f`.)
- **Taint-blokkade (2026-12-05):** rechtsklik op questitem (Untested samples, 9437/9439) gaf `UseContainerItem` geblokkeerd; na `/reload` weer goed. Vermoeden (2×: tas voor het eerst open in combat): vakjes in combat gemaakt. Nu vooraf gemaakt (`WarmButtons`, BagWindow.lua, test 37); log 11-12: bij Johan geen blokkade meer sinds 05-12; "blocked:"-regel zegt "button made in combat". Start.lua logt bij elke blokkade een regel "taint: slot fields: ... | globals: ..." in `DB.events`: **bij de volgende keer eerst die lezen**. Zegt die "none": `/console taintLog 1` en `Logs\taint.log` (bekende route die de regel niet ziet: onze vensters in `UISpecialFrames`). Johan: na `/reload` gewoon spelen.
- **Open:** #33 en #31 (gebouwd, zie 1.20.0; sluiten na Johans test), #29, #26.
  - #29 gamepad: zie 1.19.1 hierboven (wachten op de speler).
  - #26 Uldaman rechtsklik: **geparkeerd** (geen testitem). Werkte in Blizzards tas, niet in CFB. Verdacht: velden op de knop (`b.count`, BagWindow.lua SetupItemButton). Snelle test later: alleen CFB aan, rechtsklik op een item dat iets doet; `/console taintLog 1` → `_forever_\Logs\taint.log`.
- Nog niet gedaan: Warband-bank (retail), een verwijderd karakter uit de lijst halen.
