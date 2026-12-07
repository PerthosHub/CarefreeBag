local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end
-- Rechtsklik tijdens traden = alle stapels van dat vakje in het trade-venster (max 6).
ITEMS = {
  [2589] = { name = "Linen Cloth", quality = 1, stack = 20, bind = 0, icon = 4, price = 10 },
}
BAGS[0] = { n = 16 }
for i = 1, 3 do BAGS[0][i] = { itemID = 2589, count = 20 } end
LOADED_ADDONS = {}

local TRADE = {}
TradeFrame = { shown = false, IsShown = function(self) return self.shown end }
function GetTradePlayerItemInfo(i) return TRADE[i] and ITEMS[TRADE[i].itemID].name or nil end
function GetTradePlayerItemLink(i) return TRADE[i] and ("|cff|Hitem:" .. TRADE[i].itemID .. "|h[x]|h|r") or nil end
function ClickTradeButton(i) TRADE[i], CURSOR = CURSOR, TRADE[i] end

local NS = {}
LoadAddon(NS)
local function E(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
local function Tile(id) for _, f in ipairs(ALLFRAMES) do if f.isCarefreeItem and f.shown and f.group and f.group.itemID == id then return f end end end
local function Count() local n = 0; for i = 1, 7 do if TRADE[i] then n = n + 1 end end; return n end
CarefreeBagDB = { lang = "en", autoBags = false }
E("ADDON_LOADED", "CarefreeBag"); E("PLAYER_LOGIN")
SlashCmdList.CAREFREEBAG("show"); E("BAG_UPDATE_DELAYED")

-- Rechtsklik zoals in het spel: PreClick, daarna zet WoW zelf het aangeklikte vakje erin.
local function RightClick(t)
  local bag, slot = t:GetBagID(), t:GetID()
  t:Fire("PreClick", "RightButton")
  for i = 1, 6 do
    if not TRADE[i] then TRADE[i], BAGS[bag][slot] = BAGS[bag][slot], nil; break end
  end
  RunTimers()
end

local t = Tile(2589)
check(t and #t.group.slots == 3, "linnen = 1 vakje met 3 stapels")

TradeFrame.shown = true
RightClick(t)
check(Count() == 3, "alle 3 stapels in het trade-venster: " .. Count())
check(CURSOR == nil, "niets aan de muis")

-- Venster bijna vol: alleen wat past, nooit vakje 7.
TRADE = {}
for i = 1, 4 do TRADE[i] = { itemID = 2589, count = 1 } end
for i = 1, 3 do BAGS[0][i] = { itemID = 2589, count = 20 } end
E("BAG_UPDATE_DELAYED")
RightClick(Tile(2589))
check(Count() == 6 and not TRADE[7], "vol venster: 6 vakjes, niet meer: " .. Count())
check(CURSOR == nil, "wat niet past blijft in de tas")

-- WoW zette niets in het venster (bijv. soulbound): wij ook niet.
TRADE = {}
for i = 1, 3 do BAGS[0][i] = { itemID = 2589, count = 20 } end
E("BAG_UPDATE_DELAYED")
Tile(2589):Fire("PreClick", "RightButton"); RunTimers()
check(Count() == 0, "eerste niet toegevoegd: rest ook niet")

-- Geen trade open: rechtsklik doet niets extra's.
TradeFrame.shown = false
RightClick(Tile(2589))
check(Count() == 1, "zonder trade alleen wat WoW zelf doet")
check(CarefreeBagDB.lastError == nil, "geen fout: " .. tostring(CarefreeBagDB.lastError))
