local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end
-- Wat niet op het AH kan (soulbound, quest, account-gebonden) krijgt geen verkoopadvies,
-- en de AH-prijs telt dan niet mee. Een BoE die nog niet gebonden is houdt het advies.
ITEMS = {
  [7068] = { name = "Elemental Fire", quality = 1, stack = 10, bind = 0, icon = 1, class = 7, price = 400 },
  [9000] = { name = "Shiny Ring", quality = 2, stack = 1, bind = 2, icon = 5, price = 500, class = 4 },
  [9001] = { name = "Worn Ring", quality = 2, stack = 1, bind = 2, icon = 5, price = 500, class = 4 },
}
BAGS[0] = { n = 16, [1] = { itemID = 7068, count = 10, bound = true }, [2] = { itemID = 9000, count = 1 },
  [3] = { itemID = 9001, count = 1, bound = true } }
LOADED_ADDONS = {}
function GetBuildInfo() return "11.0.0", "1", "", 16001 end
SHOWN = {} -- wat Auctionators eigen tooltipfuncties zouden tonen
local function Tipper(what) return function(_, price) SHOWN[#SHOWN + 1] = what .. " " .. tostring(price) end end
Auctionator = { API = { v1 = { GetAuctionPriceByItemLink = function() return 3000 end } },
  Tooltip = { AddAuctionTip = Tipper("auction"), AddAuctionMeanTip = Tipper("mean"), AddAuctionAgeTip = Tipper("age") } }
local NS = {}
LoadAddon(NS)
local function E(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
CarefreeBagDB = { lang = "en", autoBags = false, autoSellAsked = true, autoSell = false }
E("ADDON_LOADED", "CarefreeBag"); E("PLAYER_LOGIN")
SlashCmdList.CAREFREEBAG("show"); E("BAG_UPDATE_DELAYED"); RunTimers()
local function Tile(id) for _, f in ipairs(ALLFRAMES) do if f.isCarefreeItem and f.shown and f.group and f.group.itemID == id then return f end end end

-- 1. De reden per soort
check(NS.NoAH({ bound = true, bindType = 2 }) == "bound", "gebonden")
check(NS.NoAH({ quest = true }) == "quest item" and NS.NoAH({ bindType = 4 }) == "quest item", "quest-item")
check(NS.NoAH({ bindType = 1 }) == "binds on pickup", "loot die bij oppakken bindt")
check(NS.NoAH({ bindType = 8 }) == "account bound", "account-gebonden")
check(NS.NoAH({ bindType = 2 }) == nil and NS.NoAH({ bindType = 0 }) == nil, "BoE en gewone items kunnen op het AH")

-- 2. Tooltip: geen verkoopregel op een gebonden item, wel op een niet-gebonden BoE
local lines
local function Tip(id)
  lines = {}
  local tile = Tile(id)
  GameTooltip.GetOwner = function() return tile end
  GameTooltip.AddLine = function(_, l) lines[#lines + 1] = l end
  POSTCALL(GameTooltip) -- uit de mock: de haak van HookAHTooltip
  return table.concat(lines, " | ")
end
local s = Tip(9000)
check(s:find("Sell", 1, true),"niet-gebonden BoE: verkoopadvies: " .. s)
s = Tip(9001)
check(not s:find("Sell", 1, true), "soulbound ring: geen verkoopregel: " .. s)
s = Tip(7068)
check(not s:find("Sell", 1, true), "soulbound materiaal: geen verkoopregel: " .. s)


-- 3. Hover bij volle tassen: zegt dat de vendorprijs gebruikt wordt
local L = table.concat(NS.PriceLines({ link = "[Worn Ring]", noAH = "bound" }), " ")
check(L:find("can't be auctioned", 1, true), "prijsregel: niet te veilen: " .. L)

local function Ev(pat) for _, l in ipairs(CarefreeBagDB.log or {}) do if l:find(pat, 1, true) then return true end end end
check(Ev("ah: no sell advice on bound items (first: 9001)"), "log: waarom er geen regel was (één keer per reden)")

-- 4. Auctionators eigen AH-regels: weg op een gebonden item in onze tas, verder gewoon
local function Auc(owner)
  SHOWN = {}
  local tip = { GetOwner = function() return owner end }
  for _, f in ipairs({ "AddAuctionTip", "AddAuctionMeanTip", "AddAuctionAgeTip" }) do Auctionator.Tooltip[f](tip, 3000) end
  return table.concat(SHOWN, ",")
end
check(Auc(Tile(9001)) == "", "soulbound in onze tas: geen Auctionator-prijs")
check(Auc(Tile(9000)) == "auction 3000,mean 3000,age 3000", "niet-gebonden BoE: Auctionator ongewijzigd")
check(Auc({}) == "auction 3000,mean 3000,age 3000" and Auc(nil) == "auction 3000,mean 3000,age 3000", "andere vensters: Auctionator ongewijzigd")
check(Ev("ah: Auctionator price hidden on bound items (first: 9001)"), "log: Auctionator-prijs verborgen, met reden")

-- 5. Niet meer per item in de belangrijke momenten (vulde DB.events, log 11-12)
local function EvImp(pat) for _, l in ipairs(CarefreeBagDB.events or {}) do if l:find(pat, 1, true) then return true end end end
check(not EvImp("price hidden") and not EvImp("no sell advice"), "AH-regels niet in DB.events")
