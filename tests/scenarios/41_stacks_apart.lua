local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end
-- #34 (gebruikersverzoek): vinkje "Show stacks together" in Advanced settings, per karakter.
-- Aan (standaard) = 20 + 10 linnen in één vakje met "2x". Uit = elke stapel een eigen vakje,
-- ook in het bankpaneel. Halve stapels samenvoegen in de tassen blijft gewoon.
ITEMS = {
  [2589] = { name = "Linen Cloth", quality = 1, stack = 20, bind = 0, icon = 4, class = 7, price = 5 },
}
BAGS[0] = { n = 8, [1] = { itemID = 2589, count = 20 }, [2] = { itemID = 2589, count = 10 } }
BANK_CONTAINER = -1; NUM_BANKBAGSLOTS = 0
BAGS[-1] = { n = 4, [1] = { itemID = 2589, count = 20 }, [2] = { itemID = 2589, count = 7 } }
LOADED_ADDONS = {}
function UnitName() return "Thrall" end
local function Load(surname, db)
  rawset(_G, "UnitNameUnmodified", function() return "Thrall", surname end)
  local NS = {}; CFB_NS = NS
  CarefreeBagDB = db
  LoadAddon(NS)
  DRIVER:Fire("OnEvent", "ADDON_LOADED", "CarefreeBag"); DRIVER:Fire("OnEvent", "PLAYER_LOGIN"); RunTimers()
  return NS
end
local function E(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
local from = 1 -- na opnieuw laden: alleen de vakjes van de nieuwe tas tellen
local function tiles(id) local n = 0 for i = from, #ALLFRAMES do local f = ALLFRAMES[i]; if f.isCarefreeItem and f.shown and f.group and f.group.itemID == id then n = n + 1 end end return n end
local function viewTiles() local t = {}; for _, f in ipairs(ALLFRAMES) do if f.link and f.shown and f.parent == CarefreeBagViewer.content then t[#t+1] = tostring(f.count.text) end end table.sort(t); return table.concat(t, ",") end
local function logged(txt) for _, l in ipairs(CarefreeBagDB.log or {}) do if l:find(txt, 1, true) then return true end end end
local function stacks() local n = 0 for s = 1, BAGS[0].n do local it = BAGS[0][s]; if it and it.itemID == 2589 then n = n + 1 end end return n end

local NS = Load("Frostwolf", { lang = "en", autoBags = false })
local ME = NS.charKey
SlashCmdList.CAREFREEBAG("show"); E("BAG_UPDATE_DELAYED")
E("BANKFRAME_OPENED"); E("BANKFRAME_CLOSED")
local bank = CarefreeBagDB.chars[ME].snap.bank
check(bank[1] and bank[1].n == 27 and bank[1].st and #bank[1].st == 2, "bank onthoudt de losse stapels (20 + 7)")

-- 1) Standaard aan: één vakje
check(NS.StacksTogether(), "standaard: stapels samen")
check(tiles(2589) == 1, "tas: 20 + 10 linnen in één vakje (" .. tiles(2589) .. ")")
CarefreeBagBankButton:Fire("OnClick"); RunTimers()
check(viewTiles() == "27", "bankpaneel: één vakje met 27 (" .. viewTiles() .. ")")
CarefreeBagViewer:Hide()

-- 2) Vinkje uit in Advanced settings
CarefreeBagOptionsButton:Fire("OnClick"); RunTimers()
local cb = CarefreeBagConfig.stacksCb
check(cb, "vinkje 'Show stacks together' in de opties")
check(cb.get() == true, "vinkje staat aan")
cb:SetChecked(false); cb:Fire("OnClick"); RunTimers()
check(CarefreeBagDB.chars[ME].stacksApart == true and not NS.StacksTogether(), "uit: per karakter opgeslagen")
check(logged("stacks together: off"), "log: stacks together: off")
check(tiles(2589) == 2, "tas: elke stapel een eigen vakje (" .. tiles(2589) .. ")")
check(stacks() == 2, "in de tassen niets verschoven")
CarefreeBagConfig:Hide()
CarefreeBagBankButton:Fire("OnClick"); RunTimers()
check(viewTiles() == "20,7", "bankpaneel: 20 en 7 apart (" .. viewTiles() .. ")")
CarefreeBagViewer:Hide()

-- 3) Halve stapels samenvoegen blijft (tas dicht, niets anders open)
BAGS[0][3] = { itemID = 2589, count = 5 }
CarefreeBagFrame:Hide(); E("BAG_UPDATE_DELAYED"); for _ = 1, 10 do RunTimers() end
check(stacks() == 2, "halve stapels 10 + 5 samengevoegd: 2 stapels (" .. stacks() .. ")")

-- 4) Ander karakter met dezelfde voornaam: eigen instelling (standaard aan)
BAGS[0] = { n = 8, [1] = { itemID = 2589, count = 20 }, [2] = { itemID = 2589, count = 10 } }
local db = CarefreeBagDB
from = #ALLFRAMES + 1
NS = Load("Stormrage", db)
check(NS.charKey ~= ME and NS.StacksTogether(), "Stormrage: stapels samen (eigen instelling)")
SlashCmdList.CAREFREEBAG("show"); E("BAG_UPDATE_DELAYED")
check(tiles(2589) == 1, "Stormrage: één vakje")
check(CarefreeBagDB.chars[ME].stacksApart == true, "Frostwolf houdt 'apart'")
print("lastError:", CarefreeBagDB.lastError)
