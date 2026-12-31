local function check(ok, msg) assert(ok, "MISLUKT: " .. msg); print("ok  " .. msg) end
UIParent:SetSize(1280, 800)
ITEMS = {
  [2589] = { name = "Linen Cloth", quality = 1, stack = 20, class = 7 },
  [6948] = { name = "Hearthstone", quality = 1, stack = 1, class = 15 },
  [8000] = { name = "Broken Fang", quality = 0, stack = 10, price = 5 },
  [5000] = { name = "Kobold Candle", quality = 1, stack = 10, class = 7, quest = true },
}
BAGS[0] = { n = 4, [1] = { itemID = 2589, count = 6 }, [2] = { itemID = 6948, count = 1 },
  [3] = { itemID = 8000, count = 1 }, [4] = { itemID = 5000, count = 1 } }
local function event(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
local ns
local function login()
  if ns then ns.main:Hide() end
  ns = LoadAddon({})
  event("ADDON_LOADED", "CarefreeBag"); event("PLAYER_LOGIN")
  PressKey("B"); RunTimers()
end
local function header(key)
  for _, f in ipairs(ALLFRAMES) do
    if f.parent == ns.main.content and f.sort and f:IsShown() and f.key == key then return f end
  end
end
local function pick(id)
  CURSOR = { itemID = id, count = 1 }
  event("CURSOR_CHANGED")
end
local function drop(key)
  for _, f in ipairs(ALLFRAMES) do
    if f:IsShown() and ((f.parent == ns.main.content and f.section == key) or
        (f.parent == ns.main.footer and f.entry and f.entry.sec.key == key)) then
      f:Fire("OnReceiveDrag"); RunTimers(); return
    end
  end
  assert(header(key), "geen sleepdoel voor " .. key):Fire("OnReceiveDrag"); RunTimers()
end
local function hints()
  local n = 0
  for _, line in ipairs(LOG) do if line:find("Got it!", 1, true) then n = n + 1 end end
  return n
end
login()
local ch = ns.CS()
check(ns.main:IsShown() and not CarefreeBagConfig:IsShown(), "B opent direct de tas")
check(ns.shownOrder.quest[1] == 5000 and ns.shownOrder.prof[1] == 2589 and
  ns.shownOrder.grey[1] == 8000 and ns.shownOrder.other[1] == 6948, "quest gaat voor materialen, grijs en overig meteen apart")
local h = header("prof")
local lines = {}
function GameTooltip:AddLine(line) lines[#lines+1] = line end
header("grey"):Fire("OnEnter")
check(#lines == 0 and not ns.DB.autoSell, "geen tooltip op Auto Sell")
header("grey"):Fire("OnLeave")
lines = {}
h:Fire("OnEnter")
check(#lines == 0, "geen tooltip of geleerd aantal op eigen kop")
h:Fire("OnLeave")
h:Fire("OnMouseUp", "RightButton")
local menu = MENU
check(menu[1].text == "Professions" and menu[2].text == "Hide group", "rechtsklik op de titel opent groepsopties")
check(menu[3].text == "Move to quick bar", "menu biedt snelbalk")
menu[3].fn(); RunTimers()
local icon = CarefreeBagCategory2
icon:Fire("OnEnter")
check(CarefreeBagCategoryPopup:IsShown() and CarefreeBagCategoryPopup.hint.text == "Right-click the icon for options.", "uitleg bij de inhoud van het icoon")
MENU = nil
for _, f in ipairs(ALLFRAMES) do
  if f.isCarefreeItem and f:IsShown() and f.group and f.group.itemID == 2589 then
    f:Fire("PreClick", "RightButton")
  end
end
check(not MENU and ns.lastClick.id == 2589, "rechtsklik op een item opent geen groepsmenu")
icon:Fire("OnClick", "RightButton")
check(MENU and #MENU == #menu and not CarefreeBagCategoryPopup:IsShown(), "rechtsklik op icoon sluit inhoud en opent menu")
for i, option in ipairs(menu) do check(MENU[i].text == (i == 3 and "Move back to bag" or option.text), "menukeuze " .. i) end
MENU[3].fn(); RunTimers()
pick(2589); ClearCursor(); event("CURSOR_CHANGED")
check(hints() == 0 and not ch.assign[2589], "annuleren leert niets")
CURSOR = { itemID = 7001, count = 1, outside = true }; event("CURSOR_CHANGED")
drop("grey")
check(hints() == 0 and not ch.assign[7001] and not CURSOR, "volle tas leert geen verkoopregel als het item niet past")
pick(2589); drop("other")
check(hints() == 1 and ch.assign[2589] == "other" and header("prof") and #ns.shownOrder.prof == 0, "eerste keuze kort bevestigd, ook naar Other")
BAGS[0][1] = nil; event("BAG_UPDATE_DELAYED")
login()
BAGS[0][1] = { itemID = 2589, count = 2 }; event("BAG_UPDATE_DELAYED")
check(#ns.shownOrder.other == 2 and header("prof") and #ns.shownOrder.prof == 0, "na opnieuw inloggen en looten wint de eigen keuze")
pick(2589); drop("gear")
BAGS[0][1] = nil; event("BAG_UPDATE_DELAYED")
BAGS[0][1] = { itemID = 2589, count = 8 }; event("BAG_UPDATE_DELAYED")
check(ns.shownOrder.gear[1] == 2589 and hints() == 1, "opnieuw looten volgt de gewijzigde keuze zonder herhaling")
ch.groupHintSeen = nil
login()
pick(2589); drop("other")
check(hints() == 1, "bestaande speler met geleerde items krijgt geen introductie")
MY_SURNAME = "Stormrage"
login()
check(ns.shownOrder.prof[1] == 2589, "alt met dezelfde voornaam heeft eigen indeling")
pick(2589); drop("gear")
check(hints() == 2 and ch.assign[2589] == "other", "alt krijgt eigen uitleg en verandert de main niet")
ns.SetEnabled(false); PressKey("B"); RunTimers()
check(not ns.main:IsShown() and ContainerFrameCombinedBags:IsShown() and not OVERRIDES.B, "na uitschakelen opent B de Blizzard-tassen")
check(not ns.DB.lastError, "geen addonfout")
