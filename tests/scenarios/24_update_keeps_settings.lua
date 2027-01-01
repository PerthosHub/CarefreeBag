-- Een update mag je instellingen nooit resetten (Johans afspraak, 2026-11-21).
-- Aanleiding: op Forever gaf GetRealmName() bij het inloggen "" terug. CarefreeBag maakte toen
-- een nieuwe sleutel "Naam-" zonder realm: groepen van het sjabloon, alles in Other en de
-- eenmalige vragen (tassenbalk) opnieuw. Deze test laadt opgeslagen gegevens zoals een speler
-- ze heeft en controleert dat alles blijft, ook als WoW geen realm geeft.
-- Nieuwe instelling of omzetting? Zet hem hieronder in SAVED en controleer hem in KeptAll.
local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end

ITEMS = {
  [4599] = { name = "Cured Ham Steak", quality = 1, stack = 20, bind = 0, icon = 3, class = 0, sub = 5, price = 10 },
  [2589] = { name = "Linen Cloth", quality = 1, stack = 20, bind = 0, icon = 4, class = 7, price = 5 },
}
BAGS[0] = { n = 6, [1] = { itemID = 4599, count = 5 }, [2] = { itemID = 2589, count = 5 } }
REALM = "Some Realm 1 PvE"
rawset(_G, "GetRealmName", function() return REALM end)
local ME = "Thrall Frostwolf-Some Realm 1 PvE"
local ALT = "Thrall Stormrage-Some Realm 1 PvE"

