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
| `AuctionList.lua` | Lijstje "Running low" naast het AH: klik = zoeken (Auctionator, anders WoW), "Search all", gekocht maar nog in de post (`ch.ahMail[itemID]`), grootte na slepen `DB.ahListSize`. |
| `Mail.lua` | Post per groep (handmatig, klaarzetten of versturen). Nieuw adres begint handmatig. Rechtsklik bij mail of trade = alle stapels van het vakje (`MailAttachRest`, `TradeAddRest`). |
| `Materials.lua` | Beroepen en voorstellen voor bekende materialen per karakter. `c.professions` koppelt beroepen aan groepen, `c.materialRole` kiest bankalt of AH voor overige materialen. |
| `BlizzBagBar.lua`, `RecentMenu.lua` | Voorbeelden en balkkeuze per karakter. Aantal vakjes geldt alleen voor het losse venster. |
| `BagScroll.lua`, `CategoryBar.lua`, `CategoryPopup.lua` | Scrollen, compacte categorieën en interactieve inhoud. |
| `CategoryIcons.lua`, `CategoryIconRules.lua`, `CategoryMenu.lua` | Eenmalige suggesties, pictogramkiezer en gedeeld rechtermuisknopmenu. |
| `QuestItems.lua` | Questlog uitlezen (geen database), `ns.QuestState` per tasvak, tooltip, markering op de vakjes, altijd houden (`ch.questKeep`), herinner me volgend level (`ch.questSnooze[itemID] = level`). Geen Alt-klik meer. |
| `QuestStart.lua` | Venstertje "Quest found" met beveiligde knop (item gebruiken) bij loot die een quest start. |
| `QuestReminder.lua`, `QuestItemMenu.lua` | Bij inloggen en via Shift-rechtsklik. Blizzard-dropdown per item. `ch.questMuted[id]` = true zolang het item in de tas zit, of een tijdstip voor de eerste login na 72 uur. Oranje rand blijft. Oud uitstel tot het volgende level blijft werken. AI-vraag in `DB.aiLang` of standaard de clienttaal, onafhankelijk van de addon. |
| `MiniBag.lua` | Kleine tas "Recent loot": laatste N items die erbij kwamen (`ch.miniRecent`, nieuwste eerst, max 10; op = weg), open/dicht via icoontje in de grote tas + kruisje (`ch.miniOpen`), plek `DB.miniPos`, aantal `DB.miniSlots` (3-10). Eigen tasvak-knoppen `CarefreeBagMini1..10`, vooraf gemaakt. B blijft alleen de grote tas. |
| `Stats.lua` | Gebruiksstatistieken met toestemming: vraag bij de start, lokaal tellen, via verborgen kanaal naar de maker, `/cfb stats`. |
| `Options.lua` | Optievenster, minimapknop. |
| `Start.lua` | Opstarten (ADDON_LOADED, PLAYER_LOGIN: vensters bouwen, dan `ns.StartEvents()`) en `/cfb`-commando's. Andere events staan onderaan het bestand waar ze bij horen. |

## Gedeelde namen via `ns`
Zie de gedeelde basis. Waarden die later veranderen hier: `ns.DB`, `ns.main`, `ns.Refresh`, `ns.searchText`. In latere bestanden staan vaste functies bovenaan onder "uit eerdere bestanden" (`local Scan = ns.Scan`).

## Opgeslagen gegevens (`CarefreeBagDB`, account-breed)
- `chars[sleutel]`: **per karakter**. Sleutel = volledige naam + "-" + realm (Forever: "Thrall Frostwolf-Realm"; nooit alleen de voornaam, twee karakters kunnen dezelfde voornaam hebben).
  - `assign[itemID] = groepsleutel` (geleerd door slepen), voor losse dubbele exemplaren eerst `assign["guid:" .. itemID .. ":" .. guid]` of bij ontbrekende GUID de itemstring. `hidden[itemID]`, `seen`, `manual`
  - `cats` (eigen groepen: `key, name, preset?, mailTo?, mailMode?`), `order`, `sort`, `collapsed`, `hiddenGroups`
  - `snap = { name, class, bags = {...}, bank = {...}, bagsTime, bankTime }` voor het bankpaneel/tooltip
  - `legacy = true`: oude voornaam-sleutel van vóór 1.5.0, niet tonen
