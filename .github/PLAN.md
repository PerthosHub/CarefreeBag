# CarefreeBag · Plan voor de eerste speelervaring en groei

**Less bag management. More adventure.**

Een casual speler opent met B een vertrouwde tas, vindt zijn spullen en kan verder spelen. Wie later werk wil besparen, leert CarefreeBag één keer waar een item hoort of wat ermee moet gebeuren. Ook een leveler met kleine tassen en een speler met meerdere alts hebben daar direct iets aan.

**Startpunt** · v1.22.1, commit `89ea47b`. Het interview en de inventarisatie zijn afgerond. **1a en P1 zijn in uitvoering.** Werk steeds aan één kleine verbetering en de bijbehorende presentatie. Wacht met de pagina niet tot alle functies klaar zijn.

## Route en voortgang

| Stap | Wat de speler merkt | Tegelijk op de addonpagina |
|---|---|---|
| 1a | Alleen gevulde groepen, ook onderaan | P1 · Eerste indruk en voor/na-opname |
| 1b–1d | Passende indeling vanaf de eerste B, ook op een alt | P2 · Eén keer slepen en opnieuw looten |
| 2 | Rust bij een volle tas en controle bij de vendor | P3 · Loot vergelijken en rommel verkopen |
| 3 | Zelf ontdekken, hulp op het juiste moment | P4 · Verbergen, inklappen en voorraad beheren |
| 4 | Terugkerend werk eenvoudig automatiseren | P5 · Een rondje door de stad |
| 5 | Makkelijk feedback geven | P6 · Feedbacklinks en ondersteuning |
| 6 | Een betrouwbare ervaring op meer clients | Resultaten per client en bijgewerkte demonstraties |

Een vakje betekent dat het werk inclusief controle klaar is. Bestaand gedrag is het vertrekpunt. **Voorstel** en **open** markeren keuzes die nog getoetst of besproken moeten worden. Werk na elke stap de vakjes, bevindingen en eerstvolgende actie hier bij.

## 1 · De eerste vijf minuten

### 1a · Geen lege categorieën in beeld

- [x] Leg eerst vast wat een nieuw en een bestaand character nu zien in de nagebootste WoW-API.
- [ ] Maak met dezelfde inventaris een opname van de standaardtassen en CarefreeBag in WoW Forever voor P1.
- [x] Verberg een lege groep volledig, ook het ingeklapte icoon. Laat de groep bij het eerste zichtbare item terugkeren op de onthouden plek en in de gekozen in- of uitgeklapte stand. Bewaar naam, regels en instellingen.
- [x] Toon tijdens slepen ook lege, geldige bestemmingen. Na neerzetten of annuleren verdwijnt de tijdelijke weergave. Beheer blijft bereikbaar via Opties → Groepen.
- [ ] Voorkom verspringen onder de cursor. **Eerst bespreken** waar de tijdelijke doelen komen. Op hun normale plek kunnen ze de inhoud verschuiven. Een lijst naast de tas houdt de vakjes op hun plek maar kan een ander venster bedekken. Onderaan in de tas kan scrollen nodig zijn.
- [x] Test in de nagebootste WoW-API nieuw item, laatste item weg, alles verborgen, opnieuw tonen, slepen en annuleren, zoeken, sleutelring, heropenen en opnieuw inloggen. Een zoekfilter mag de opgeslagen indeling nooit wijzigen.
- [ ] Controleer in WoW Forever met volle en smalle vensters, ook slepen vanuit een ingeklapte groep en annuleren buiten de tas.

**Nulmeting 1.22.1** · Scenario 49 met zes Linen Cloth en één Hearthstone. Nieuw karakter met B ziet zeven koppen, alleen Professions en Other bevatten items. Bestaand karakter met eigen volgorde en twee ingeklapte groepen ziet zes koppen en twee iconen, alleen Other en het icoon Professions bevatten items. De lege sleutelring blijft al weg. `FrozenCells` onthoudt de plek van een verdwenen item zonder het vakje mee te tellen. Opties → Groepen gebruikt de volledige lijst, los van de tas.

