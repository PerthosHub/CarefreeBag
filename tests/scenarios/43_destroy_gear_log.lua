local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end
-- Weggooien en aantrekken komen in de log (MiniBag.lua), zodat we zien waar een item bleef
-- (Johan, 2026-12-13: een blauw item verdween zonder dat een log zei hoe).
ITEMS = {
  [4599] = { name = "Cured Ham Steak", quality = 1, stack = 20, bind = 0, icon = 3, class = 0, sub = 5, price = 10 },
  [6000] = { name = "Big Mace", quality = 3, stack = 1, bind = 1, icon = 4, class = 2, price = 500 },
  [6001] = { name = "Old Sword", quality = 2, stack = 1, bind = 1, icon = 5, class = 2, price = 100 },
}
ITEMS[2589] = { name = "Linen Cloth", quality = 1, stack = 20, bind = 0, icon = 6, class = 7, price = 5 }
-- linnen blijft altijd liggen: helemaal lege tassen = laadscherm, dan kijkt Track niet
BAGS[0] = { n = 16, [1] = { itemID = 4599, count = 5 }, [9] = { itemID = 2589, count = 3 } }
INVENTORY = { [16] = 6001 }
function GetInventoryItemID(unit, slot) return INVENTORY[slot] end
DELETED = 0
function DeleteCursorItem() DELETED = DELETED + 1 end -- moet bestaan vóór het laden (hook)
LOADED_ADDONS = {}

local NS = {}
local function E(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
local function LogText() return table.concat(CarefreeBagDB.log or {}, "\n") end
CarefreeBagDB = { lang = "en", autoBags = false }
LoadAddon(NS)
E("ADDON_LOADED", "CarefreeBag"); E("PLAYER_LOGIN"); RunTimers()

-- Loot: de knots komt erbij
NOW = NOW + 10
BAGS[0][2] = { itemID = 6000, count = 1 }
E("BAG_UPDATE_DELAYED")
check(CFC().miniRecent[1] == 6000, "knots in recent loot")

-- Weggooien via WoW's vraag
NOW = NOW + 10
E("DELETE_ITEM_CONFIRM", "Big Mace", 3, true)
BAGS[0][2] = nil
DeleteCursorItem()
check(DELETED == 1, "het echte DeleteCursorItem draait nog")
E("BAG_UPDATE_DELAYED")
check(LogText():find("destroyed: %[Big Mace%] after WoW's question %(by "), "weggooien in de log: " .. LogText())
check(LogText():find("recent loot: 6000 %[Big Mace%] destroyed %(x1%)"), "recent loot zegt destroyed, niet used up")

-- Later iets opmaken = gewoon "used up" (geen oude weggooi-tijd)
NOW = NOW + 60
BAGS[0][1].count = 6; E("BAG_UPDATE_DELAYED")
NOW = NOW + 10
BAGS[0][1] = nil; E("BAG_UPDATE_DELAYED")
check(LogText():find("recent loot: 4599 %[Cured Ham Steak%] used up"), "opgemaakt = used up")

-- Weggooien zonder vraag (een addon): toch een regel
NOW = NOW + 10
function debugstack()
  return '[string "@Interface/AddOns/CarefreeBag/MiniBag.lua"]:120: in function <...>\n'
    .. '[string "@Interface/AddOns/CarefreeBag/Core.lua"]:116: in function <...>\n'
    .. '[string "@Interface/AddOns/Questdon/Modules/Cleanup.lua"]:325: in function <...>\n'
end
DeleteCursorItem()
debugstack = nil
check(LogText():find("destroyed: item on the cursor, no question from WoW %(by Questdon%)"), "weggooien zonder vraag, addon met submap: " .. LogText())
-- WoW's vraag afgekapt in de stack ("...") en daarna een gewone regel van Blizzard
NOW = NOW + 10
function debugstack() return '[string "@Interface/AddOns/Blizzard_StaticPopup/..."]:12: in function <...>\n' end
DeleteCursorItem()
debugstack = nil
check(LogText():find("%(by Blizzard_StaticPopup%)"), "weggooien zonder vraag, met de addon erbij: " .. LogText())

-- Aantrekken: één regel met wat aan en uit ging
NOW = NOW + 10
BAGS[0][3] = { itemID = 6000, count = 1 }; E("BAG_UPDATE_DELAYED")
NOW = NOW + 10
INVENTORY[16] = 6000; BAGS[0][3] = { itemID = 6001, count = 1 }
E("PLAYER_EQUIPMENT_CHANGED", 16); E("BAG_UPDATE_DELAYED")
check(LogText():find("gear: on 6000 %[Big Mace%] | off 6001"), "aantrekken in de log: " .. LogText())
local n = 0
for _, l in ipairs(CarefreeBagDB.log) do if l:find("gear:") then n = n + 1 end end
check(n == 1, "één gear-regel (" .. n .. ")")
