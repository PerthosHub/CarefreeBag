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

-- niets tekort: geen venster, wel een reden in de log
stock[159] = 20; OpenAH()
check(not (CarefreeBagLowList and CarefreeBagLowList:IsShown()) and Logged("ah list: not shown: nothing low"), "niets tekort: geen lijstje, reden in de log")
CloseAH()

-- tekort: lijstje naast het AH, gebonden items niet
stock[118] = 5; stock[159] = 40; stock[777] = 5; OpenAH()
local win = CarefreeBagLowList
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
check(got == "CarefreeBag:Healing Potion,Spring Water", "Search all: alles wat je nog moet kopen")

-- kopen: pas geteld als de server ja zegt
C_AuctionHouse.ConfirmCommoditiesPurchase(118, 3); E("COMMODITY_PURCHASE_FAILED")
check(not NS.CharEntry().ahMail[118], "kopen mislukt: niet geteld")
C_AuctionHouse.ConfirmCommoditiesPurchase(118, 3); E("COMMODITY_PURCHASE_SUCCEEDED")
local r = Row("Healing Potion")
check(r.item.done and r.note.text:find("Bought: 3 in your mail", 1, true) and r.count.text:find("2/5", 1, true), "gekocht: in de post, tas nog 2/5")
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
check(not Row("Healing Potion") and Row("Spring Water"), "opgehaald: uit het lijstje")
CloseAH()

-- verkoopt een vendor het onbeperkt: wel in het lijstje, met "Also sold by a vendor" (Johan, 2026-12-18)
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
check(Row("Vendor Reagent") and Row("Vendor Reagent").note.text:find("Also sold by a vendor", 1, true), "vendor verkoopt het: staat erin, met regeltje")
check(Row("Rare Recipe Part") and not Row("Rare Recipe Part").note.text:find("vendor", 1, true), "beperkte voorraad: geen vendor-regeltje")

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
-- zelf versleept: die plek
win:Fire("OnDragStop"); CloseAH(); OpenAH()
check(win.points[1][2] == UIParent and CarefreeBagDB.ahListPos, "zelf versleept: plek onthouden")
check(CarefreeBagDB.lastError == nil, "geen fout: " .. tostring(CarefreeBagDB.lastError))