-- Opgeslagen gegevens van een speler die CFB al een tijd gebruikt (vorige versie).
local function SAVED()
  return {
    devStyle = {hold=170}, devRelease = {hold=155}, devPresets = {test={title=14}},
    lang = "nl", enabled = true, lastVersion = "1.10.1", autoSell = true, autoSellAsked = true,
    mailAlwaysAuto = false, keysOffDone = true, showSort = true, maxCols = 10, maxViewH = 300, vendorItems = { [159] = true }, ahListPos = { point = "TOPLEFT", rel = "TOPLEFT", x = 50, y = -60 }, ahEnoughOpen = true, ahListSize = { w = 320, h = 400 }, autoBags = false,
    bagFill = true, lootPanel = false, mailSubject = false, materialWait = 3540,
    categoryScale = 75, defaultBagBar = "recent", boeMail = "Thrall Stormrage", boeMailMode = "manual",
    miniSlots = 7, miniPos = { point = "TOPLEFT", rel = "TOPLEFT", x = 100, y = -200 },
    setWarnings = false, gearNotice = true,
    aiLang = "fr", shareQuestIDs = true, statsShare = true, statsID = "abc123", statsDevShow = false, collected = { x1 = { opens = 7 } }, statsReceived = { packets = 3 },
    fixedOn = { boe = false, quest = true, keys = true, grey = true },
    cats = { { key = "consum", preset = "consum" }, { key = "prof", preset = "prof" }, { key = "gear", preset = "gear" } },
    chars = {
      [ME] = {
        assign = { [2589] = "drinks", [4599] = "drinks", [118] = "tobank", ["guid:16735:A"] = "other" }, groupHintSeen = true, hidden = { [1234] = true }, seen = {}, manual = {},
        -- eigen groep "To Bank" van vóór de vaste groep (#32): blijft, behalve bij de maker
        cats = { { key = "drinks", name = "Drinks", bankMode = "ask", greenRole = "ah" }, { key = "craft", name = "Craft", mailTo = "Thrall Stormrage", mailMode = "attach", icon = 98765,
          materialRole = "bank", professions = { [186] = "mail", [393] = true } }, { key = "tobank", name = "To Bank" } },
        materialIntroDone = true, materialLater = { [333] = true, [393] = 1900000000 }, uncategorized = { [164] = true }, skipProfession = { [197] = true },
        order = { "drinks", "craft", "tobank", "quest", "other" }, collapsed = { craft = true }, keepGroups = { tobank = true },
        folded = { craft = true, tobank = true }, quickOrder = { "craft" },
        bankAutoOff = true, bankAsk = true, bagBarMode = "backpack", bagsOnOpen = { backpack = false, recent = true },
        categoryIcons = { grey = 12345 }, keysExpanded = true, hiddenGroups = { drinks = true, tobank = true },
        questLinks = { [5085] = { [12813] = true } },
        hideBagSlots = true, keep = { [4599] = true }, panelSide = "left", questMuted = { [2589] = true, [4599] = 1900000000 }, questOffered = { [5003] = true },
        stock = { [4599] = 20, [2589] = 0 }, ahMail = { [4599] = 6 }, ahListOff = true,
        miniOpen = true, miniRecent = { 2589, 4599, 7777 }, miniGone = { [7777] = { k = "sold", n = 3 } }, stacksApart = true,
        snap = { name = "Thrall Frostwolf", class = "SHAMAN", bags = {}, bagsTime = 1000, bank = { { id = 2589, n = 20 } }, bankTime = 900 },
      },
      [ALT] = { assign = {}, cats = {}, snap = { name = "Thrall Stormrage", bags = {}, bagsTime = 500 } },
    },
  }
end

local function Load()
  local NS = {}; CFB_NS = NS
  POPUPS = {}
  LoadAddon(NS)
  DRIVER:Fire("OnEvent", "ADDON_LOADED", "CarefreeBag"); DRIVER:Fire("OnEvent", "PLAYER_LOGIN"); RunTimers()
  return NS
end
local function keys() local n = {}; for k in pairs(CarefreeBagDB.chars) do n[#n+1] = k end table.sort(n); return table.concat(n, " | ") end
local function asked(which) for _, p in ipairs(POPUPS) do if p.which == which then return true end end end

local function KeptAll(NS, label)
  local db = CarefreeBagDB
  check(NS.charKey == ME, label .. ": eigen sleutel met realm: " .. tostring(NS.charKey))
  check(not db.chars["Thrall Frostwolf-"], label .. ": geen nieuwe sleutel zonder realm (" .. keys() .. ")")
  local ch = db.chars[ME]
  check(db.materialWait == 3540 and ch.materialIntroDone and ch.materialLater[393] == 1900000000, label .. ": wachttijd en drie dagen uitstel blijven")
  check(ch.assign[2589] == "drinks" and ch.assign[4599] == "drinks", label .. ": geleerde items blijven in hun groep")
  check(ch.assign["guid:16735:A"] == "other", label .. ": apart ingedeeld exemplaar blijft bewaard")
  check(ch.groupHintSeen, label .. ": de uitleg bij het slepen blijft gezien")
  check(ch.cats[1].greenRole == "ah" and ch.cats[2].materialRole == "bank", label .. ": AH en postbestemming blijven")
  check(ch.cats[2].professions[186] == "mail" and ch.cats[2].professions[393] == true, label .. ": beroepsgroepen en posttoestemming blijven apart")
  check(ch.materialLater[333] and ch.uncategorized[164] and ch.skipProfession[197] and not db.chars[ALT].uncategorized, label .. ": uitstel en eerdere keuzes per karakter")
  check(#ch.cats == 3 and ch.cats[1].key == "drinks" and ch.cats[2].mailTo == "Thrall Stormrage", label .. ": eigen groepen + mail blijven")
  check(ch.cats[3].key == "tobank" and ch.assign[118] == "tobank" and ch.order[3] == "tobank" and ch.keepGroups.tobank,
    label .. ": eigen groep 'To Bank' van een speler blijft een eigen groep (#32)")
  check(db.categoryScale == 75 and ch.categoryIcons.grey == 12345 and ch.cats[2].icon == 98765 and ch.cats[1].icon, label .. ": pictogrammen en schaal")
  local order = NS.FixOrder()
  check(ch.keysExpanded and ch.keysLastDone and order[#order] == "keys", label .. ": sleutelring onderaan en uitgeklapt")
  check(db.defaultBagBar == "recent" and NS.BagBarMode() == "backpack" and not NS.ShowBagsOnOpen("backpack") and NS.ShowBagsOnOpen("recent"), label .. ": balk en beide openvoorkeuren")
  check(NS.MailMode("craft") == "attach" and db.boeMailMode == "manual" and NS.MailRecipient("boe") == "Thrall Stormrage", label .. ": post per groep")
  check(NS.BankMode("drinks")=="ask" and NS.BankMode("toBank")=="ask", label .. ": bankkeuze blijft per groep")
  check(db.devStyle.hold==170 and db.devRelease.hold==155 and db.devPresets.test.title==14, label .. ": ontwerp en selectie blijven apart")
  check(ch.bankAutoOff == true and NS.BankAuto() == false, label .. ": To Bank 'Move automatically' uit blijft uit")
  check(db.fixedOn.toBank == false, label .. ": vaste groep To Bank staat uit (nieuw, standaard uit)")
  check(ch.order[1] == "drinks" and ch.collapsed.craft, label .. ": volgorde en ingeklapt blijven")
  check(ch.folded.craft and ch.quickOrder[1] == "craft" and not db.chars[ALT].quickOrder and not db.chars[ALT].folded,
    label .. ": snelbalk en ingeklapte groepen blijven per personage bewaard")
  check(ch.hiddenGroups.drinks and not db.chars[ALT].hiddenGroups, label .. ": verborgen groepen per karakter bewaard")
  check(ch.hidden[1234] and ch.keep[4599] and ch.panelSide == "left", label .. ": verborgen/bewaard/paneelkant blijven")
  check(ch.hideBagSlots == true and not asked("CAREFREEBAG_BAGBAR"), label .. ": tassenbalk-vraag niet opnieuw")
  check(ch.snap.bank and #ch.snap.bank >= 1, label .. ": onthouden bank blijft")
  check(ch.questMuted[2589] and db.aiLang == "fr" and db.shareQuestIDs and not db.chars[ALT].questMuted, label .. ": meldingen en item-ID keuze blijven per karakter/account")
  check(ch.questMuted[4599] == 1900000000, label .. ": tijdstip van uitstel blijft gelijk")
  check(ch.questOffered and ch.questOffered[5003], label .. ": al gevraagde quest-items blijven onthouden")
  check(ch.questLinks[5085][12813] and not (db.chars[ALT].questLinks or {})[5085], label .. ": questkoppeling blijft op de juiste realm")
  check(ch.stacksApart == true and NS.StacksTogether() == false, label .. ": 'Show stacks together' uit blijft uit")
  check(ch.stock and ch.stock[4599] == 20 and ch.stock[2589] == 0 and ch.ahMail[4599] == 6 and ch.ahListOff == true and db.ahListPos.x == 50 and db.ahEnoughOpen and db.ahListSize.h == 400 and db.vendorItems[159], label .. ": 'Keep N' per item blijft (ook 0 = naar de bank)")
  check(db.lang == "nl" and db.autoSell == true and db.autoSellAsked == true and db.mailAlwaysAuto == false, label .. ": taal en Auto Sell blijven")
  check(db.showSort == true and db.maxCols == 10 and db.maxViewH == 300 and db.autoBags == false and db.lootPanel == false, label .. ": opties blijven")
  check(db.fixedOn.boe == false and db.fixedOn.keys == true, label .. ": vaste groepen aan/uit blijven")
  check(db.mailSubject == false, label .. ": onderwerp-optie blijft")
  check(db.miniSlots == 7 and db.miniPos and db.miniPos.x == 100, label .. ": Recent loot: aantal vakjes en plek blijven")
  check(ch.miniOpen == true and ch.miniRecent and ch.miniRecent[1] == 2589 and ch.miniRecent[2] == 4599, label .. ": Recent loot: open en lijst blijven")
  check(ch.miniRecent[3] == 7777 and ch.miniGone and ch.miniGone[7777] and ch.miniGone[7777].k == "sold", label .. ": Recent loot: verkocht item (grijs) blijft")
  check(db.statsShare == true and db.statsID == "abc123" and db.statsDevShow == false, label .. ": stats-keuze blijft (geen nieuwe vraag)")
  check(db.setWarnings == false and db.gearNotice == true, label .. ": setwaarschuwingen en statistiekmelding blijven bewaard")
  check(db.collected.x1.opens == 7 and db.statsReceived.packets == 3, label .. ": ontvangen stats blijven")
  check(not asked("CAREFREEBAG_STATS"), label .. ": stats-vraag niet opnieuw")
  check(db.chars[ALT] and db.chars[ALT].snap.name == "Thrall Stormrage", label .. ": ander karakter blijft")
  local sec = NS.SectionOf({ itemID = 2589, classID = 7, subclassID = 0, quality = 1 })
  check(sec == "drinks", label .. ": Linen Cloth staat in Drinks, niet in Other: " .. tostring(sec))
end

-- 1. Gewone update, WoW geeft de realm
CarefreeBagDB = SAVED()
KeptAll(Load(), "update")
check(CarefreeBagDB.lastRealm == REALM, "realm onthouden")
check(CarefreeBagDB.lastVersion ~= "1.10.1", "versie bijgewerkt")

-- 2. Volgende login: WoW geeft geen realm (zo ging het mis op 2026-11-21)
REALM = ""
KeptAll(Load(), "geen realm")
do
  local ns = Load()
  local own = CarefreeBagDB.chars[ME]
  local stack = BAGS[0][2]
  BAGS[0][2] = nil
  DRIVER:Fire("OnEvent", "BAG_UPDATE_DELAYED"); RunTimers()
  check(ns.charKeyUnsure and own.questMuted[2589], "geen onzekere karakterdata wissen")
  BAGS[0][2] = stack
  REALM = "Some Realm 1 PvE"
  NOW = NOW + 2
  DRIVER:Fire("OnEvent", "BAG_UPDATE_DELAYED"); RunTimers()
  check(not own.questMuted[2589] and own.questMuted[4599] == 1900000000, "na realmherstel opnieuw gevonden item weer melden")
  REALM = ""
end

-- 3. Geen realm en nog geen lastRealm (gegevens van vóór deze fix): eigen sleutel teruggevonden
CarefreeBagDB = SAVED()
KeptAll(Load(), "geen realm, oude gegevens")

-- 4. Herstel: de fout is al gebeurd (sleutel "Naam-" met sjabloongroepen en een nieuwere snapshot)
CarefreeBagDB = SAVED()
CarefreeBagDB.chars[ME].groupHintSeen = nil
CarefreeBagDB.chars["Thrall Frostwolf-"] = { cats = { { key = "consum", preset = "consum" } }, hideBagSlots = true, groupHintSeen = true,
  questMuted = { [4599] = true, [5555] = 1900000010 },
  hiddenGroups = { craft = true, consum = true },
  questLinks = { [5085] = { [5555] = true } },
  assign = { [5555] = "drinks", [6666] = "consum", [2589] = "consum" }, keep = { [7777] = true },
  snap = { name = "Thrall Frostwolf", bags = {}, bagsTime = 1, bank = { { id = 2589, n = 3 }, { id = 4599, n = 1 } }, bankTime = 2000 } }
CarefreeBagDB.chars["Thrall Stormrage-"] = { assign = {}, cats = {}, snap = { name = "Thrall Stormrage", bags = {}, bagsTime = 3000 } }
REALM = "Some Realm 1 PvE"
local NS = Load()
local ch = CarefreeBagDB.chars[ME]
check(ch.questMuted[5555] == 1900000010 and ch.questMuted[4599] == 1900000000, "herstel voegt uitstel samen zonder overschrijven")
check(ch.questLinks[5085][12813] and ch.questLinks[5085][5555], "herstel bewaart beide items van dezelfde quest")
check(ch.hiddenGroups.craft and not ch.hiddenGroups.consum, "herstel neemt alleen bestaande verborgen groepen over")
check(ch.snap.bank and #ch.snap.bank == 2 and ch.snap.bankTime == 2000, "herstel: nieuwere bank-snapshot overgenomen")
check(ch.assign[5555] == "drinks" and ch.keep[7777], "herstel: tijdens de fout gesleept/bewaard (naar een eigen groep) blijft")
check(ch.assign[6666] == nil and ch.assign[2589] == "drinks", "herstel: niets naar sjabloongroepen, eigen indeling wint")
check(CarefreeBagDB.chars["Thrall Stormrage-"], "herstel: Stormrage (zelfde voornaam) wacht tot hij zelf inlogt")
ch.assign[5555], ch.keep[7777] = nil, nil

KeptAll(NS, "herstel")

-- 5. Nieuw karakter zonder realm, terwijl de realm al eens bekend was: tijdelijk "Naam-",
-- met realm daarna onder de echte sleutel (nooit onder een geraden realm)
CarefreeBagDB = SAVED(); CarefreeBagDB.lastRealm = "Other Realm"
CarefreeBagDB.chars[ME] = nil
REALM = ""
NS = Load()
check(NS.charKey == "Thrall Frostwolf-" and not CarefreeBagDB.chars["Thrall Frostwolf-Other Realm"], "nieuw karakter zonder realm: niet onder een geraden realm (" .. keys() .. ")")
CarefreeBagDB.chars["Thrall Frostwolf-"].hideBagSlots = false
REALM = "Some Realm 1 PvE"
NS = Load()
check(NS.charKey == ME and not CarefreeBagDB.chars["Thrall Frostwolf-"] and CarefreeBagDB.chars[ME].hideBagSlots == false, "daarna met realm: verhuisd naar de echte sleutel (" .. keys() .. ")")

-- 6. De maker (Johan) had een eigen groep "To Bank": die wordt de vaste groep To Bank (#32).
-- Eerst zonder realm (sleutel niet zeker): nog niets omzetten.
local function LoadAsMaker()
  local NS = {}; CFB_NS = NS
  POPUPS = {}
  LoadAddon(NS)
  NS.STATS_COLLECTORS[NS.NameHash("Thrall Frostwolf")] = true
  DRIVER:Fire("OnEvent", "ADDON_LOADED", "CarefreeBag"); DRIVER:Fire("OnEvent", "PLAYER_LOGIN"); RunTimers()
  return NS
end
CarefreeBagDB = SAVED(); CarefreeBagDB.lastRealm = "Some Realm 1 PvE"
REALM = ""
NS = LoadAsMaker()
ch = CarefreeBagDB.chars[ME]
check(#ch.cats == 3 and ch.assign[118] == "tobank" and not ch.toBankDone, "maker zonder realm: nog niets omgezet")
REALM = "Some Realm 1 PvE"
NS = LoadAsMaker()
ch = CarefreeBagDB.chars[ME]
check(#ch.cats == 2 and ch.cats[1].key == "drinks" and ch.cats[2].key == "craft", "maker: eigen groep To Bank weg, andere groepen blijven")
check(ch.assign[118] == "toBank" and ch.assign[2589] == "drinks", "maker: items van To Bank staan in de vaste groep")
check(ch.order[3] == "toBank" and ch.order[1] == "drinks", "maker: zelfde plek in de volgorde")
check(ch.keepGroups.toBank and ch.keepGroups.tobank == nil, "maker: 'Always keep' gaat mee")
check(ch.hiddenGroups.toBank and not ch.hiddenGroups.tobank, "maker: verborgen To Bank blijft verborgen")
check(ch.folded.toBank and not ch.folded.tobank, "maker: ingeklapte To Bank blijft ingeklapt")
check(CarefreeBagDB.fixedOn.toBank == true and ch.bankAutoOff == true, "maker: vaste groep aan, eigen schakelaar blijft")
check(NS.SectionOf({ itemID = 118, classID = 0, subclassID = 1, quality = 1 }) == "toBank", "maker: potion staat in To Bank")
check(table.concat(CarefreeBagDB.events or {}, "\n"):find("is now the fixed group To Bank (1 items)", 1, true), "maker: omzetting staat in de events")
local n = 0; for _, k in ipairs(NS.FixOrder()) do if k == "toBank" then n = n + 1 end end
check(n == 1, "maker: To Bank één keer in de volgorde")
check(CarefreeBagDB.chars[ALT].cats and #CarefreeBagDB.chars[ALT].cats == 0, "maker: ander karakter niet aangeraakt")