- Realm kan leeg zijn bij het inloggen (Forever): `CharEntry()` maakt dan nooit een nieuwe sleutel met een geraden realm; `DB.lastRealm` = laatst bekende realm (zie 1.10.3 hieronder).
- Account-breed: `lang`, `enabled`, `autoSell`, `fixedOn` (vaste groepen aan/uit), `boeMail`, `boeMailAuto`, `maxCols`, `maxViewH`, `pos`, `log`, `lastError`.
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
- Voer na elke codewijziging vóór afronding vanuit de projectmap `node tools/test-local.js` uit. Onderzoek fouten, test opnieuw na herstel en meld de uitslag. Benoem ook welke visuele controles in WoW nog openstaan.
- Fengari staat op Johans Windows-pc in `tools/.test-runtime/` en werkt offline. Bij een nieuwe checkout installeert het script Fengari automatisch met eenmalige internettoegang. De runtime blijft buiten Git en de release. De onderstaande Lua 5.1- en Python-controles draaien in CI.
- `lua5.1 tests/run.lua`, `python3 tests/check_locales.py` en `python3 tests/check_globals.py` (alle drie moeten slagen).
- `tests/run.lua`: alle scenario's in `tests/scenarios/`, elk in een schone omgeving met de nagebootste WoW-API (`tests/mock.lua`, `LoadAddon()` leest de `.toc`).
- Een scenario met `-- flavors: classic retail` als eerste regel draait per WoW-versie (`FLAVOR`).
- GitHub Actions draait de tests bij elke push; de release-workflow test eerst en brengt alleen uit als alles slaagt.