**Tussenstand 1a** · Met dezelfde inventaris ziet een nieuw karakter nu twee koppen en een bestaand karakter één kop en één icoon. Lokaal 57 testruns met 1.790 controles geslaagd. Ontwikkelversie 1.22.1-dev op de laptop geïnstalleerd en hashes gecontroleerd. **Volgende actie** · Kies de plaats van de sleepdoelen, test de positie van de vakjes en maak de echte P1-beelden in Forever. WoW draaide niet tijdens de nulmeting.

### 1b · Direct bruikbaar en vertrouwd

- [ ] Open zonder verplichte rondleiding of configuratie. Behoud B, bestaande WoW-itemklikken en de standaardinterface na uitschakelen. Geen extra omschakelmodus.
- [ ] Bouw voort op `Core.lua` en `Data.lua`. Vul Quest Items, Auto Sell met grijze items, Consumables, Gear, Professions waar relevant, Sell on AH en Other. Behoud bestaande keuzes voor onder meer BoE en Keys. Behoud de hulp bij oude questitems en behandel twijfelgevallen voorzichtig.
- [ ] Laat de speler vanuit de tas een categorie toevoegen, vullen en aanpassen. Voorstel voor aanmaken is een bescheiden plusknop, eventueel ook als sleepdoel. Houd uitgebreide voorkeuren in de opties. Controleer eerst wat al kan.
- [ ] Controleer rechtsklik op titel én ingeklapt icoon in het spel. Beide openen in de code al hetzelfde menu. Maak die bediening vindbaar via hover. Laat rechtsklik op items ongemoeid. Geen aparte tip voor het minnetje.
- [ ] Bevestig bij de eerste handmatige verplaatsing kort dat de keuze onthouden wordt. Test opnieuw looten, herstarten en de keuze wijzigen. Een expliciete keuze gaat vóór automatische indeling.

### 1c · Professions en Sell on AH

- [ ] Gebruik bekende professions meteen. Stel bij later leren één passende groep voor. Bij ontbrekende informatie blijft een algemene indeling bruikbaar. Geen aparte regels voor iedere combinatie.
- [ ] Probeer Mining + Skinning als Gathering, Mining + Blacksmithing als gezamenlijke materiaalgroep en Enchanting met eigen materialen. Laat de speler zelf bepalen welke BoE's naar een enchanter gaan.
- [ ] Selecteer voor Sell on AH alleen herkenbare verhandelbare witte materialen die niet bij de eigen professions horen. Bescherm o.a. questitems, gebonden spullen, eten, gereedschap en Hearthstone. Bij twijfel geen AH-advies.
- [ ] Bied een keuze voor groene BoE's. Toon bij de eerste voorselectie het aantal voorgestelde items en hoe verslepen de indeling leert. Sell on AH is een indeling. Er volgt geen verkoop of verzending zonder eigen keuze.
- [ ] **Open** · Bepaal de voorrang bij overlap met Gear en BoE, mogelijke upgrades, onbekende professions en bestaande mailregels. Test dat suggesties nooit onbedoeld een automatische actie starten.

### 1d · Nieuwe alts

- [ ] Bied bij een bestaand voorbeeldcharacter **Copy setup** met bronkeuze en **Start fresh** aan. Houd de eerste installatie zonder voorbeeld direct bruikbaar.
- [ ] Kopiëren slaat introductiereminders over. Een frisse start krijgt ze wel. Daarna is de inrichting per character onafhankelijk. Discover blijft bereikbaar. Kopieer geen gebruiksgeschiedenis, logs of openstaande feedback.
- [ ] **Open** · Leg per instelling vast wat meegaat, ook voorraad, verborgen items en automatisering. Controleer ontvangers, zelfmail en gevolgen voor andere professions vóór activering. Inventariseer gedeelde velden in `Core.lua`. Test dat een update geen bestaande instellingen wist of een ander character verandert.

## 2 · Minder gedoe met volle tassen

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
