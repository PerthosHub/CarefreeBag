# CarefreeBag · Plan voor de eerste speelervaring en groei

**Less bag management. More adventure.**

Een casual speler opent met B een vertrouwde tas, vindt zijn spullen en kan verder spelen. Wie later werk wil besparen, leert CarefreeBag één keer waar een item hoort of wat ermee moet gebeuren. Ook een leveler met kleine tassen en een speler met meerdere alts hebben daar direct iets aan.

**Stand op 30 december 2026** · Vervolg 1a gebouwd en op de laptop geïnstalleerd als 1.28.0-dev (hashes ok). Lokaal 61 testruns met 2.107 controles geslaagd. De vier voorbeeldvragen zijn verwijderd uit de addon. Volgende stap is de categorieën in Forever controleren. De uitlijning van 1c is goedgekeurd. Eerdere speltests van 1a en 1b en de P1-opnames blijven geparkeerd.

## Route en voortgang

| Stap | Wat de speler merkt | Tegelijk op de addonpagina |
|---|---|---|
| 1a | Lege en verborgen groepen, categorieknoppen en uitklappen (speltest open) | P1 · Eerste indruk en voor/na-opname |
| 1b–1d | Passende indeling vanaf de eerste B, ook op een alt | P2 · Eén keer slepen en opnieuw looten |
| 2 | Rust bij een volle tas en controle bij de vendor | P3 · Loot vergelijken en rommel verkopen |
| 3 | Zelf ontdekken, hulp op het juiste moment | P4 · Verbergen, inklappen en voorraad beheren |
| 4 | Terugkerend werk eenvoudig automatiseren | P5 · Een rondje door de stad |
| 5 | Makkelijk feedback geven | P6 · Feedbacklinks en ondersteuning |
| 6 | Een betrouwbare ervaring op meer clients | Resultaten per client en bijgewerkte demonstraties |

Een vakje betekent dat het werk inclusief controle klaar is. Bestaand gedrag is het vertrekpunt. **Voorstel** en **open** markeren keuzes die nog getoetst of besproken moeten worden. Werk na elke stap de vakjes, bevindingen en eerstvolgende actie hier bij.

## 1 · De eerste vijf minuten

### 1a · Vervolg na 1.27.0 · Categorieën zichtbaar en herkenbaar houden

Open groepen blijven volledig zichtbaar. Tijdens het slepen staat de plus in de kopregel. Bij een item uit je tas licht de hele andere groep goud op en kun je het overal binnen de rand neerzetten. De bron behoudt de eigen itemknoppen voor handmatig sorteren. Lege groepen en volle rijen krijgen geen extra rij. Verbergen gaat via rechtsklik op de titel of het icoon, terughalen via rechtsklik op het oog. Sorteren gaat via de knop rechts op de groepsregel, buiten het rechtsklikmenu.

