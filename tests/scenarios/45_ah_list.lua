local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end
-- Lijstje "Running low" bij het AH: opent ernaast, klik = zoeken, gekocht = "in your mail" tot het in je tas zit.
ITEMS = {
  [118] = { name = "Healing Potion", quality = 1, stack = 5, bind = 0, icon = 1, price = 5 },
  [159] = { name = "Spring Water", quality = 1, stack = 20, bind = 0, icon = 2, price = 5 },
  [777] = { name = "Soulbound Thing", quality = 1, stack = 20, bind = 1, icon = 3, price = 5 },
}
BAGS[0] = { n = 16, [1] = { itemID = 118, count = 2 }, [2] = { itemID = 159, count = 20 } }
local SUCCESS = {}
C_AuctionHouse = {
  ConfirmCommoditiesPurchase = function() end, PlaceBid = function() end,
  GetAuctionInfoByID = function(a) return a == 55 and { itemKey = { itemID = 159 } } or nil end,
}
local NS = {}
LoadAddon(NS)
local function E(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
CarefreeBagDB = { lang = "en", autoBags = false, autoSellAsked = true, autoSell = false }
E("ADDON_LOADED", "CarefreeBag"); E("PLAYER_LOGIN"); RunTimers()
local function Logged(pat) for _, l in ipairs(CarefreeBagDB.log) do if l:find(pat, 1, true) then return true end end end
local stock = NS.Stock()
local function Row(name) for _, f in ipairs(ALLFRAMES) do if f.item and type(f.item) == "table" and f.item.want and f.item.name == name and f.shown then return f end end end

AuctionHouseFrame = CreateFrame("Frame", "AuctionHouseFrame")
local function OpenAH() AuctionHouseFrame:Show(); E("AUCTION_HOUSE_SHOW") end
local function CloseAH() AuctionHouseFrame:Hide(); E("AUCTION_HOUSE_CLOSED") end

-- geen stash: klein venster met uitleg (0 = naar de bank telt niet als stash)
stock[159] = 0; OpenAH()
local W0 = CarefreeBagLowList
check(W0 and W0:IsShown() and W0.empty.shown and not W0.hint.shown and not W0.head.shown and not W0.all.shown and Logged("ah list: shown: explanation, no stashes yet"), "geen stash: uitleg")
local MIN = W0:GetHeight()
check(MIN == 60 + 4 * 30 + 64, "uitleg: minimale hoogte (4 regels)")
-- Never show: blijft nu nog staan, volgend bezoek weg, per karakter
W0.never:SetChecked(true); W0.never:Fire("OnClick")
check(NS.CharEntry().ahListOff and W0:IsShown() and Logged("ah list: never show on"), "Never show: onthouden, venster nog open")
CloseAH(); OpenAH()
check(not W0:IsShown() and Logged("ah list: not shown: never show is on"), "volgend bezoek: weg, reden in de log")
-- nieuwe stash: meteen weer open, want je staat bij het AH
NS.StockStep(118, true); RunTimers()
check(stock[118] == 1 and not NS.CharEntry().ahListOff and W0:IsShown() and not W0.empty.shown and W0.hint.shown and not W0.never:GetChecked(), "nieuwe stash: lijst weer open")
-- ander aantal van een bestaande stash: Never show blijft
W0.never:SetChecked(true); W0.never:Fire("OnClick"); CloseAH()
NS.StockStep(118, true); OpenAH()
check(stock[118] == 2 and NS.CharEntry().ahListOff and not W0:IsShown(), "bestaande stash veranderen: blijft weg")
CloseAH()
-- nieuwe stash zonder AH: volgend bezoek weer open; vinkje terug uit werkt ook
NS.StockStep(159, true); RunTimers()
check(not W0:IsShown(), "niet bij het AH: niets openen")
OpenAH(); check(W0:IsShown(), "volgend bezoek: weer open")
W0.never:SetChecked(true); W0.never:Fire("OnClick"); W0.never:SetChecked(false); W0.never:Fire("OnClick"); CloseAH(); OpenAH()
check(W0:IsShown(), "vinkje weer uit: blijft tonen")
CloseAH()
-- alleen een gebonden item: geen lijst en geen uitleg
stock[118] = nil; stock[159] = nil; stock[777] = 5; OpenAH()
check(not W0:IsShown() and Logged("ah list: not shown: only soulbound"), "alleen gebonden: niets tonen")
CloseAH(); stock[777] = nil
-- uitleg open en dan alleen een gebonden item instellen: dicht, met reden
OpenAH(); check(W0:IsShown(), "weer geen stash: uitleg")
NS.StockStep(777, true); RunTimers()
check(not W0:IsShown() and Logged("ah list: closed: only soulbound"), "gebonden item ingesteld: dicht, reden in de log")
CloseAH(); stock[777] = nil
-- Never show geldt per karakter (tweede karakter met dezelfde voornaam)
NS.CharEntry().ahListOff = true
MY_SURNAME = "Bankalt"; NS.charKey = nil
check(not NS.CharEntry().ahListOff, "ander karakter, zelfde voornaam: eigen instelling")
OpenAH(); check(W0:IsShown() and not W0.never:GetChecked(), "ander karakter: lijst gewoon open"); CloseAH()
MY_SURNAME = nil; NS.charKey = nil
check(NS.CharEntry().ahListOff, "terug: Never show nog aan"); NS.CharEntry().ahListOff = nil

-- niets tekort: venster met alleen de groep Enough (dicht); klik op de kop = open, onthouden
stock[159] = 20; OpenAH()
local win = CarefreeBagLowList
check(win and win:IsShown() and win.head.shown and win.head.text.text == "Enough (1)" and not Row("Spring Water"), "niets tekort: alleen 'Enough (1)', dicht")
check(win.solid and win.solid.shown ~= false, "dichte achtergrond")
win.head:Fire("OnClick")
check(CarefreeBagDB.ahEnoughOpen and Row("Spring Water") and Row("Spring Water").count.text:find("20/20", 1, true) and Logged("ah list: Enough opened"), "kop klikken: groep open, 20/20")
CloseAH()

-- tekort: lijstje naast het AH, gebonden items niet
stock[118] = 5; stock[159] = 40; stock[777] = 5; OpenAH()
check(win and win:IsShown(), "tekort: lijstje open")
check(win.points[1][1] == "TOPLEFT" and win.points[1][2] == AuctionHouseFrame, "naast het AH")
check(Row("Healing Potion").count.text:find("2/5", 1, true) and Row("Spring Water").count.text:find("20/40", 1, true), "wat je hebt / wilt")
check(not Row("Soulbound Thing"), "gebonden bij oppakken: niet in het lijstje")
check(not win.all.shown, "zonder Auctionator: geen knop 'Search all'")

-- zoeken in WoW's eigen zoekbalk
local searched
AuctionHouseFrame.SearchBar = { IsVisible = function() return true end, SetSearchText = function(_, t) searched = t end, StartSearch = function() searched = searched .. "!" end }
Row("Healing Potion"):Fire("OnClick", "LeftButton")
check(searched == "Healing Potion!", "klik: meteen zoeken in WoW's zoekbalk")

-- wegklikken: blijft weg tot het volgende bezoek
win:Hide(); E("BAG_UPDATE_DELAYED")
check(not win:IsShown(), "weggeklikt: blijft weg")
CloseAH()

-- met Auctionator: één of alles
local got
Auctionator = { API = { v1 = { MultiSearchExact = function(who, names) got = who .. ":" .. table.concat(names, ",") end } } }
OpenAH()
check(win:IsShown() and win.all.shown, "volgend bezoek: weer open, met 'Search all'")
Row("Spring Water"):Fire("OnClick", "LeftButton")
check(got == "CarefreeBag:Spring Water", "klik: exact zoeken in Auctionator")
win.all:Fire("OnClick")
check(got == "CarefreeBag:Spring Water,Healing Potion", "Search all: alles wat je nog moet kopen, meeste tekort eerst")
check(Row("Healing Potion").stock.text == "5" and Row("Spring Water").stock.text == "40", "Keep N op het icoon")

-- kopen: pas geteld als de server ja zegt
C_AuctionHouse.ConfirmCommoditiesPurchase(118, 3); E("COMMODITY_PURCHASE_FAILED")
check(not NS.CharEntry().ahMail[118], "kopen mislukt: niet geteld")
C_AuctionHouse.ConfirmCommoditiesPurchase(118, 3); E("COMMODITY_PURCHASE_SUCCEEDED")
local r = Row("Healing Potion")
check(r.item.done and r.item.sect == 3 and r.note.text:find("Bought: 3 in your mail", 1, true) and r.count.text:find("2/5", 1, true), "gekocht: in de post (groep Enough), tas nog 2/5")
win.all:Fire("OnClick")
check(got == "CarefreeBag:Spring Water", "Search all slaat gekochte items over")
C_AuctionHouse.PlaceBid(55, 100); E("AUCTION_HOUSE_PURCHASE_COMPLETED", 55)
check(NS.CharEntry().ahMail[159] == 1 and not Row("Spring Water").item.done, "los item gekocht: 1 in de post, nog niet genoeg")
CloseAH()
check(not win:IsShown(), "AH dicht: lijstje dicht")

-- mailbox: de echte inhoud telt
INBOX = { { { 118, 3 } } }
function GetInboxNumItems() return #INBOX, #INBOX end
function GetInboxItem(i, a) local x = INBOX[i] and INBOX[i][a]; if x then return "x", x[1], 1, x[2] end end
E("MAIL_INBOX_UPDATE")
check(NS.CharEntry().ahMail[159] == 1, "mailbox dicht: niets veranderen")
MailFrame.shown = true; E("MAIL_INBOX_UPDATE")
check(NS.CharEntry().ahMail[118] == 3 and not NS.CharEntry().ahMail[159], "mailbox open: wat er echt in zit telt")
INBOX = {}; BAGS[0][1].count = 5; E("MAIL_INBOX_UPDATE"); MailFrame.shown = false; E("BAG_UPDATE_DELAYED")
OpenAH()
check(Row("Healing Potion") and Row("Healing Potion").item.enough and Row("Healing Potion").item.sect == 3 and Row("Spring Water").item.sect == 1, "opgehaald: naar de groep Enough")
CloseAH()

-- verkoopt een vendor het onbeperkt: eigen groep onder de AH-lijst (Johan, 2026-12-28)
ITEMS[33] = { name = "Vendor Reagent", quality = 1, stack = 20, bind = 0, icon = 4, price = 5 }
ITEMS[34] = { name = "Rare Recipe Part", quality = 1, stack = 20, bind = 0, icon = 5, price = 5 }
stock[33] = 5; stock[34] = 5; OpenAH()
check(Row("Vendor Reagent"), "nog geen vendor gezien: staat erin")
CloseAH()
function GetMerchantNumItems() return 2 end
function GetMerchantItemID(i) return 32 + i end
function GetMerchantItemInfo(i) return "x", 1, 99999999, 1, i == 1 and -1 or 2, true, true, nil end
MerchantFrame.shown = true; E("MERCHANT_SHOW"); MerchantFrame.shown = false; E("MERCHANT_CLOSED")
OpenAH()
local function Y(f) return f.points[1][5] end
check(Row("Vendor Reagent").item.sect == 2 and win.vhead.shown and win.vhead.text.text == "Buy from a vendor (1)", "vendor verkoopt het: eigen groep")
check(Row("Rare Recipe Part").item.sect == 1, "beperkte voorraad: gewoon bij het AH")
check(Y(Row("Rare Recipe Part")) > Y(win.vhead) and Y(win.vhead) > Y(Row("Vendor Reagent")) and Y(Row("Vendor Reagent")) > Y(win.head), "volgorde: AH, vendor, Enough")
win.all:Fire("OnClick")
check(got == "CarefreeBag:Spring Water,Rare Recipe Part", "Search all slaat vendor-items over")
check(Logged("ah list: shown: 2 to buy, 1 from vendor, 1 enough"), "log: aantallen per groep")

-- Shift + muiswiel: Keep N veranderen; regel blijft op zijn plek tot het venster dicht gaat
local r = Row("Vendor Reagent")
local function Wheel(d) r:Fire("OnMouseWheel", d); RunTimers() end
Wheel(-1)
check(stock[33] == 5, "zonder Shift: niets veranderen")
SHIFT = true
Wheel(-1)
check(stock[33] == 4 and r.count.text:find("0/4", 1, true), "Shift + omlaag: 5 -> 4")
Wheel(-1); Wheel(-1); Wheel(-1)
check(stock[33] == 1 and not r.item.off, "omlaag tot 1: nog gewoon")
Wheel(-1)
check(stock[33] == 0 and r.item.off and r.count.text:find("bank", 1, true) and r.strike.shown, "0: grijs, doorgestreept, 'bank'")
Wheel(-1)
check(stock[33] == nil and Row("Vendor Reagent") == r and r.count.text:find("off", 1, true), "onder 0: uit, regel blijft op zijn plek")
check(r.note.text:find("Not on this list next time", 1, true), "uitleg: volgende keer weg")
win.all:Fire("OnClick")
check(not got:find("Vendor Reagent", 1, true), "Search all slaat uitgezette items over")
E("BAG_UPDATE_DELAYED")
check(Row("Vendor Reagent") == r, "tas verandert: regel blijft staan")
Wheel(1)
check(stock[33] == 1 and not r.item.off and not r.strike.shown, "terugscrollen: weer aan")
Wheel(-1); Wheel(-1)
check(stock[33] == nil and Logged("ah list: keep 33 = off"), "weer uit, en in de log")
check(not Logged("keep in bags 33"), "vanuit het AH-lijstje: geen tas-logregel")
-- bovenste regel uitzetten: blijft bovenaan (zonder vaste volgorde zou hij naar onderen schuiven)
local top = Row("Rare Recipe Part")
r = top
for _ = 1, 5 do Wheel(-1) end
check(stock[34] == 0 and Row("Rare Recipe Part") == top and top.item.off, "bovenste regel op 0: blijft op zijn plek")
Wheel(1)
check(stock[34] == 1 and Row("Rare Recipe Part") == top, "terug naar 1: nog steeds op zijn plek")
SHIFT = false
CloseAH(); OpenAH()
check(not Row("Vendor Reagent") and Row("Rare Recipe Part"), "volgend bezoek: uitgezet item is weg")
CloseAH()

-- volgorde: meeste tekort bovenaan, na een aankoop opnieuw; genoeg gekocht = naar Enough, ook na Shift + wiel
stock[34] = 30; OpenAH()
check(Y(Row("Rare Recipe Part")) > Y(Row("Spring Water")), "30 tekort boven 20 tekort")
C_AuctionHouse.ConfirmCommoditiesPurchase(34, 15); E("COMMODITY_PURCHASE_SUCCEEDED")
check(Y(Row("Spring Water")) > Y(Row("Rare Recipe Part")) and Row("Rare Recipe Part").item.miss == 15, "deel gekocht: zakt onder wat je meer mist")
SHIFT = true; Row("Rare Recipe Part"):Fire("OnMouseWheel", -1); RunTimers(); SHIFT = false
check(stock[34] == 25 and Row("Rare Recipe Part").stock.text == "25", "Shift + wiel: getal op het icoon gaat mee")
C_AuctionHouse.ConfirmCommoditiesPurchase(34, 10); E("COMMODITY_PURCHASE_SUCCEEDED")
check(Row("Rare Recipe Part").item.sect == 3, "genoeg gekocht: naar Enough, ook na Shift + wiel")
CloseAH(); stock[34] = 1; NS.CharEntry().ahMail[34] = nil
-- een ander item kopen: het item dat je net veranderde blijft in zijn groep
OpenAH()
SHIFT = true; Row("Healing Potion"):Fire("OnMouseWheel", 1); RunTimers(); SHIFT = false
C_AuctionHouse.ConfirmCommoditiesPurchase(34, 1); E("COMMODITY_PURCHASE_SUCCEEDED")
check(Row("Healing Potion").item.buy and Row("Healing Potion").item.sect == 3 and Row("Rare Recipe Part").item.sect == 3, "ander item gekocht: veranderd item blijft in zijn groep")
CloseAH(); stock[118] = 5; NS.CharEntry().ahMail[34] = nil
-- vendor-item waar je genoeg van hebt: gewoon in Enough, met regeltje
CarefreeBagDB.vendorItems[118] = true; OpenAH()
check(Row("Healing Potion").item.sect == 3 and Row("Healing Potion").note.text:find("Also sold by a vendor", 1, true) and not win.vhead.shown, "genoeg vendor-item: in Enough, met regeltje")
CloseAH(); CarefreeBagDB.vendorItems[118] = nil

-- CarefreeBuddy's boodschappenlijst staat al naast het AH: daarnaast
CarefreeBuddyShopping = CreateFrame("Frame", "CarefreeBuddyShopping"); OpenAH()
check(win.points[1][2] == CarefreeBuddyShopping, "naast de lijst van CarefreeBuddy")
-- veel events tegelijk (scan van Auctionator): één keer bijwerken, en niet voor andere items
do
  local fills, oldList = 0, NS.LowList
  NS.LowList = function(...) fills = fills + 1; return oldList(...) end
  for _ = 1, 50 do DRIVER:Fire("OnEvent", "GET_ITEM_INFO_RECEIVED", 118, true) end
  RunTimers()
  check(fills == 1, "50 events: één keer bijwerken (" .. fills .. ")")
  for _ = 1, 50 do DRIVER:Fire("OnEvent", "GET_ITEM_INFO_RECEIVED", 99999, true) end
  RunTimers()
  check(fills == 1, "andere items: niet bijwerken")
  NS.LowList = oldList
end
CarefreeBuddyShopping:Hide()
check(win.points[1][2] == AuctionHouseFrame, "Buddy's lijst dicht: weer naast het AH")
CloseAH()

-- rechts geen plek: links van het AH
UIParent.w = 1000
function AuctionHouseFrame:GetLeft() return 400 end
function AuctionHouseFrame:GetRight() return 900 end
OpenAH()
check(win.points[1][1] == "TOPRIGHT" and win.points[1][3] == "TOPLEFT", "rechts geen plek: links van het AH")
CloseAH()
-- smal scherm: Buddy's lijst is half over het AH geschoven; wij gaan dan links, niet er bovenop
function CarefreeBuddyShopping:GetLeft() return 460 end
function CarefreeBuddyShopping:GetRight() return 1000 end
CarefreeBuddyShopping:Show(); OpenAH()
check(win.points[1][1] == "TOPRIGHT" and win.points[1][2] == AuctionHouseFrame, "smal scherm met Buddy: links van het AH")
CarefreeBuddyShopping:Hide()
-- verslepen geldt alleen voor dit bezoek: volgende keer weer naast het AH
win:ClearAllPoints(); win:SetPoint("CENTER", UIParent, "CENTER", 10, 10); win:Fire("OnDragStop"); CloseAH(); OpenAH()
check(win.points[1][2] == AuctionHouseFrame and not CarefreeBagDB.ahListPos, "versleept: volgend bezoek weer naast het AH")

-- groter/kleiner slepen: onthouden; past niet alles, dan scrollen (Shift + wiel blijft het aantal)
for id = 200, 215 do ITEMS[id] = { name = "Filler " .. id, quality = 1, stack = 20, bind = 0, icon = 9, price = 5 }; stock[id] = 3 end
CloseAH(); OpenAH()
win.grip:Fire("OnMouseDown", "LeftButton"); win:SetSize(320, 250); win.grip:Fire("OnMouseUp")
check(CarefreeBagDB.ahListSize and CarefreeBagDB.ahListSize.w == 320 and CarefreeBagDB.ahListSize.h == 250 and Logged("ah list: resized to 320x250"), "sleephoek: grootte onthouden")
check(win:GetHeight() == 250 and win.contentH > win.viewH, "te lang: venster blijft 250 hoog, lijst scrollt")
win.scroll:Fire("OnMouseWheel", -1)
check(win.offset == 30, "muiswiel: lijst schuift een regel")
for _ = 1, 100 do win.scroll:Fire("OnMouseWheel", -1) end
check(win.offset == win.contentH - win.viewH, "niet verder dan het einde")
CloseAH(); OpenAH()
check(win:GetWidth() == 320 and win.offset == 0, "volgend bezoek: zelfde breedte, weer bovenaan")
check(Logged("ah list: scrolled"), "scrollen: logregel")
-- Shift + wiel op een regel in Enough: blijft in Enough, ook als hij nu tekort is
SHIFT = true
local hp = Row("Healing Potion")
hp:Fire("OnMouseWheel", 1); RunTimers()
check(stock[118] == 10 and Row("Healing Potion") == hp and hp.item.buy and hp.item.sect == 3, "Enough-regel omhoog: blijft in Enough tot het venster dicht gaat")
hp:Fire("OnMouseWheel", -1); RunTimers()
SHIFT = false
-- AH dicht terwijl je de hoek sleept: daarna past het venster zich weer gewoon aan
win.grip:Fire("OnMouseDown", "LeftButton"); win:SetHeight(999); CloseAH()
check(Logged("ah list: resize stopped (window closed)"), "dicht tijdens slepen: slepen gestopt")
OpenAH()
check(win:GetHeight() == 250, "volgend bezoek: hoogte weer zelf ingesteld")
for id = 200, 215 do stock[id] = nil end
CloseAH(); OpenAH()
CarefreeBagDB.ahListSize.h = 600; CloseAH(); OpenAH()
check(win:GetHeight() == MIN and win.contentH <= win.viewH, "korte lijst: krimpt tot 4 regels")
-- alleen breder slepen terwijl hij gekrompen is: het maximum blijft
win.grip:Fire("OnMouseDown", "LeftButton"); win:SetSize(340, MIN + 10); win.grip:Fire("OnMouseUp")
check(CarefreeBagDB.ahListSize.w == 340 and CarefreeBagDB.ahListSize.h == 600, "alleen breder: maximale hoogte blijft 600")
for id = 200, 230 do ITEMS[id] = { name = "Filler " .. id, quality = 1, stack = 20, bind = 0, icon = 9, price = 5 }; stock[id] = 3 end
CloseAH(); OpenAH()
check(win:GetHeight() == 600, "lange lijst: weer tot jouw maximum")
UIParent.h = 700; CarefreeBagDB.ahListSize.h = 5000; CloseAH(); OpenAH()
check(win:GetHeight() == 700 and CarefreeBagDB.ahListSize.h == 5000, "hoger dan dit scherm: past op het scherm")
CarefreeBagDB.ahListSize = nil; CloseAH(); OpenAH()
check(win:GetHeight() == 60 + 12 * 30 + 64, "nooit gesleept: hoogstens 12 regels")
for id = 200, 230 do stock[id] = nil end
check(CarefreeBagDB.lastError == nil, "geen fout: " .. tostring(CarefreeBagDB.lastError))
