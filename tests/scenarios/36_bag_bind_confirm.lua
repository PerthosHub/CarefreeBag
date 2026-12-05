local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end
-- Een BoE-tas vanzelf aandoen: WoW vraagt eerst "Bind to you?" (EQUIP_BIND_CONFIRM).
-- CarefreeBag wacht op jouw antwoord (niet de cursor leegmaken = Nee zeggen).
-- Nee gezegd: die tas deze sessie niet meer vanzelf, de volgende tas krijgt zijn beurt.
-- (Johan, 2026-12-04: twee nieuwe tassen van het AH gingen niet vanzelf aan.)

EQUIP = {}
CONTAINER_SLOTS = "%d Slot %s"
function C_Container.ContainerIDToInventoryID(c) return 30 + c end
function GetInventoryItemID(_, inv) return EQUIP[inv - 30] end
function GetInventoryItemLink(_, inv) local id = EQUIP[inv - 30]; return id and ("|cff|Hitem:" .. id .. "|h[" .. ITEMS[id].name .. "]|h|r") end
C_TooltipInfo = { GetBagItem = function(b, s)
  local it = BAGS[b] and BAGS[b][s]; if not it then return nil end
  local d = ITEMS[it.itemID]
  return { lines = { { leftText = d.name }, d.slots and { leftText = d.slots .. " Slot Bag" } or nil } }
end }
local origPick = C_Container.PickupContainerItem
function C_Container.PickupContainerItem(b, s)
  local before = CURSOR; origPick(b, s)
  if CURSOR and CURSOR ~= before then CURSOR_FROM = { b, s } end
end
local function DoPut(c, cur, from)
  local d, old = ITEMS[cur.itemID], EQUIP[c]
  local inside = {}
  for s = 1, (BAGS[c] and BAGS[c].n or 0) do if BAGS[c][s] then inside[#inside + 1] = BAGS[c][s] end end
  local nb = { n = d.slots }
  for i, it in ipairs(inside) do nb[i] = it end
  BAGS[c], EQUIP[c] = nb, cur.itemID
  BAGS[from[1]][from[2]] = old and { itemID = old, count = 1 } or nil
end
-- Zoals WoW: een BoE-tas aandoen = eerst de vraag; de tas blijft "hangen" tot je antwoordt.
local PENDING, POPUP = nil, false
local OTHER_NAME = false -- venster onder een naam die CFB niet kent
function StaticPopup_Visible(w) return POPUP and not OTHER_NAME and w == "EQUIP_BIND" end
function PutItemInBag(inv)
  local c = inv - 30
  if not CURSOR or not CURSOR_FROM or CURSOR_FROM[1] == c then return end
  local d = ITEMS[CURSOR.itemID]
  if d.bind == 2 then
    PENDING = { c = c, cur = CURSOR, from = CURSOR_FROM }
    -- het item terug in zijn vakje (op slot), cursor blijft vol zoals in het spel
    BAGS[CURSOR_FROM[1]][CURSOR_FROM[2]] = CURSOR
    POPUP = true
    DRIVER:Fire("OnEvent", "EQUIP_BIND_CONFIRM", inv)
    return
  end
  local cur, from = CURSOR, CURSOR_FROM
  CURSOR = nil
  DoPut(c, cur, from)
end
function EquipPendingItem() local p = PENDING; PENDING, POPUP, CURSOR = nil, false, nil; DoPut(p.c, p.cur, p.from) end
function CancelPendingEquip() PENDING, POPUP, CURSOR = nil, false, nil end

local function Bag(name, slots, bind) return { name = name, quality = 1, stack = 1, bind = bind, icon = 1, price = 100, class = 1, sub = 0, slots = slots, equip = "INVTYPE_BAG" } end
ITEMS = {
  [4241] = Bag("Linen Bag", 6, 0),
  [4245] = Bag("Runecloth Bag", 14, 2), -- BoE, van het AH
  [4246] = Bag("Mageweave Bag", 12, 0), -- geen binding
  [4247] = Bag("Big BoE Bag", 16, 2),
  [4249] = Bag("Huge BoE Bag", 18, 2),
}
for c = 1, 4 do EQUIP[c] = 4241; BAGS[c] = { n = 6 } end
BAGS[0] = { n = 16, [1] = { itemID = 4245, count = 1 }, [2] = { itemID = 4246, count = 1 } }
LOADED_ADDONS = {}
local NS = {}
LoadAddon(NS)
local function E(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers(); RunTimers() end
local function Said(text) for _, l in ipairs(LOG) do if l:find(text, 1, true) then return true end end return false end
local function Equipped(id) for c = 1, 4 do if EQUIP[c] == id then return true end end return false end
CarefreeBagDB = { lang = "en" }
E("ADDON_LOADED", "CarefreeBag"); E("PLAYER_LOGIN")

-- 1. De BoE-tas (14) eerst: WoW vraagt, wij wachten (cursor niet leeggemaakt).
check(POPUP and PENDING and PENDING.cur.itemID == 4245, "WoW vraagt 'Bind to you?' voor de BoE-tas")
check(NS.BagSwapBusy(), "CarefreeBag wacht op je antwoord")
E("BAG_UPDATE_DELAYED")
check(POPUP and not Equipped(4245), "na een paar rondes nog steeds wachten, niets geannuleerd")

-- 2. Ja: de tas gaat aan.
EquipPendingItem(); E("BAG_UPDATE_DELAYED")
check(Equipped(4245), "na Ja: Runecloth Bag is aan")
check(Said("Swapped"), "melding: gewisseld")
-- 3. Daarna gaat ook de tweede tas (12, geen binding, geen vraag) vanzelf aan.
E("BAG_UPDATE_DELAYED")
check(Equipped(4246), "Mageweave Bag (12) gaat daarna ook aan")

-- 4. Nee zeggen: die tas niet steeds opnieuw vragen.
BAGS[0][5] = { itemID = 4247, count = 1 }
E("BAG_UPDATE_DELAYED")
check(POPUP and PENDING and PENDING.cur.itemID == 4247, "nieuwe BoE-tas: weer de vraag")
CancelPendingEquip(); E("BAG_UPDATE_DELAYED"); E("BAG_UPDATE_DELAYED")
check(not POPUP and not Equipped(4247), "na Nee: tas niet aan")
check(not NS.BagSwapBusy(), "wissel gestopt")
check(not Said("Not enough room"), "geen onterechte melding 'Not enough room'")
E("BAG_UPDATE_DELAYED")
check(not POPUP, "na Nee niet opnieuw gevraagd")

-- 5. Vraagvenster onder een andere naam: toch wachten zolang onze tas op de cursor hangt.
OTHER_NAME = true
BAGS[0][6] = { itemID = 4249, count = 1 }
E("BAG_UPDATE_DELAYED")
check(POPUP and PENDING and PENDING.cur.itemID == 4249, "nieuwe BoE-tas: vraag (andere naam)")
E("BAG_UPDATE_DELAYED")
check(POPUP and NS.BagSwapBusy(), "niet geannuleerd: CFB wacht nog")
EquipPendingItem(); E("BAG_UPDATE_DELAYED")
check(Equipped(4249), "na Ja: Huge BoE Bag is aan")
