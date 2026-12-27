-- flavors: classic retail forever
local function check(ok, msg) assert(ok, "MISLUKT: " .. msg); print("ok  " .. msg) end
UIParent:SetSize(1280, 800)
ITEMS = {
  [2589] = { name = "Linen Cloth", quality = 1, stack = 20, bind = 0, icon = 4, class = 7 },
  [6948] = { name = "Hearthstone", quality = 1, stack = 1, bind = 1, icon = 1, class = 15 },
}
BAGS[0] = { n = 2, [1] = { itemID = 2589, count = 6 }, [2] = { itemID = 6948, count = 1 } }
local function event(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
local function login()
  local ns = LoadAddon({})
  event("ADDON_LOADED", "CarefreeBag"); event("PLAYER_LOGIN")
  PressKey("B"); RunTimers()
  return ns
end
local function visible(ns)
  local headers, icons = {}, {}
  for _, f in ipairs(ALLFRAMES) do
    if f.parent == ns.main.content and f.sort and f:IsShown() then headers[#headers+1] = f.key end
    if f.parent == ns.main.footer and f.entry and f:IsShown() then icons[#icons+1] = f.entry.sec.key end
  end
  return table.concat(headers, ",") .. "/" .. table.concat(icons, ",")
end
local ns = login()
check(visible(ns) == "prof,other/", "nieuw: " .. visible(ns))
local ch = ns.CS()
ch.cats[#ch.cats+1] = { key = "alt", name = "For later", icon = 321, mailTo = "Thrall Stormrage" }
ch.order = { "other", "alt", "prof", "gear", "quest", "boe", "grey", "consum", "toBank", "keys" }
ch.collapsed = { alt = true, prof = true }
ch.assign[123] = "alt"
ch.sort.alt = "manual"
ns.main:Hide()
ns = login()
check(visible(ns) == "other/prof", "bestaand: " .. visible(ns))
local order = table.concat(ch.order, ",")
local function search(text)
  ns.main.search:SetText(text)
  ns.main.search:Fire("OnTextChanged"); RunTimers()
end
search("nothing matches")
check(visible(ns) == "other/prof" and not CarefreeBagCategory1.match:IsShown(), "zoeken zonder treffers laat beide groepen staan")
search("linen")
check(CarefreeBagCategory1.match:IsShown() and table.concat(ch.order, ",") == order and ch.collapsed.alt, "zoekresultaat licht op zonder de indeling te wijzigen")
search("")
local linen, stone = BAGS[0][1], BAGS[0][2]
CarefreeBagCategory1:Fire("OnEnter")
BAGS[0][1] = nil; event("BAG_UPDATE_DELAYED")
check(visible(ns) == "other/" and not CarefreeBagCategoryPopup:IsShown(), "laatste item weg sluit ook de popup")
BAGS[0][2] = nil; event("BAG_UPDATE_DELAYED")
check(visible(ns) == "/" and ns.main.scrollMax == 0 and not next(ns.shownOrder), "geen kop, icoon of vakje voor een onthouden plek")
BAGS[0][1], BAGS[0][2] = linen, stone; event("BAG_UPDATE_DELAYED")
check(visible(ns) == "other/prof", "beide groepen keren in de gekozen stand terug")
ns.SetHidden(6948, true); ns.SetHidden(2589, true); RunTimers()
check(visible(ns) == "/" and ns.main.hiddenBtn.count.text == 2, "alle items verborgen, oog blijft bereikbaar")
ns.main.hiddenBtn:Fire("OnClick"); RunTimers()
check(visible(ns) == "hidden/", "alleen de gevulde groep Verborgen in beeld")
for i = 1, 2 do CarefreeBagItem1.overlay:Fire("OnClick"); RunTimers() end
ns.main.hiddenBtn:Fire("OnClick"); RunTimers()
check(visible(ns) == "other/prof", "terughalen met het oog herstelt de indeling")
local c = ns.CatByKey("alt")
check(c.name == "For later" and c.icon == 321 and c.mailTo == "Thrall Stormrage" and ch.sort.alt == "manual" and ch.assign[123] == "alt", "lege groep behoudt naam, icoon, post, sortering en geleerde items")
ns.main:Hide(); ns.ShowMain(); RunTimers()
check(visible(ns) == "other/prof" and table.concat(ch.order, ",") == order, "heropenen behoudt volgorde en stand")

local function target(key)
  for _, f in ipairs(ALLFRAMES) do
    if f:IsShown() and f.parent == ns.main.content and f.section == key then return f end
    if f:IsShown() and f.parent == ns.main.footer and f.entry and f.entry.sec.key == key then return f end
  end
end
local function pick()
  CURSOR = { itemID = 6948, count = 1 }
  event("CURSOR_CHANGED")
end
ns.DB.maxCols = 5
event("BAG_UPDATE_DELAYED")
pick()
check(target("gear") and target("alt") and not target("keys") and not target("toBank") and not target("hidden"), "alleen geldige doelen bij een volle smalle tas")
check(visible(ns) == "other/prof,alt,gear,quest,boe,grey,consum", "eerst gevuld icoon, dan lege doelen zonder extra koppen")
check(table.concat(ch.order, ",") == order and ch.collapsed.alt, "tijdelijke iconen wijzigen de opgeslagen plek en stand niet")
local alt = target("alt")
local tip
function GameTooltip:AddLine(text) tip = text end
alt:Fire("OnEnter")
check(alt.match:IsShown() and tip == "For later" and GameTooltip.anchor == "ANCHOR_TOP" and not CarefreeBagCategoryPopup:IsShown(), "alleen naam boven oplichtend icoon")
alt:Fire("OnLeave")
check(not alt.match:IsShown() and not GameTooltip:IsShown(), "naam en goud weg bij verlaten")
target("prof"):Fire("OnEnter")
check(tip == "Professions" and not CarefreeBagCategoryPopup:IsShown(), "ook gevuld icoon toont alleen de naam bij slepen")
ClearCursor(); event("CURSOR_CHANGED")
check(not GameTooltip:IsShown() and not target("prof").match:IsShown(), "annuleren verwijdert ook naam en markering")
check(visible(ns) == "other/prof" and not target("alt") and not target("gear") and not ch.assign[6948], "annuleren zonder tasupdate wist tijdelijke doelen")
pick()
target("alt"):Fire("OnReceiveDrag"); RunTimers()
check(not CURSOR and ch.assign[6948] == "alt" and visible(ns) == "/alt,prof", "neerzetten in lege ingeklapte groep herstelt de gekozen volgorde")
check(not target("gear") and not target("other"), "overige lege doelen meteen weg")
ns.main:Hide()
ns = login()
check(visible(ns) == "/alt,prof" and ns.CS().assign[6948] == "alt", "toewijzing en inklappen bewaard na opnieuw inloggen")
pick()
target("gear"):Fire("OnReceiveDrag"); RunTimers()
check(visible(ns) == "gear/prof" and not target("alt") and ch.collapsed.alt, "uitgeklapt doel opent en lege bron verdwijnt")
pick()
check(visible(ns) == "gear/prof,other,alt,quest,boe,grey,consum", "nieuwe lege doelen na het bestaande icoon")
event("ITEM_LOCK_CHANGED")
check(target("gear").section == "gear" and target("other").points[1][4] < target("alt").points[1][4], "gevuld plusvak blijft staan en lege iconen volgen de eigen volgorde")
ns.main:Hide()
ClearCursor(); event("CURSOR_CHANGED")
ns.ShowMain(); RunTimers()
check(visible(ns) == "gear/prof" and not target("alt"), "annuleren met gesloten tas laat geen doelen achter")
ns.main:Hide()
MY_SURNAME = "Stormrage"
ns = login()
check(visible(ns) == "prof,other/" and not ns.CS().assign[6948] and ch.assign[6948] == "gear", "zelfde voornaam, ander karakter met eigen indeling")
check(not CarefreeBagDB.lastError, "geen addonfout")
