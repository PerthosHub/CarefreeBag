-- flavors: classic retail forever
local function check(c, msg) assert(c, "MISLUKT: " .. msg); print("ok  " .. msg) end
UIParent:SetSize(1280, 800)
local backpack = CreateFrame("Button", "MainMenuBarBackpackButton", UIParent)
backpack:SetSize(40, 40)
function backpack:GetEffectiveScale() return 0.8 end
ITEMS = {
  [2447] = { name = "Peacebloom", quality = 1, stack = 20, bind = 0, icon = 4, class = 7 },
  [2589] = { name = "Linen Cloth", quality = 1, stack = 20, bind = 0, icon = 4, class = 7 },
}
BAGS[0] = { n = 20, [1] = { itemID = 2447, count = 6 }, [2] = { itemID = 2589, count = 3 } }
LOADED_ADDONS = {}
local ns = {}
LoadAddon(ns)
local function event(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
event("ADDON_LOADED", "CarefreeBag"); event("PLAYER_LOGIN")
SlashCmdList.CAREFREEBAG("show"); event("BAG_UPDATE_DELAYED")
local function refresh() ns.Refresh(); RunTimers() end
local m, ch = ns.main, CFC()
ns.DB.fixedOn.keys = false -- sleutelring wordt apart getest
refresh()
local initial = m:GetHeight()
ch.collapsed.prof = true
refresh()
local b = CarefreeBagCategory1
check(b.entry.sec.key == "prof" and b.count.text == 2, "aantal vakken, niet de stapelgrootte")
check(b:GetWidth() == 25.6 and b:GetHeight() == 25.6, "80% van geschaalde rugzak")
local bagSlot = CreateFrame("Button", "CharacterBag0Slot", UIParent)
bagSlot:SetSize(32, 32)
local normal = bagSlot:CreateTexture(nil, "ARTWORK")
normal:SetSize(40, 40)
function normal:GetAtlas() return "test-bag-border" end
function bagSlot:GetNormalTexture() return normal end
function b.border:SetAtlas(atlas) self.atlas = atlas end
function backpack:GetEffectiveScale() return 1 end
event("UI_SCALE_CHANGED")
check(b:GetWidth() == 32, "schaalt direct mee")
check(b.border.atlas == "test-bag-border" and b.border:GetWidth() == 40, "originele tasrand met WoW-verhoudingen")
ns.ToggleConfig()
CarefreeBagConfig.scaleUp:Fire("OnClick"); RunTimers()
check(b:GetWidth() == 34 and ns.CategoryScale() == 85, "groter via geavanceerde instellingen")
CarefreeBagConfig.scaleDown:Fire("OnClick"); RunTimers()
ns.ToggleConfig()
function backpack:GetEffectiveScale() return 0.8 end
event("UI_SCALE_CHANGED")
check(b:GetWidth() == 25.6, "terug op 80%")
check(ns.CategoryIcon("toBank"):find("Banker"), "zelfde bankicoon als boven in de tas")
local function moneyY() return m.moneyAnchor.points[1][5] * (m.moneyAnchor:GetScale() or 1) end
check(math.abs(moneyY() - m.freeBar.points[1][5]) < 0.01, "breed venster houdt alles in dezelfde rij")
ns.DB.maxCols = 5
refresh()
check(moneyY() > m.freeBar.points[1][5], "eerst alleen geld naar boven")
function m.money:GetStringWidth() return 44 end
function m.freeBar.text:GetStringWidth() return 70 end
ITEMS[101] = { name = "Broken Fang", quality = 0, stack = 10, icon = 1 }
ITEMS[102] = { name = "Quest item", quality = 1, stack = 1, icon = 2, quest = true }
BAGS[0][3], BAGS[0][4] = { itemID = 101, count = 1 }, { itemID = 102, count = 1 }
ch.collapsed.grey = true
ch.collapsed.quest = true
refresh()
check(moneyY() < m.freeBar.points[1][5], "alleen geld past naast iconen")
BAGS[0][3], BAGS[0][4] = nil, nil
ch.collapsed.grey, ch.collapsed.quest = nil, nil
m.money.GetStringWidth, m.freeBar.text.GetStringWidth = nil, nil
ns.DB.maxCols = 14
refresh()
check(m:GetHeight() < initial, "tas krimpt")
check(not CarefreeBagItem1:IsShown(), "geen losse vakjes na inklappen")
COMBAT = true
local ms = 0
function debugprofilestop() ms = ms + 0.5; return ms end
UIParent:SetHeight(800)
function b:GetTop() return 332 end
function b:GetBottom() return 300 end
b:Fire("OnEnter")
local p = CarefreeBagCategoryPopup
check(p:IsShown() and p.anchor == b, "direct open")
check(p.points[1][1] == "TOP" and p.points[1][3] == "BOTTOM", "bij ruimte aan beide kanten opent de inhoud onder het icoon")
local item = CarefreeBagItem1
check(item:IsShown() and item:GetBagID() == 0 and item:GetID() == item.group.rep.slot and item.secKey == "prof", "echt vakje uit de tas")
function p:IsMouseOver() return true end
b:Fire("OnLeave")
check(p:IsShown(), "bij verlaten van het icoon naar de popup blijft de inhoud staan")
p:Fire("OnUpdate")
check(p:IsShown(), "van icoon naar inhoud")
local calls, setTexture = 0, SetItemButtonTexture
function SetItemButtonTexture(...) calls = calls + 1; return setTexture(...) end
function p:IsMouseOver() return false end
p:Fire("OnLeave")
check(not p:IsShown() and not item:IsShown(), "direct dicht bij verlaten zonder volgende frame")
local log = table.concat(ns.DB.log, "\n")
check(log:find("category popup open: 2 slots") and log:find("category popup close: 2 slots"), "lokale meting van openen en sluiten")
local cooldowns = 0
function item:UpdateCooldown() cooldowns = cooldowns + 1 end
item.desat = true
event("ITEM_LOCK_CHANGED", 0, item:GetID())
event("BAG_UPDATE_COOLDOWN")
b:Fire("OnEnter")
check(not item.desat and cooldowns == 1, "heropenen herstelt slot en cooldown van hergebruikte vakjes")
check(p:IsShown() and item:IsShown() and item.group.itemID and calls == 0, "terug naar dezelfde groep zonder vakjes opnieuw in te stellen")
check(table.concat(ns.DB.log, "\n") == log, "geen extra log bij snel opnieuw aanwijzen")
function p:IsMouseOver() return true end
for i = 3, 18 do
  ITEMS[i] = { name = "Cloth " .. i, quality = 1, stack = 20, bind = 0, icon = 4, class = 7 }
  BAGS[0][i] = { itemID = i, count = 1 }
end
function b:GetTop() return 720 end
function b:GetBottom() return 688 end
event("BAG_UPDATE_DELAYED")
check(calls >= 18 and CarefreeBagItem18:IsShown(), "nieuwe loot bouwt de inhoud wel opnieuw op")
SetItemButtonTexture = setTexture
check(p.points[1][1] == "TOP" and p.scrollMax == 0, "bij de bovenrand opent het venster naar beneden")
function b:GetTop() return 132 end
function b:GetBottom() return 100 end
event("BAG_UPDATE_DELAYED")
check(p.points[1][1] == "TOP" and p.scrollMax > 0 and p:GetHeight() <= 100, "liever onder het icoon scrollen dan open groepen bedekken")
function b:GetTop() return 40 end
function b:GetBottom() return 8 end
UIParent:SetHeight(130)
event("BAG_UPDATE_DELAYED")
check(p.scrollMax > 0 and p.scrollBar:IsShown() and p.points[1][1] == "BOTTOM", "lange groep krijgt scrollruimte")
function p.scroll:SetVerticalScroll(v) self.offset = v end
p.scroll:Fire("OnMouseWheel", -1)
check(p.scroll.offset == ns.TILE + ns.GAP, "muiswiel schuift een rij")
UIParent:SetHeight(800)
for i = 3, 18 do BAGS[0][i] = nil end
BAGS[0][2] = nil
event("BAG_UPDATE_DELAYED")
check(p:IsShown() and b.count.text == 1 and not CarefreeBagItem2:IsShown(), "inhoud ververst")
function p:IsMouseOver() return false end
p:Fire("OnUpdate")
check(not p:IsShown() and not item:IsShown(), "direct dicht")
BAGS[0][1] = { itemID = 2589, count = 4 }
event("BAG_UPDATE_DELAYED")
b:Fire("OnEnter")
check(item.group.itemID == 2589 and item.count == 4, "zelfde aantal vakjes, toch nieuwe inhoud na taswijziging")
CURSOR = { itemID = 2589 }
DRIVER:Fire("OnEvent", "CURSOR_CHANGED")
check(not p:IsShown(), "oppakken sluit de inhoud meteen, voor het verversen van de tas")
ClearCursor()
BAGS[0][1] = { itemID = 2447, count = 6 }
event("BAG_UPDATE_DELAYED")
COMBAT = false
local released
IconDataProviderMixin, IconDataProviderExtraType = {}, { Spellbook = 1 }
function CreateAndInitFromMixin()
  return {
    GetNumIcons = function() return 100 end,
    GetIconByIndex = function(_, i) return 90000+i end,
    Release = function() released = true end
  }
end
b:Fire("OnClick", "RightButton")
check(MENU[2].text == "Hide group", "rechtsklik zonder icoon en post")
for _, option in ipairs(MENU) do check(not option.text:find("Sort:"), "geen sortering in het groepsmenu") end
local function editIcon(key)
  ch.collapsed[key] = nil; refresh()
  for _, h in ipairs(ALLFRAMES) do
    if h:IsShown() and h.sort and h.key == key then
      h.iconButton:Fire("OnEnter")
      check(h.edit:IsShown(), "veer bij aanwijzen")
      h.iconButton:Fire("OnClick")
      h.iconButton:Fire("OnLeave")
      check(not h.edit:IsShown(), "veer weg na verlaten")
      return
    end
  end
  error("geen kop " .. key)
end
editIcon("prof")
local menu = CarefreeBagIcons
local old = ns.CategoryIcon("prof")
menu.next:Fire("OnClick")
check(menu.page == 2 and menu.buttons[1].texture > 90000, "WoW-iconen na suggesties")
menu.prev:Fire("OnClick")
menu.buttons[2]:Fire("OnClick"); RunTimers()
check(released, "icoonbron vrijgegeven")
ch.collapsed.prof = true; refresh()
CreateAndInitFromMixin = nil
function GetMacroIcons(t) for i = 1, 50 do t[i] = "INV_Potion_" .. i end end
check(ns.CategoryIcon("prof") ~= old and ch.cats[2].icon and not menu:IsShown(), "eigen icoon opgeslagen")
check(ns.SuggestIcon("Mana Pots") ~= ns.SuggestIcon("POTS") and ns.SuggestIcon("pot") == ns.SuggestIcon("POTS"), "specifieke namen eerst")
check(not ns.SuggestIcon("Spotlight") and ns.SuggestIcon("Raid: Buffs") and ns.SuggestIcon("Enchanting"), "hele woorden")
ch.collapsed.grey = true
ns.searchText = "peace"
refresh()
local sell = CarefreeBagCategory2
check(sell:IsShown() and sell.normalAlpha == 0.3 and sell.count.text == "", "leeg icoon gedimd bij zoeken")
BAGS[0][3] = { itemID = 101, count = 1 }
refresh()
check(b.match:IsShown() and not sell.match:IsShown(), "zoekresultaat alleen bij juiste icoon")
check(sell.entry.sec.key == "grey" and sell.count.text == 1, "eerste item herstelt het icoon")
sell:Fire("OnEnter")
check(p:IsShown() and p.key == "grey", "gevuld icoon toont de inhoud")
check(b.border:IsShown() and sell.border:IsShown(), "gelijke randen")
sell:Fire("OnClick", "RightButton")
editIcon("grey")
menu.next:Fire("OnClick")
check(menu.page == 2 and menu.buttons[1].texture:find("INV_Potion_"), "klassieke icoonlijst")
menu.prev:Fire("OnClick")
menu.buttons[1]:Fire("OnClick"); RunTimers()
ch.collapsed.grey = true; refresh()
check(ns.CategoryIcon("grey"):find("Auctioneer"), "vast icoon kan worden aangepast")
sell:Fire("OnClick", "RightButton")
local oldSell = not not ns.DB.autoSell
for _, opt in ipairs(MENU) do
  check(opt.text ~= "Automatic icon", "geen automatische icoonoptie")
  if opt.kind == "check" then opt.set() end
end
check(ns.DB.autoSell == not oldSell and ns.CategoryIcon("grey"):find("Auctioneer"), "verkopen schakelt zonder icoon te wijzigen")
CURSOR = { itemID = 2447 }
sell:Fire("OnEnter")
check(not p:IsShown(), "geen popup bij slepen")
sell:Fire("OnReceiveDrag"); RunTimers()
check(not p:IsShown() and ch.assign[2447] == "grey" and b.entry.sec.key == "prof" and sell.match:IsShown(), "slepen naar gesloten categorie")
ns.searchText = ""
ns.DB.maxCols = 5
for i, sec in ipairs(ns.SectionList()) do
  ch.collapsed[sec.key] = true
  if sec.key ~= "keys" then
    local id = 200 + i
    ITEMS[id] = { name = sec.key, quality = 1, stack = 1, icon = 1 }
    BAGS[0][4+i], ch.assign[id] = { itemID = id, count = 1 }, sec.key
  end
end
refresh()
check(m.scroll:GetHeight() == 1 and m.scrollMax == 0, "alles ingeklapt zonder lege inhoud")
check(m.freeBar:GetWidth() <= 76 and m.freeBar.points[1][5] > 48 and moneyY() > 48, "smal venster zet balk en geld boven iconen")
local index = 0
for _, sec in ipairs(ns.SectionList()) do
  if sec.key ~= "keys" then
    index = index + 1
    check(_G["CarefreeBagCategory"..index].entry.sec.key == sec.key, "volgorde " .. sec.key)
  end
end
check(not _G["CarefreeBagCategory"..(index+1)], "zonder sleutel geen leeg icoon")
m.hiddenBtn:Fire("OnClick"); RunTimers()
check(not b:IsShown() and item:IsShown() and item.overlay:IsShown() and not item.overlay.eye:IsShown(), "verborgen modus opent alle groepen")
item.overlay:Fire("OnClick"); RunTimers()
check(item.secKey == "hidden" and item.overlay.eye:IsShown(), "verborgen item bovenaan met rood oog")
m.hiddenBtn:Fire("OnClick"); RunTimers()
check(b:IsShown() and m.scroll:GetHeight() == 1, "oude indeling terug")
b:Fire("OnEnter")
m:Hide()
check(not p:IsShown(), "sluiten tas sluit popup")
ns.ShowMain(); RunTimers()
CarefreeBagCategory2:Fire("OnClick", "LeftButton"); RunTimers()
check(ch.collapsed.consum and ch.collapsed.prof and m.scroll:GetHeight() == 1 and p.pinned, "linksklik zet vast zonder de indeling te wijzigen")