- [x] Klik op een ingeklapt categorie-icoon om de groep uit te klappen. Houd de onderrand van het tasvenster op zijn plek en laat het venster naar boven groeien.
- [x] Laat een gouden WoW-rand rond de titel en alle items van de uitgeklapte categorie kort oplichten en vervagen.
- [x] Dim alleen lege ingeklapte groepen op de onderste balk. Laat ze op hun eigen plek staan. Houd de gekozen in- of uitgeklapte stand vast als het laatste item verdwijnt, bijvoorbeeld bij het wisselen van uitrustingsset.
- [x] Laat de speler een categorie expliciet verbergen. Toon die alleen tijdens het slepen als bestemming. Verberg haar weer na neerzetten of annuleren.
- [x] Zet het categorie-icoon vóór de titel. Toon het minnetje, sorteren en post alleen bij een lege cursor boven de hele zichtbare categorie, inclusief items en tussenruimte. Reserveer links ruimte voor het minnetje zodat icoon en titel op hun plek blijven.
- [x] Klik op het icoon van een open groep om het te wijzigen. Bij aanwijzen verschijnt een veer. De groepsnaam heeft geen tooltip.
- [x] Stel de ontvanger en verzendwijze in via de mailbox op de groepsregel. Bij aanwijzen toont handmatig een halfdoorzichtige mailbox, klaarzetten een volle mailbox en automatisch verzenden ook een gouden A. In rust zijn alle drie verborgen.
- [x] De gouden A blijft. Lege ingeklapte groepen blijven gedimd op hun vaste plek, ook als de muis buiten de tas staat (#38 gesloten).
- [ ] Controleer de schaduw boven de voetregel met en zonder scrollen en de leesbaarheid van bedragen op 85,5% van de oorspronkelijke grootte.
- [x] Gebruik linksboven het CFB-logo met de gouden C op de buidel.
- [ ] Controleer in Forever het logo, de veer en de drie mailboxstanden. Controleer ook met een uitrustingswissel, een volle tas en een smal venster. Test ook slepen naar een verborgen groep en annuleren.

#### Oorspronkelijke stap 1a · Geen lege categorieën in beeld

- [x] Leg eerst vast wat een nieuw en een bestaand character nu zien in de nagebootste WoW-API.
- [ ] Maak met dezelfde inventaris een opname van de standaardtassen en CarefreeBag in WoW Forever voor P1.
- [x] Verberg een lege groep volledig, ook het ingeklapte icoon. Laat de groep bij het eerste zichtbare item terugkeren op de onthouden plek en in de gekozen in- of uitgeklapte stand. Bewaar naam, regels en instellingen.
- [x] Toon tijdens slepen ook lege, geldige bestemmingen. Na neerzetten of annuleren verdwijnt de tijdelijke weergave. Beheer blijft bereikbaar via Opties → Groepen.
- [x] Aangepast na de speltest van 1b. Lege bestemmingen verschijnen tijdens slepen als compacte iconen achter de bestaande iconen, in hun onderlinge volgorde. Gevulde groepen houden hun stand.
- [x] Test in de nagebootste WoW-API nieuw item, laatste item weg, alles verborgen, opnieuw tonen, slepen en annuleren, zoeken, sleutelring, heropenen en opnieuw inloggen. Een zoekfilter mag de opgeslagen indeling nooit wijzigen.
- [ ] Controleer in WoW Forever met volle en smalle vensters, ook slepen vanuit een ingeklapte groep en annuleren buiten de tas.

**Nulmeting 1.22.1** · Scenario 49 met zes Linen Cloth en één Hearthstone. Nieuw karakter met B ziet zeven koppen, alleen Professions en Other bevatten items. Bestaand karakter met eigen volgorde en twee ingeklapte groepen ziet zes koppen en twee iconen, alleen Other en het icoon Professions bevatten items. De lege sleutelring blijft al weg. `FrozenCells` onthoudt de plek van een verdwenen item zonder het vakje mee te tellen. Opties → Groepen gebruikt de volledige lijst, los van de tas.

**Tussenstand 1a** · Met dezelfde inventaris ziet een nieuw karakter nu twee koppen en een bestaand karakter één kop en één icoon. Lokaal 57 testruns met 1.802 controles geslaagd. Ontwikkelversie 1.22.1-dev op de laptop geïnstalleerd en hashes gecontroleerd. GitHub Actions geslaagd op `f769abf`. Bereikbaarheid van de onderste doelen, neerzetten en annuleren in Forever later samen met P1 bekijken.

### 1b · Direct bruikbaar en vertrouwd

- [x] Controleer automatisch dat B direct de tas opent en na uitschakelen weer de Blizzard-tassen opent. Geen verplichte rondleiding, configuratie of extra omschakelmodus. De bestaande WoW-itemknoppen blijven in gebruik.
- [x] Controleer de bestaande indeling in `Core.lua` en `Data.lua`. Quest, Auto Sell voor grijze items, Consumables, Gear, algemene Professions en Other werken al. BoE, Keys en de hulp bij oude questitems blijven behouden. De uitleg bij Auto Sell maakt duidelijk dat verkopen een keuze is.
- [ ] Controleer Professions en Sell on AH in Forever volgens de voorrangsregels van 1c. Laat bij twijfel de algemene indeling staan.
- [x] Controleer wat al kan vanuit de tas. Slepen naar een open groep of ingeklapt icoon vult de groep. Rechtsklik geeft groepsgebonden acties. Icoon, sortering en post hebben eigen knoppen. Aanmaken en eigen groepen hernoemen kan via Opties → Groepen.
- [ ] **Geparkeerd** · Plusknop voor een eigen groep vanuit de tas. Aanmaken blijft mogelijk via Opties → Groepen.
- [x] Houd de rechtskliktip onder de inhoud van het ingeklapte icoon. De titel heeft geen tooltip meer. Test dat beide hetzelfde menu openen. Geen extra tip op het minnetje of wijziging aan itemklikken.
- [x] Bevestig de eerste handmatige groepskeuze met één chatregel per karakter. Sla de uitleg over bij bestaande toewijzingen. Test opnieuw looten, opnieuw inloggen en de keuze wijzigen. De eigen keuze wint van de automatische indeling.
- [ ] Controleer later in WoW Forever de echte itemklikken, rechtsklik op titel en icoon, de ruimte voor de uitleg in een smal venster en de eerste bevestiging.

**Tussenstand 1b** · Scenario 50 volgt Linen Cloth van Professions naar Other en na een nieuwe keuze naar Gear. Een alt met dezelfde voornaam heeft een eigen indeling en uitleg. Een sleutel uit de sleutelring en een item van buiten dat niet in de volle tas past krijgen geen ongeldige toewijzing. Lokaal 58 testruns met 1.830 controles geslaagd. Alle 359 teksten met een letterlijke aanroep van `T` zijn in de zeven vertalingen aanwezig. 1.22.1-dev geïnstalleerd op de laptop, hashes gecontroleerd. GitHub Actions is geslaagd voor de ontwikkelversie op ZOLDER.

**Speltest 27 december** · Item 13933 stond vóór het herladen in Other en ging daarna naar Buffs, Auto Sell en terug naar Buffs. De laatste keuze is opgeslagen. Geen nieuwe fout gevonden. Johan vindt de uitgeklapte lege sleepdoelen verwarrend en alleen iconen soms onduidelijk. Hij merkt vertraging bij het aanwijzen en verlaten van de popup. Het log meet die tijden nog niet.

- [x] Tijdens slepen licht het aangewezen doel goud op en verschijnt alleen de naam boven het icoon. Na neerzetten of annuleren verdwijnen de tijdelijke doelen.
- [x] Sluit de popup direct bij het verlaten van icoon en inhoud of bij oppakken van een item. Hergebruik de vakjes bij terugkeer naar dezelfde groep zolang de tasindeling onveranderd is. Controleer ook een ander item bij gelijk aantal vakjes.

**Overdracht naar ZOLDER** · 1.23.0-dev op de laptop geïnstalleerd, hashes gecontroleerd. Na onafhankelijke review 58 lokale testruns met 1.869 controles geslaagd. Ook bij een geweigerde plaatsing of het mislukken van het uitdoen van een tas ontstaat geen nieuwe groepsregel. Bij herstel van een ontbrekende realm blijft de eerste uitleg onthouden. Geen release.

**Speltest op ZOLDER, 27 december** · De geïnstalleerde 1.23.0-dev komt overeen met `main` op `3950960` na normalisatie van de regeleinden en het versielabel in de TOC. GitHub Actions is geslaagd voor die commit. B opent de tas in Forever. Titel en ingeklapt icoon openen hetzelfde rechtermuisknopmenu. De popup bleef open bij bewegen naar de inhoud en wisselde van Camp + pot naar Quest. Een item oppakken uit de popup sloot die en toonde de lege sleepdoelen. Het aangewezen Auction House-icoon kreeg een gouden rand en een leesbaar label. Escape sloot de tas maar liet het item aan de cursor. Na `/reload` was de cursor leeg en waren de tijdelijke doelen weg. Het lokale log registreerde voor Quest met 16 vakjes 2,2 ms voor openen en 0,1 ms voor sluiten. Die waarden meten de tijd in de addon.

**Vervolgtest op ZOLDER, 27 december** · Met 12 Camp Chairs op de cursor annuleerde rechtsklik op het lege vlak rechts van de itemvakjes de sleepactie. De tas bleef open, de stapel bleef in Camp + pot en alle tijdelijke doelen verdwenen. Daarna nam het tijdelijke Auction House-icoon de hele stapel aan. Dat icoon bleef als gevulde categorie met één stapel zichtbaar en de overige tijdelijke doelen verdwenen. Bij terugplaatsen in Camp + pot verdween Auction House weer. De stapel staat nu achteraan in Camp + pot.

**Speltests geparkeerd** · Controleer later de inhoud onder het icoon, snel wisselen tussen iconen en de rechtermuisknoptekst in een smal venster. Controleer de eenmalige chatbevestiging op een karakter zonder eerdere toewijzingen.

**Volgende actie** · Bespreek bij stap 1d welke instellingen een nieuwe alt mag overnemen. Controleer tijdens het spelen bij 1c de vriendensuggesties, de uitgestelde vraag na een nieuwe login en de automatische indeling van materialen en groene BoE’s.

### 1c · Professions en Sell on AH

**Goedgekeurde keuzes · 29 december 2026**

| Vraag | Keuzes naast Leave uncategorized en Decide later |
|---|---|
| Where should your extra materials go? | Sell on the AH · Mail to Alt |
| What about your green gear? | Sell on the AH · Mail to Alt |
| Where should your materials go? | Sell on the AH · Mail to Alt |
| You learned Blacksmithing! | Create a new group · Use an existing group |

- Gebruik de beroepsnaam van het karakter. De eerste vraag is voor een karakter zonder hoofdberoepen met herkenbare materialen zonder bestemming. Hier geen voorbeeldgetal. Het aantal blijft bij overige materialen en groene BoE's.
- De vier vragen zitten tijdelijk naast de tas. Het pijltje wisselt van kant zonder de voorkeur voor bank en opties te wijzigen. Iconen en tekst staan links op de knoppen. Alleen de aangewezen knop toont uitleg. Onderaan staat *Not sure? Don’t worry. Drag an item where you want it, and I’ll remember.*
- De knoppen zijn even breed en volgen de langste tekst. Bij bestaande groepen staat het icoon uit de tas. Aanwijzen toont maximaal drie verschillende voorwerpen uit die groep of *Empty*. Met *Back* keer je terug zonder een groep te kiezen.
- Nieuwe installaties wachten twee uur ingelogde tijd over alle karakters samen. Bij een bestaande eigen indeling blijven de eerste voorstellen stil. Een later geleerd beroep kan wel een voorstel krijgen.
- *Leave uncategorized* onthoudt Other. *Decide later* stelt alleen die vraag 72 uur uit. Het kruisje en Escape stoppen de vraag voor dit karakter zonder de indeling aan te passen. Oud uitstel zonder tijdstip blijft stil.
- *Choose your alt* laat de speler typen of een ontvanger kiezen uit eigen karakters en WoW-vrienden. Nieuwe ontvangers beginnen handmatig. Het voorbeeld gebruikt de aanduiding uit de tas (envelop voor bijvoegen, Auto en envelop voor versturen). De uitleg over beide vinkjes staat bij automatisch versturen.
- Ook vanaf level 50 blijven draagbare groene items op hun plek. Een levelgrens is geen bewijs dat een item geen verbetering is. De nieuwe vraag betreft alleen herkende onbruikbare uitrusting.
- Eenmalige chatmelding per karakter bij de eerste handmatige groepskeuze: *Got it! I'll remember where you want this item.*
- De volledige Engelse teksten staan in `Materials.lua` en `BagWindow.lua`. Leg nieuwe of gewijzigde teksten vóór de bouw voor.

**Voorrang goedgekeurd op 29 december** · Eerst de eigen indeling, dan bescherming van questitems en mogelijke upgrades, dan bestaande BoE- en postregels, dan gekozen beroepsgroepen en ten slotte overige geschikte materialen. Bij twijfel blijft de bestaande indeling gelden.

**Bouw en controle**

Scenario’s 51–53 controleren de vier vragen met nagebootste gegevens. De selectie gebruikt bekende witte materialen uit Classic. Alleen groen pantser en toverstaven die de klasse ook later niet kan gebruiken komen in aanmerking. Bestaande postregels blijven voorgaan. Het Forever-log bevestigt de vragen voor Mining en Skinning en uitstel voor Skinning.

- [x] Hergebruik de bestaande chatmelding en de opgeslagen status per karakter. Toon de melding na een update niet opnieuw aan spelers die haar al hebben gezien.
- [x] Test een andere ontvanger kiezen en annuleren. De oude ontvanger en poststand blijven behouden. Na opslaan met een nieuwe ontvanger mag automatisch verzenden alleen aanstaan als de speler dat voor die ontvanger heeft aangevinkt.
- [x] Vraag een speler zonder beroepen waar geschikte materialen thuishoren. Bied Sell on the AH, Mail to Alt, Leave uncategorized en Decide later aan. Onderscheid een karakter zonder beroepen van ontbrekende beroepsgegevens.
- [x] Laat de speler bij Mail to Alt een ontvanger kiezen en toon twee vinkjes voor automatisch bijvoegen en automatisch verzenden. Verzenden aanvinken zet ook bijvoegen aan. Bijvoegen uitzetten zet ook verzenden uit. Alleen verzenden uitzetten laat bijvoegen aan. Gebruik de bestaande drie poststanden per groep. Begin bij een nieuwe ontvanger met beide vinkjes uit.
- [x] Maak bij elk voorstel duidelijk dat het een voorzet is. Als de speler een item naar een andere groep sleept, onthoudt CarefreeBag die voorkeur voor dat item op dit karakter. Latere voorstellen respecteren die keuze.
- [x] Gebruik alleen de bekende beroepen van het huidige karakter. Bij ontbrekende informatie blijft de algemene indeling bruikbaar. Beroepen van alts tellen niet mee bij het indelen of bij Sell on AH. Geef hierover ook geen tips.
- [x] Bied bij een nieuw beroep één keer de keuze tussen een nieuwe groep, een bestaande groep, Other of later beslissen. Vraag dit niet bij een hoger niveau in hetzelfde beroep.
- [x] Test de keuzes van de speler met Mining en Skinning samen in Gathering, Mining en Blacksmithing in aparte groepen en Enchanting in een eigen groep. Laat de speler zelf bepalen welke BoE's naar een enchanter gaan.
- [x] Selecteer voor Sell on AH alleen herkenbare verhandelbare witte materialen die niet bij de eigen professions horen. Bescherm o.a. questitems, gebonden spullen, eten, gereedschap en Hearthstone. Bij twijfel geen AH-advies.
- [x] Bied een keuze voor groene BoE's. Toon bij de eerste voorselectie het aantal voorgestelde items en hoe verslepen de indeling leert. Sell on AH is een indeling. Er volgt geen verkoop of verzending zonder eigen keuze.
- [x] Bepaal de voorrang bij overlap met Gear en BoE, mogelijke upgrades, onbekende professions en bestaande mailregels. Test dat suggesties nooit onbedoeld een automatische actie starten.

### 1d · Nieuwe alts

- [ ] Bied bij een bestaand voorbeeldcharacter **Copy setup** met bronkeuze en **Start fresh** aan. Houd de eerste installatie zonder voorbeeld direct bruikbaar.
- [ ] Kopiëren slaat introductiereminders over. Een frisse start krijgt ze wel. Daarna is de inrichting per character onafhankelijk. Discover blijft bereikbaar. Kopieer geen gebruiksgeschiedenis, logs of openstaande feedback.
- [ ] **Open** · Leg per instelling vast wat meegaat, ook voorraad, verborgen items en automatisering. Controleer ontvangers, zelfmail en gevolgen voor andere professions vóór activering. Inventariseer gedeelde velden in `Core.lua`. Test dat een update geen bestaande instellingen wist of een ander character verandert.

## 2 · Minder gedoe met volle tassen

- [ ] Toon bij het aansluiten bij een groep van minimaal drie spelers (jij en minstens twee anderen) met minder dan 10% vrije tasruimte één vriendelijke herinnering om je tassen te legen voordat je een dungeon in gaat. Maak de melding uitschakelbaar. Test ook een duo, precies 10% vrij en herhaalde groepsupdates.

- [ ] Bij de eerste vendor de bestaande vraag uitbreiden naar automatisch verkopen, per bezoek akkoord geven of zelf doen. Toon aantal en totale vendorwaarde, leg uit dat de keuze later via rechtsklik op de categorie aanpasbaar is. Voorstel voor de standaard is eerst vragen. Test ook sluiten zonder keuze.
- [ ] Bij weinig ruimte in een dungeon alleen een subtiel signaal met beschikbare plekken. Hover legt uit wat er gebeurt als loot niet past. Bewaar uitgebreide hulp voor buiten dungeons en combat. Houd de bestaande loothulp beschikbaar als het echt nodig is.
- [ ] Toon bij een volle tas de waarde van de nieuwe loot en de goedkoopste geschikte stapel, met een bewuste keuze vóór vernietiging. Respecteer beschermde items en groepen. Controleer de situatie waarin niets veilig weg kan.
- [ ] Houd de uitleg over Auto Sell correct. Standaard sorteert de groep bij hersorteren op totale vendorwaarde, duurste eerst. Nieuwe loot kan achteraan aansluiten en de speler kan anders sorteren. Beloof dus geen vaste positie rechts. **Open** · Test een subtiele markering en stem drempels, kleuren en frequentie af. 5/3/1 vrije plekken is een proefidee.

## 3 · Ontdekken zonder onderbreking

- [ ] Voeg **Discover CarefreeBag** toe achter een rustig vraagteken. Alleen na klikken zie je wat al gebruikt is en wat er nog te ontdekken valt. Geen badge, knipperen of verplichte voortgang. Ook gebruikte functies blijven uitlegbaar.
- [ ] Groepeer onderwerpen rond organiseren, automatiseren en hulp onderweg. Neem ook categorieën inklappen, zoeken, voorraad op alts, bank, AH-boodschappenlijst, volle tassen en questitems op.
- [ ] Gebruik korte tips bij de relevante knop. Bied bij ingewikkelde acties **Show me** met één gerichte aanwijzing per stap. Geen automatische uitvoering van aankopen, mail of vernietiging tijdens uitleg.
- [ ] Sla uitleg over zodra iemand de functie zelf gebruikt. Stel tips uit in combat en tijdens dungeons. Eén tegelijk, eenvoudig uit te schakelen. **Voorstel** · Begin met maximaal één vrijblijvende ontdekking per sessie. Noodzakelijke keuzes apart behandelen.
- [ ] **Verbergen** · Pas na enige speeltijd, als nog niets is verborgen. Wijs naar het oog met aanwezige voorbeelden zoals Hearthstone, Skinning Knife of Mining Pick. Laat zien hoe je items terughaalt. Na het eerste gebruik geen introductietip meer, ook als alles later weer zichtbaar is.
- [ ] **Voorraad** · Later introduceren bij herhaalde aankopen of bankhandelingen. Voorstel is de derde vergelijkbare aankoop. Toon Shift + muiswiel op een stapelbaar item en leg vóór instellen ook automatisch goud uitgeven uit.
- [ ] Demonstreer de bestaande werking uit `Stock.lua` en `AuctionList.lua` met bijvoorbeeld 20 water. De vendor vult bij als het artikel beschikbaar is, de bank vult aan of neemt overschot op, de AH-lijst toont tekorten en helpt zoeken. Toon ook tekortmelding, nul voor alles naar de bank en uitzetten. Test dat niemand na eigen gebruik alsnog uitleg krijgt.

## 4 · Leren van terugkerend werk

- [ ] Bij het eerste geschikte bankbezoek kort aanbieden een bankcategorie te maken. Leg uit dat de inhoud bij openen naar de bank gaat. Onderscheid dit van een gewenste voorraad per item.
- [ ] Stel na drie vergelijkbare verzendingen aan dezelfde ontvanger een mailcategorie voor. Denk aan AH-spullen naar de bank alt, BoE's naar de enchanter of lockboxen naar een vaste ontvanger.
- [ ] Ging driemaal dezelfde hele categorie naar bank of ontvanger? Bied alleen automatisering voor de bestaande groep aan. Vermijd dubbele suggesties. Toon bestemming en inhoud, met automatisch, per keer bevestigen of handmatig als keuzes.
- [ ] Eerste aanbod eenvoudig ja/nee. Na nee pas na **tien extra** vergelijkbare handelingen nog één keer vragen, met dat aantal in de tekst. Na de tweede nee stoppen. Toon waar de instelling via rechtsklik op de categorienaam of het icoon terug te vinden is.
- [ ] **Open** · Definieer per voorstel wat telt. Voorstel is één geslaagde handmatige handeling per relevante combinatie, geen telling per stapel, afgebroken actie of automatisch uitgevoerde taak. Test wisselende ontvangers, gedeeltelijke overdracht en opnieuw inloggen.

## 5 · Feedback en inzicht

### Eerstvolgende gesprek · Punt 45 van Johan

Begin met een concreet voorstel voor betere foutregistratie en bespreek daarna hoe een speler een probleem of idee kan doorgeven. Punt 45 is Johans volgnummer in het gesprek. Bouw de verzendfunctie pas na de keuze voor bezorging en inhoud.

- [ ] **Eerst nagaan wat er al is.** Volg een mislukte actie van `Start.lua` (laatste klik, blokkade en taint) via `Core.lua` (log, gebeurtenissen en laatste fout) tot `Stats.lua` (filtering en verzending). Controleer ook waar een fout stil wordt opgevangen. Leg vast wat alleen lokaal blijft.
- [ ] **Geblokkeerde acties (#26).** De verzamelde statistieken bevatten onder meer 59 herhalingen van één onbekende blokkade. Oorzaak en verband met rechtsklik in Uldaman zijn onbevestigd. Bewaar bij een volgende fout lokaal de actie, het venster, de knop, gevechtsstatus, tijd sinds de klik, WoW-melding en versie op het moment van de fout. Onderscheid wat WoW meldt van wat toevallig kort daarvoor gebeurde. Bundel herhalingen met aantal, eerste en laatste tijdstip.
- [ ] **Trage tas.** Op 29 en 30 december waren er tien afzonderlijke meldingen van `script ran too long`. Maak bij een nieuwe overschrijding zichtbaar welke stap liep, zoals uitlezen, indelen of vakjes bijwerken. Vermijd logging per frame of per vakje.
- [ ] **Ontbrekende oranje rand (#35).** Laat op verzoek voor één aangewezen item zien welke informatie WoW geeft, of de quest actief of ingeleverd is, welke status CarefreeBag kiest en waarom de rand wel of niet verschijnt. Onderscheid een ontbrekende quest-ID, een mislukte API-aanroep, een bewuste keuze van de speler en een weergavefout. Houd de huidige bescherming bij twijfel in stand.
- [ ] **Proef en controle.** Simuleer een geblokkeerde rechtsklik, een onbekende actie, herhaalde fouten, een voltooide quest en een onbekend questitem. Controleer dat normale acties het log niet vullen, dat weigeren van statistieken blijft werken en dat het rapport geen namen, adressen, inventarislijsten of onbewerkte logregels bevat.

### Feedback vanuit het spel

**Huidige situatie** · Lokaal bewaart CarefreeBag 300 logregels, 200 belangrijke gebeurtenissen en de laatste fout. Daar kunnen karakternamen en itemgegevens in staan. Bij toestemming voor statistieken deelt de addon onder andere versie, taal, gebruikstellers, instellingen en maximaal vijf veelvoorkomende foutteksten per pakket via een gedeeld kanaal. Questitem-ID’s hebben een eigen vinkje. Controleer eerst of foutteksten verder gefilterd moeten worden. Voorstel voor een eerste proef is een kopieerbaar bericht met een apart, vooraf zichtbaar technisch overzicht.

**Eerste ontwerp ter bespreking** · Eén knop Feedback in de opties en een snelkoppeling via `/cfb feedback`. Bij Idee alleen de vraag wat de speler graag zou kunnen doen. Bij Probleem vragen wat de speler deed en wat er misging. Laat de speler zelf kiezen of versie, client, taal en de laatste foutcode mee mogen. Bouw het overzicht uit die velden op zonder vrije fouttekst, namen, postadressen of inventaris. Toon het volledige bericht vóór kopiëren of verzenden. Onderzoek privébezorging afzonderlijk. Houd kopiëren beschikbaar als de maker offline is.

- [ ] Bied in opties en Discover een kort Engelstalig formulier met vertalingen voor probleem, idee of ervaring. Daarnaast kopieerbare links naar CurseForge en GitHub. Houd een goed lokaal log via `/cfb log`.
- [ ] Eén duidelijke verzendknop voor bericht met diagnostisch rapport. Toon vooraf wat meegaat, wie het ontvangt en een bekijkbaar voorbeeld. Beperk het rapport tot relevante logregels, versie, client, instellingen en fouten. Filter persoonsgegevens, ontvangers en vrije tekst uit technische logs. Geen ongemerkte bijlage met het hele log.
- [ ] **Eerst onderzoeken** · `Stats.lua` heeft al toestemming, lokale opslag, onlineherkenning en ontvangstbevestiging. Het verborgen kanaal is gedeeld. Verstuur daar geen leesbare feedback of ruwe logs. Toets privéaflevering op Forever, ook tussen facties en regelsets. Als dat niet betrouwbaar kan, bied een kopieerbaar rapport voor een door de speler gekozen kanaal.
- [ ] Bij geschikte bezorging lokaal bewaren tot ontvangst of afgesproken vervaldatum. Toon wachtend, verzonden of mislukt, laat intrekken zolang het wacht, probeer opnieuw en voorkom dubbele aflevering. Bepaal bewaartermijn en grenzen vóór bouw.
- [ ] Houd doorlopende gebruiksstatistiek apart van eenmalige feedback en respecteer de bestaande toestemmingskeuze. Breng eerst in kaart wat al wordt verzameld. Meet waar mogelijk met aantallen en standaardtypen, zonder eigen categorienamen, ontvangers of inventarislijsten.
- [ ] Gewenst inzicht: gebruiksduur en actieve dagen, ingestelde én gebruikte functies, aangemaakte, verwijderde, ingeklapte of verborgen groepen en items, tips gezien/gebruikt/afgewezen, volle tassen, loothulp, voorraad, automatisering en fouten per versie en client.
- [ ] **Voorstel** · Begin met een klein overzicht voor de maker. Onderscheid niet ontdekt, niet nodig en geprobeerd maar afgehaakt met gerichte feedback. Gebruik alleen meetbare gegevens en vermeld dat vrijwillige deelnemers geen doorsnee van alle spelers hoeven te zijn.

## Parallel · Addonpagina en demonstraties

**Stijl** · In het spel zo dicht mogelijk bij Blizzard. Op CurseForge, Wago en GitHub een moderne, rustige presentatie met herkenbare WoW-beelden, warme accenten en af en toe humor. Leg de nadruk op gemak. Respecteer spelers die tevreden zijn met hun standaardtassen. Houd de stijl herbruikbaar voor Carefree, zonder nu andere addons aan te passen.

- [ ] **P1** · Bekijk de drie huidige pagina's en controleer per platform de mogelijkheden voor afbeeldingen, GIFs, video, links en bestandsgrootte. Begin met een korte Engelse belofte, voor/na-beeld en drie voordelen: sneller vinden, ruimte maken en herhaling voorkomen. Gebruik direct bestaande, geteste mogelijkheden. Benoem wat vooraf ingesteld moet worden.
- [ ] **P2** · Toon hoe een item na één keer slepen bij de volgende loot vanzelf in de juiste categorie komt.
- [ ] **P3** · Laat buiten de stad een volle tas zien met twee waarden en een bewuste keuze. Toon bij de vendor wat automatisch verkopen oplevert.
- [ ] **P4** · Maak losse korte demonstraties voor inklappen, verbergen en een gewenste voorraad instellen. Gebruik dezelfde voorbeelden en woorden in Discover en de tips.
- [ ] **P5** · Monteer echte WoW Forever-opnames tot een korte introductie. Probeer circa 25 seconden, ook zonder geluid te volgen. Gebruik een zichtbare cursor, rustige zoom en korte bijschriften. Knip scènes op als de bediening te snel gaat. Bewaar losse clips en een stilstaand alternatief.
- [ ] **P6** · Voeg ondersteuning, feedbacklinks, talen, optionele Auctionator-integratie en de werkelijk geteste clients toe. Controleer leesbaarheid op smalle schermen, laadtijd en werkende links. Houd de drie pagina's bij elke zichtbare verbetering gelijk.

### P1 · Eerste indruk in voorbereiding

De [CurseForge-pagina](https://www.curseforge.com/wow/addons/carefreebag) en [Wago-pagina](https://addons.wago.io/addons/carefreebag) tonen dezelfde vijf PNG's. De eerste is 430 × 930 en staat na negen voordelen. Beide pagina’s wekken de indruk dat verkopen en versturen vanzelf aanstaan. De [GitHub-README](../README.md) begint met een logo en noemt Keys ten onrechte standaard uit. Pas de drie teksten samen aan zodra het beeld is gecontroleerd.

**Engels concept voor de bestaande versie**

> **Less bag management. More adventure.**
>
> Press B to see your bags in one window.
>
> - **Find things faster.** Look under Quest for quest items or type part of an item’s name.
> - **Make room.** Turn on Auto Sell to sell grey items when you visit a vendor.
> - **Sort it once.** Drag an item to a group. CarefreeBag remembers where it belongs the next time you loot it.

**Beeld direct na de openingszin** · Maak in Forever twee opnames op dezelfde plek met dezelfde UI-schaal en inventaris. Gebruik een kleine tas met o.a. een questitem, linnen, eten en een grijs item. Begin met complete stapels zodat samenvoegen het beeld niet verandert. Toon eerst de standaardtassen en daarna CarefreeBag met lege zoekbalk, zonder tooltip, chat of namen. Controleer aantallen en leesbaarheid naast elkaar én onder elkaar op mobiel. Bijschriften *Default bags* en *CarefreeBag*. Bewaar ook beide losse beelden.

| Platform | Bevestigd | Nog te controleren |
|---|---|---|
| CurseForge | [Afbeeldingen, links en YouTube](https://support.curseforge.com/support/solutions/articles/9000284625-supported-html-tags-css-for-project-descriptions) in de beschrijving | GIF-weergave en uploadlimiet |
| Wago | Externe PNG's in de beschrijving, galerij en projectlinks | GIF, video, links in tekst en uploadlimiet |
| GitHub | Relatieve PNG en links in README. [Bijlagen](https://docs.github.com/en/get-started/writing-on-github/working-with-advanced-formatting/attaching-files) bij issues en reacties tot 10 MB per afbeelding of GIF en 10 MB voor video op Free, 100 MB op betaald | GIF en videolink in de README testen op mobiel. Bijlagelimieten gelden niet voor bestanden in Git |

### P2 · Eén keer slepen

**Opnamevoorstel** · Begin met Linen Cloth in Professions en een eigen groep Bandages met één verband. Sleep het linnen naar Bandages en laat los binnen de gouden rand. Laat alle linnen opgaan aan verbanden en loot daarna nieuw linnen. Toon dat het vanzelf bij Bandages verschijnt. Laat de cursor bij de tweede loot stil. Bijschrift *Drag it once. Next time, it goes straight to Bandages.* Opname en publicatie staan nog open.

### Opnamevolgorde voor P5

| Scène | Beeld | Mogelijk bijschrift |
|---|---|---|
| 1 | Dezelfde rommelige standaardtassen openen als geordende CarefreeBag | Instant organization |
| 2 | Quest Items inklappen en Hearthstone verbergen | See what matters |
| 3 | Innkeeper verkoopt grijs en vult drinken voor mana aan | Sell junk. Restock supplies. |
| 4 | AH-lijst toont ontbrekende potions, speler zoekt en koopt zelf | Know what you need |
| 5 | Mailbox stuurt ingestelde groepen naar bank alt en enchanter | Mail to your alts |
| 6 | Bank neemt overtollige materialen op | Keep just enough |
| 7 | Buiten de stad past nieuwe loot niet, speler vergelijkt en maakt ruimte | Bags full? |
| 8 | Logo en belofte | Less bag management. More adventure. |

## 6 · Toetsen en groeien

- [ ] Begin op WoW Forever. Laat enkele casual spelers met kleine tassen en ervaren spelers met alts zonder uitleg starten. Observeer of ze binnen vijf minuten een questitem vinden, weten wat weg kan en een item blijvend verplaatsen. Vraag waar ze twijfelden en welke handelingen nog als gedoe voelen.
- [ ] Vergelijk vóór en na een verbetering de eerste ervaring, terugkerend gebruik na circa een maand, ervaringen, aanbevelingen en downloads voor zover meetbaar. Maak onderscheid tussen gemiste ontvangst en afhaken. Inkomsten zijn een aanvullend signaal. Plezier en blijvend gebruik staan voorop.
- [ ] Gebruik reacties op CurseForge, GitHub en in het spel om de volgende verbetering te kiezen. Bouw bekendheid op in de Forever-community. Test daarna Classic en Retail afzonderlijk, inclusief professions, combat, mail, bank, vendor en AH. Communiceer de teststatus per client.

## Bewust geparkeerd

- Auto Greed voor groene dungeonloot, inclusief mogelijke upgrades en haalbaarheid per client.
- Halve of gedeeltelijke stapels naar bank of mailbox met Shift + scroll. Eerst onderscheid met de bestaande voorraadbediening uitwerken.
- Automatisch adviseren over herhaald verkochte witte items en uitgebreid AH-prijsadvies.
- Feedback via andere spelers tot 72 uur doorgeven of berichten langer verspreid bewaren. Alleen heroverwegen na onderzoek naar noodzaak, toestemming, vertrouwelijkheid, verwijdering en misbruik.
- Eigen Discord, uitgebreide statistiekenschermen, promotie van andere Carefree-addons en verdere uitwerking van de familiehuisstijl.

## Controle per stap

1. Bekijk de bestaande werking, beschikbare WoW-bediening en vergelijkbare addons. Bespreek grotere open keuzes vóór het bouwen.
2. Voeg scenario's toe voor nieuw, bestaand en gekopieerd character waar relevant. Bewaar bestaande instellingen en expliciete keuzes. Werk vertalingen en gerichte diagnostiek bij.
3. Draai na codewijzigingen `node tools/test-local.js` en volg `AGENTS.md` voor installatie en bestandscontrole. Test visuele wijzigingen in WoW Forever of markeer de controle als open. Controleer ook de GitHub-tests.
4. Werk dit plan en de bijbehorende pagina-opname bij. Presenteer alleen functies die spelers in de beschikbare versie kunnen gebruiken. Publiceer volgens de projectafspraken.
