-- flavors: classic retail forever
local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end
ITEMS = {}
for i = 1, 8 do ITEMS[i] = { name = "Item" .. i, quality = 1, stack = 1, bind = 0, icon = 1, class = 7, price = 2 } end
BAGS[0] = { n = 16, [1] = { itemID = 1, count = 1 } }
LOADED_ADDONS = {}
local backpack = CreateFrame("Button", "MainMenuBarBackpackButton", UIParent)
backpack:SetSize(36, 36)
backpack.Count = CreateFrame("Frame", nil, backpack)
local slots = {}
local function Slot(name, i)
  local f = CreateFrame("Button", name, UIParent)
  f:SetSize(36, 36)
  function f:GetCenter() return (FLAVOR == "retail" and -40 or 40)*i, 0 end
  function f:SetAlpha(a) self.alpha = a end
  function f:GetAlpha() return self.alpha or 0.8 end
  function f:EnableMouse(m) self.mouse = m end
  function f:IsMouseEnabled() return self.mouse ~= false end
  slots[i] = f
end
for i = 1, 4 do Slot("CharacterBag" .. (i-1) .. "Slot", i) end
if FLAVOR ~= "retail" then Slot("KeyRingButton", 5) end
if FLAVOR ~= "classic" then Slot("CharacterReagentBag0Slot", #slots+1) end
-- De buitenste positie is smaller dan een normale tas.
slots[#slots]:SetSize(32, 36)
if FLAVOR == "forever" then
  slots[#slots]:SetSize(40, 45)
  slots[#slots].GetEffectiveScale = function() return 0.8 end
  -- GetCenter geeft lokale coördinaten. Houd het schermmiddelpunt op 240 px.
  slots[#slots].GetCenter = function() return 240 / 0.8, 0 end
end
local create = CreateFrame
local border, bagArt, slotArt
if FLAVOR == "forever" then
  local bags = CreateFrame("Frame", "BagsBar", UIParent)
  slots[1].GetParent = function() return bags end
  local function Art(width, x)
    local f = CreateFrame("Frame", nil, bags)
    f:SetSize(width, 36)
    f.alpha = 0.75
    function f:GetCenter() return x, 0 end
    function f:GetAlpha() return self.alpha end
    function f:SetAlpha(a) self.alpha = a end
    return f
  end
  border, bagArt, slotArt = Art(280, 120), Art(36, 0), Art(36, 40)
  function bags:GetRegions() return border end
  function bags:GetChildren() return bagArt, slotArt end
end
function CreateFrame(...)
  local f = create(...)
  function f:SetAlpha(a) self.alpha = a end
  function f:GetParent() return self.parent end
  function f:IsMouseOver() return self.over end
  function f:SetAllPoints(target) self.anchor = target end
  if f.name == "CarefreeBagLootBar" then
    local makeTexture = f.CreateTexture
    f.fills = {}
    function f:CreateTexture(name, layer)
      local tex = makeTexture(self, name, layer)
      if layer == "BACKGROUND" then self.fills[#self.fills+1] = tex end
      return tex
    end
    local makeLabel = f.CreateFontString
    function f:CreateFontString(...)
      local label = makeLabel(self, ...)
      function label:GetFont() return "font", 10 end
      function label:SetFont(_, _, flags) self.flags = flags end
      return label
    end
    function f:SetBackdrop(style) self.borderStyle = style end
  end
  if select(1, ...) == "ItemButton" then
    f.IconBorder = create("Frame")
    function f.IconBorder:SetAllPoints(target) self.anchor = target end
    function f:GetNormalTexture() return self.normal end
    f.normal = create("Frame")
    function f.normal:SetAlpha(a) self.alpha = a end
    f.Count = f:CreateFontString()
    function f.Count:GetFont() return "font", 14 end
    function f.Count:SetFont(_, size) self.size = size end
  end
  return f
end
local NS = {}
CarefreeBagDB = {}
LoadAddon(NS)
local questMark = NS.QuestMark
function NS.QuestMark(b, g)
  b.questMarkCalled = true
  return questMark(b, g)
end
local function E(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
E("ADDON_LOADED", "CarefreeBag")
local ch = NS.CharEntry()
ch.miniRecent, ch.miniLootAges = {1}, {[1] = 195}
NOW = NOW + 7200
E("PLAYER_LOGIN")
local bar = CarefreeBagLootBar
check(NS.BagBarMode() == "recent" and bar and bar:IsShown(), "new install " .. NS.BagBarMode() .. " " .. tostring(CarefreeBagDB.lastError) .. table.concat(CarefreeBagDB.log, " "))
check(not NS.MiniIsOpen() and slots[1].alpha == 0 and not slots[1].mouse, "only bar")
check(CarefreeBagBarItem1.alpha == 0.6, "restore 195 played seconds without offline time")
BAGS[0][10] = { itemID = 1, count = 1 }; E("BAG_UPDATE_DELAYED")
for i = 2, 8 do BAGS[0][i] = { itemID = i, count = 1 }; E("BAG_UPDATE_DELAYED") end
check(CarefreeBagBarItem1.group.itemID == 8 and CarefreeBagBarItem1:GetID() == 8, "latest item")
if border then check(border.alpha == 0 and slotArt.alpha == 0 and bagArt.alpha == 0.75, "only backpack art remains") end
local onLeft = FLAVOR == "retail"
local anchor = bar.points[1]
check(anchor[1] == (onLeft and "BOTTOMRIGHT" or "BOTTOMLEFT") and anchor[2] == backpack
  and anchor[3] == (onLeft and "BOTTOMLEFT" or "BOTTOMRIGHT") and anchor[4] == 0 and anchor[5] == 0, "flush with backpack")
check(bar.w == #slots*40-2 and bar.h == backpack.h, "panel matches original span and height")
check(bar.title.text == NS.T("Recent loot") and bar.title.points[1][1] == "BOTTOM" and bar.title.points[1][3] == "TOP"
  and not bar.title.shown and not bar.titleBg, "hidden header above panel without background")
check(bar.title.flags == "OUTLINE" and bar.borderStyle.edgeFile:find("UI-Tooltip-Border", 1, true), "outlined title and continuous border")
local vertical, horizontal = bar.fills[1].points, bar.fills[2].points
check(vertical[1][5] == -2 and vertical[2][5] == 2 and horizontal[1][4] == 2 and horizontal[2][4] == -2,
  "cover underlying slot artwork up to the border")
check(vertical[1][4] == 4 and horizontal[1][5] == -4, "keep rounded corners clear")
local count = FLAVOR == "forever" and 7 or 5
E("UI_SCALE_CHANGED")
local previous
for i = 1, count do
  local tile = _G["CarefreeBagBarItem"..i].anchor
  local point = tile.points[1]
  check(point[1] == "BOTTOMLEFT" and point[2] == bar and point[5] == 5, "aligned in panel")
  check(point[4] >= 8 and point[4]+tile.w <= bar.w-8 and tile.h+point[5]+5 <= bar.h, "inside panel")
  check(not previous or math.abs(previous-point[4])-tile.w >= 6, "space between icons")
  previous = point[4]
  check(tile.w == 26 and tile.h == 26 and not tile.tex, "uniform icons without slot artwork")
end
check(CarefreeBagBarItem1.anchor.points[1][4] == (onLeft and 8 or bar.w-34), "newest farthest from backpack")
check(_G["CarefreeBagBarItem"..count].shown and not _G["CarefreeBagBarItem"..(count+1)].shown, "only fitting slots")
slots[#slots]:SetSize(30, 36)
E("UI_SCALE_CHANGED")
check(bar.w == #slots*40-(FLAVOR == "forever" and 6 or 3), "follow outer edge after scaling")
backpack:SetHeight(44)
E("UI_SCALE_CHANGED")
check(bar.h == 44 and CarefreeBagBarItem1.anchor.w == 28 and not CarefreeBagBarItem7.shown, "size before count")
backpack:SetHeight(36)
E("UI_SCALE_CHANGED")
NS.MiniSetOpen(true)
check(CarefreeBagMini1.group.itemID == 8, "shared history")
NS.Stock()[8] = 20
local function Tick(dt, over)
  NOW = NOW + dt
  bar.over = over
  bar:Fire("OnUpdate", dt)
end
Tick(180)
check(CarefreeBagBarItem1.alpha == 1, "full for three minutes")
Tick(15)
check(CarefreeBagBarItem1.alpha == 0.6, "halfway through fade")
BAGS[0][9] = { itemID = 8, count = 1 }; E("BAG_UPDATE_DELAYED")
local item = CarefreeBagBarItem1
check(item.alpha == 1 and CarefreeBagBarItem2.alpha == 0.6, "only looted stack resets")
Tick(15)
check(math.abs(CarefreeBagBarItem2.alpha - 0.2) < 0.0001, "minimum after 210 seconds")
Tick(1, true)
check(bar.title.shown and CarefreeBagBarItem2.alpha == 1, "hover reveals title and items")
Tick(1)
check(not bar.title.shown, "hide title immediately")
Tick(1.5)
check(CarefreeBagBarItem2.alpha == 0.6 and item.alpha == 1, "individual return")
Tick(1.5)
check(math.abs(CarefreeBagBarItem2.alpha - 0.2) < 0.0001, "three seconds to return")
check(not item.questMarkCalled, "no quest decoration on the bar")
check(item.normal.alpha == 0 and item.IconBorder.anchor == item, "only the fitted quality border")
check(item.Count.size == 9, "smaller stack count")
NS.StockBadge(item, item.group)
check(not item.multi and not item.stockText and item.shownCount == 2, "bar only shows Blizzard count")
check(CarefreeBagMini1.multi.shown and CarefreeBagMini1.stockText.shown, "window retains badges")
NS.main:Show()
NS.main.miniBtn:Fire("OnClick", "LeftButton")
local preview = CarefreeBagRecentMenu
for _, mode in ipairs({"recent", "blizzard"}) do
  local icons = preview[mode].icons
  local x, newest = icons[0].points[1][4], icons[1].points[1][4]
  check((newest < x) == onLeft and preview[mode].used == (mode == "recent" and count or #slots), "live richting " .. mode)
end
check(preview.backpack.used == 0 and preview.recent.tick:IsShown(), "alleen rugzak en actuele keuze")
local firstIcon = preview.recent.icons[1]
function firstIcon:SetTexture(id) self.file = id end
ITEMS[8].icon = 998
ch.miniRecent[1] = 8
E("BAG_UPDATE_DELAYED")
check(firstIcon.file == 998, "nieuwste item in voorbeeld bijgewerkt")
local before = NS.DB.miniSlots
for i = NS.MiniSlots(), 4, -1 do preview.minus:Fire("OnClick") end
check(preview.window.used == 3 and preview.recent.used == count, "aantal geldt alleen voor het losse venster")
local function Toggle(mode, show)
  local b = preview.onOpen[mode]
  b:SetChecked(show); b:Fire("OnClick"); RunTimers()
end
check(preview.onOpen.backpack:GetChecked() and preview.onOpen.recent:GetChecked(), "beide standaard aan")
Toggle("recent", false)
check(bar:IsShown() and slots[1].alpha == 0 and not slots[1].mouse, "buitbalk blijft bij open tas")
check(preview.onOpen.backpack:GetChecked() and not preview.onOpen.recent:GetChecked(), "onafhankelijke instellingen")
preview.backpack:Fire("OnClick"); RunTimers()
check(not bar:IsShown() and slots[1]:IsShown(), "rugzakstand toont nog steeds tassen")
Toggle("backpack", false)
check(not slots[1]:IsShown() and preview.blizzard.used == #slots, "verborgen tassen blijven in voorbeeld")
preview.recent:Fire("OnClick"); RunTimers()
check(bar:IsShown() and preview.recent.used == count, "wisselen onthoudt de keuze")
NS.main:Hide(); NS.main:Show(); RunTimers()
check(bar:IsShown(), "buit blijft na heropenen")
NS.main.miniBtn:Fire("OnClick", "LeftButton")
Toggle("backpack", true)
Toggle("recent", true)
check(not bar:IsShown() and slots[1].mouse, "Blizzard-knoppen direct terug")
NS.DB.miniSlots = before
NS.MiniRefresh()
ITEMS[8].icon = 8
preview:Hide()
if border then check(border.alpha == 0.75 and slotArt.alpha == 0.75, "restore original artwork opacity") end
check(not bar:IsShown() and slots[1].alpha == 0.8 and slots[1].mouse and NS.MiniIsOpen(), "restore original slots, keep window")
MerchantFrame.shown = true; E("MERCHANT_SHOW")
check(bar:IsShown(), "vendor exception")
MerchantFrame.shown = false; E("MERCHANT_CLOSED")
check(not bar:IsShown(), "leave vendor")
COMBAT = true; NS.main:Hide()
check(not bar:IsShown(), "combat delay")
COMBAT = nil; E("PLAYER_REGEN_ENABLED")
check(bar:IsShown(), "after combat")
NS.MiniSetOpen(false)
NS.SetBagBarMode("backpack")
check(not bar:IsShown() and not slots[1]:IsShown(), "backpack only")
NS.SetBagBarMode("blizzard")
check(slots[1]:IsShown() and slots[1].mouse, "Blizzard")
LOADED_ADDONS.Bartender4 = true
NS.SetBagBarMode("recent")
check(NS.MiniIsOpen() and not CFC().miniOpen and not bar:IsShown(), "temporary fallback")
NS.MiniSetOpen(false); NS.UpdateBagSlots()
check(not NS.MiniIsOpen(), "dismiss fallback")
LOADED_ADDONS.Bartender4 = nil; NS.UpdateBagSlots()
check(bar:IsShown(), "restore after fallback")
function C_Container.GetContainerItemQuestInfo(b, s)
  if s == 7 then return { isQuestItem = true, questID = 123 } end
  return {}
end
E("BAG_UPDATE_DELAYED")
E("QUEST_TURNED_IN", 123)
BAGS[0][7] = nil; E("BAG_UPDATE_DELAYED")
check(CFC().miniGone[7].k == "quest", "quest turn-in")
NOW = NOW + 5
C_TooltipInfo = { GetBagItem = function(b, s)
  if s == 7 then return { lines = { { leftText = "Duration: 30 sec" } } } end
end }
BAGS[0][7] = { itemID = 7, count = 1 }; E("BAG_UPDATE_DELAYED")
NOW = NOW + 30
BAGS[0][7] = nil; E("BAG_UPDATE_DELAYED")
check(CFC().miniGone[7].k == "expired", "duration")
local ghost
for _, f in ipairs(ALLFRAMES) do if f.parent == bar and f.itemID == 7 and f.shown then ghost = f end end
check(ghost and math.abs(ghost.alpha - 0.2) < 0.0001, "immediate ghost fade")
Tick(1, true)
check(ghost.alpha == 1, "hover reveals grey items")
E("PLAYER_LOGOUT")
check(ch.miniLootAges[8] == 56 and not ch.miniLootAges[7], "save played seconds only for live recent items")
NS.SetEnabled(false)
check(not bar:IsShown() and slots[1].mouse, "disable addon")
check(not CarefreeBagDB.lastError, tostring(CarefreeBagDB.lastError))