## Uitbrengen
Bij CarefreeBag omvat ‘rond af’ ook publiceren op CurseForge en Wago volgens `.claude/rond-af.md`, tenzij Johan anders vraagt.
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
- **1.30.0 · dubbele uitrusting** · Review verwerkt. Scenario 57 test slepen, sorteren, terug uit de bank, vakwissels, twee karakters en ontbrekende GUID. Controleer in Forever met twee Bracers of Valor of alleen de gesleepte naar AH gaat en de andere na heropenen in Tankgear blijft. Bij identieke links zonder GUID slaat de addon de verplaatsing over. Stapels en verbergen blijven per itemnummer.
- **Volgende chat · punt 45** · Lees stap 5 in `.github/PLAN.md`. Eerst foutregistratie bij blokkades, trage tas en ontbrekende oranje questrand bespreken, daarna feedback vanuit het spel. De reden per questitem ontbreekt in het opgeslagen log.
- **1.30.0-dev** · De min klapt de groep ter plekke in (`folded`). Bestaande iconen blijven op de snelbalk (`collapsed`, eigen `quickOrder`). Klik zet één venster vast. Sleep categorieën in beide richtingen. Zoeken opent treffers tijdelijk. Rechtsklik op het oog om verborgen groepen te herstellen. Rechtsklik op een eigen groep of To Bank voor bankoverdracht. Groepstitel telt echte tasvakjes en is na 150 ms ingedrukt houden te slepen.
- **Ontwerppaneel** · Alleen in -dev, onder Advanced settings > Developer. Na een bewuste keuze via Set as release defaults schrijft WoW de selectie in devRelease bij /reload of uitloggen. Controleer vóór de tests voor een push of release met `node tools/design-defaults.js "<pad naar WTF/Account/.../SavedVariables/CarefreeBag.lua>"`. Neem de bevestigde waarden over met `--apply`. Neem nooit losse experimenten uit devStyle of devPresets over.
- **Volgende stap** · Johan kan via het ontwerppaneel de startwaarden finetunen. Bij bankoverdracht wordt per exemplaar de categorie gecontroleerd. De regressietest met een gebonden helm en een BoE-helm met hetzelfde ID gebruikt een nagebootste bank.
- **Later** · Het CFB-icoon uit het spel ook buiten WoW gebruiken. De goudtooltip uitbreiden met informatie en waarde.
- **Tests** · 73 lokale testruns geslaagd. 1.30.0-dev op de laptop geïnstalleerd, hashes ok. De onderkant van de tas blijft bij heen en terug slepen op dezelfde hoogte.
- **Controle** · Onafhankelijke review verwerkt. In Forever Camp + pot via het oog hersteld, naar de snelbalk en terug gesleept, gezocht op potion en gewist. Sleutelring vastgezet en buiten het venster gesloten. DPS Gear opende met een drankje aan de muis en kreeg een gouden rand. Nog visueel controleren tijdens slepen of de invoeglijn en de tussenruimte duidelijk genoeg zijn. Ontwerppaneel via de instellingen geopend, transparantie bekeken, Camp + pot met 50 ms gesleept, via pijl teruggezet, 150 ms hersteld. Alleen naar main, geen release gevraagd.
- **Post** · Controleer de envelop met verbodsteken, vraagteken en groene pijl. Een andere ontvanger moet handmatig beginnen. Controleer bij Shift + rechtsklik op twee verschillende questitems of de gekozen questdetails verschijnen.
- **Beroepen** · Nieuwe installaties wachten twee uur speeltijd. Bestaande eigen indelingen en oude uitgestelde vragen blijven stil. Nieuwe beroepen kunnen een voorstel krijgen. Later beslissen geldt 72 uur, kruisje en Escape stoppen die vraag per karakter. Controleer in Forever de volgende login met Mining en Skinning, Escape, bankbezoek, vriendensuggesties en de indeling van materialen en groene BoE’s.
- **Daarna** · Stap 1d eerst bespreken. Welke instellingen mogen alts overnemen, vooral voor post en automatische acties? De uitschakelbare groepsherinnering bij minder dan 10% vrije tasruimte vanaf drie spelers staat in stap 2 van .github/PLAN.md.
- **Geparkeerd** · Groep aanmaken vanuit de tas, resterende speltests van bank en alts, de eerste chatmelding en P1-opnames.
- Test in Forever na `/reload` de Flask of Mystery Goo bij terugkeer naar Donova. Verwacht actief of onbekend, geen oranje rand, geen opruimadvies. Sluit #35 na bevestiging door Johan.
- Test nog post naar een eigen alt, met name meerdere brieven en het stoppen van de wachtrij. Automatische verkoop- en bankbestemmingen voor eigen groepen zijn voor later.
- **Stapel vast bij de bank: in 1.19.2 (2026-12-16; Johan: ga ervan uit dat het werkt, niet getest ná het versturen van post):** na het mailen blijft `SendMailFrame:IsShown()` waar, ook met de mailbox dicht. Rechtsklik bij de bank stopte de tweede stapel (Dark Iron Residue, 18945) dan in een onzichtbare mail en die bleef op slot, ook na `/reload`. Nu `SendTabOpen()` in Mail.lua (test 17). Een bestaand slot gaat pas weg als WoW helemaal opnieuw start. Log: `not added, mailbox is closed` = de fix greep in; `waiting for locked item <id>` = er zit toch iets vast.
- **Verdwenen item (2026-12-13, in 1.19.2; GEPARKEERD tot Johan het in het spel test):** Alcaz Willcrusher (276732) gewonnen met need om 09:23:06, 13 s later weg zonder vendor/bank/handel/aantrekken; geen log zei hoe (CarefreeChat-log had de roll). Nu logt MiniBag.lua `destroyed: [naam] after WoW's question / no question (by Addon/Bestand)` en `gear: on ... | off ...` (één regel per wissel); spookje zegt dan "destroyed". Bij een volgende verdwijning: `grep "destroyed:\|gear:"` in de log.
- **🖥️ Cloudwerk van 2026-12-02 nakijken** (Johans wens; daarna weghalen): commits `48594c0`/`e977721` (gamepad-logging, stats) doorlezen; in het spel `/cfb stats` toont "Gamepad: ..."; release `v1.15.3` "Success"?; cloudomgeving "ClaudeCloud" (curseforge/wago toegestaan) laten of weghalen. (Claude-attributie: opgelost in `ab7b12f`.)
- **Taint-blokkade (2026-12-05):** rechtsklik op questitem (Untested samples, 9437/9439) gaf `UseContainerItem` geblokkeerd; na `/reload` weer goed. Vermoeden (2×: tas voor het eerst open in combat): vakjes in combat gemaakt. Nu vooraf gemaakt (`WarmButtons`, BagWindow.lua, test 37); log 11-12: bij Johan geen blokkade meer sinds 05-12; "blocked:"-regel zegt "button made in combat". Start.lua logt bij elke blokkade een regel "taint: slot fields: ... | globals: ..." in `DB.events`: **bij de volgende keer eerst die lezen**. Zegt die "none": `/console taintLog 1` en `Logs\taint.log` (bekende route die de regel niet ziet: onze vensters in `UISpecialFrames`). Johan: na `/reload` gewoon spelen.
- **#29 gamepad gesloten** · Antwoord op CurseForge al geplaatst, geen verder controllerwerk. Details in `GESCHIEDENIS.md` (1.19.1).
  - #26 Uldaman rechtsklik: **geparkeerd** (geen testitem). Werkte in Blizzards tas, niet in CFB. Verdacht: velden op de knop (`b.count`, BagWindow.lua SetupItemButton). Snelle test later: alleen CFB aan, rechtsklik op een item dat iets doet; `/console taintLog 1` → `_forever_\Logs\taint.log`.
- Nog niet gedaan: Warband-bank (retail), een verwijderd karakter uit de lijst halen.
