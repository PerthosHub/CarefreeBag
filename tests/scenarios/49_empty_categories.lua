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
local fresh = "consum,prof,gear,quest,boe,grey,other/keys"
local normal = "other,gear,quest,boe,grey,consum/keys,alt,prof"
local ns = login()
check(visible(ns) == fresh, "nieuw: " .. visible(ns))
local ch = ns.CS()
ch.cats[#ch.cats+1] = { key = "alt", name = "For later", icon = 321, mailTo = "Thrall Stormrage" }
ch.order = { "other", "alt", "prof", "gear", "quest", "boe", "grey", "consum", "toBank", "keys" }
ch.collapsed = { alt = true, prof = true }
ch.assign[123] = "alt"
ch.sort.alt = "manual"
ns.main:Hide()
ns = login()
check(visible(ns) == normal, "bestaand: " .. visible(ns))
local function header(key)
  for _, f in ipairs(ALLFRAMES) do
    if f:IsShown() and f.parent == ns.main.content and f.sort and f.key == key then return f end
  end
end
local function icon(key)
  for _, f in ipairs(ALLFRAMES) do
    if f:IsShown() and f.parent == ns.main.footer and f.entry and f.entry.sec.key == key then return f end
  end
end
local order = table.concat(ch.order, ",")
local function search(text)
  ns.main.search:SetText(text)
  ns.main.search:Fire("OnTextChanged"); RunTimers()
end
search("nothing matches")
check(visible(ns) == normal and not icon("prof").match:IsShown(), "zoeken zonder treffers laat beide groepen staan")
search("linen")
check(header("prof") and ns.shownOrder.prof[1] == 2589 and icon("prof").match:IsShown() and table.concat(ch.order, ",") == order and ch.collapsed.alt, "zoekresultaat tijdelijk open zonder de indeling te wijzigen")
search("")
local linen, stone = BAGS[0][1], BAGS[0][2]
icon("prof"):Fire("OnEnter")
BAGS[0][1] = nil; event("BAG_UPDATE_DELAYED")
check(visible(ns) == normal and not CarefreeBagCategoryPopup:IsShown(), "laatste item weg sluit ook de popup")
BAGS[0][2] = nil; event("BAG_UPDATE_DELAYED")
check(visible(ns) == normal and icon("prof").normalAlpha == 0.5 and not next(ns.shownOrder.other), "lege groepen blijven op hun plek")
BAGS[0][1], BAGS[0][2] = linen, stone; event("BAG_UPDATE_DELAYED")
check(visible(ns) == normal, "beide groepen keren in de gekozen stand terug")
ns.SetHidden(6948, true); ns.SetHidden(2589, true); RunTimers()
check(visible(ns) == normal and ns.main.hiddenBtn.count.text == 2, "alle items verborgen, oog blijft bereikbaar")
ns.main.hiddenBtn:Fire("OnClick"); RunTimers()
check(visible(ns) == "hidden/", "alleen de gevulde groep Verborgen in beeld")
for i = 1, 2 do CarefreeBagItem1.overlay:Fire("OnClick"); RunTimers() end
ns.main.hiddenBtn:Fire("OnClick"); RunTimers()
check(visible(ns) == normal, "terughalen met het oog herstelt de indeling")
local c = ns.CatByKey("alt")
check(c.name == "For later" and c.icon == 321 and c.mailTo == "Thrall Stormrage" and ch.sort.alt == "manual" and ch.assign[123] == "alt", "lege groep behoudt naam, icoon, post, sortering en geleerde items")
ns.main:Hide(); ns.ShowMain(); RunTimers()
check(visible(ns) == normal and table.concat(ch.order, ",") == order, "heropenen behoudt volgorde en stand")

local function pick()
  CURSOR = { itemID = 6948, count = 1 }
  event("CURSOR_CHANGED")
end
local function choose(text)
  for _, option in ipairs(MENU) do
    if option.text == text then option.fn(); RunTimers(); return end
  end
  error("menu mist " .. text)
end
ns.DB.maxCols, ns.DB.showSort = 5, false -- ook met de oude instelling is sorteren bereikbaar
event("BAG_UPDATE_DELAYED")
local h = header("gear")
check(h.icon.file == ns.CategoryIcon("gear") and not h.toggle:IsShown() and not h.sort:IsShown(), "alleen icoon en titel in rust")
local function plus(key)
  for _, f in ipairs(ALLFRAMES) do
    if f.parent == ns.main.content and f.section == key and f:IsShown() then return f end
  end
end
check(not plus("other") and not plus("gear") and h.iconButton.points[1][4] == 21, "geen plus, wel vaste ruimte voor min in rust")
local width = h.fs:GetWidth()
function h:IsMouseOver() return true end
h:Fire("OnEnter"); h:Fire("OnLeave"); h:Fire("OnUpdate")
check(h.toggle:IsShown() and h.sort:IsShown() and h.fs:GetWidth() == width and h.toggle.points[1][1] == "LEFT" and h.iconButton.points[1][4] == 21 and h.title.points[1][2] == h.iconButton, "min links en sorteren rechts zonder verschuiving")
function h:IsMouseOver() return false end
ns.main.scroll:Fire("OnUpdate")
check(not h.toggle:IsShown() and not h.sort:IsShown() and h.iconButton.points[1][4] == 21, "knoppen weg en titel blijft staan")
local before = ns.main:GetHeight()
pick()
local empty, filled = plus("gear"), plus("other")
check(empty.points[1][2] == h and empty.points[2][1] == "TOPRIGHT" and empty:GetHeight() == 27, "lege groep over de hele breedte bereikbaar")
check(ns.main:GetHeight() == before and filled:GetHeight() == 27, "geen extra rij en de bron houdt zijn itemknoppen")
empty:Fire("OnEnter")
check(empty.edge:IsShown(), "gouden rand bij aanwijzen")
empty:Fire("OnLeave")
check(not empty.edge:IsShown(), "rand verdwijnt bij verlaten")
ClearCursor(); event("CURSOR_CHANGED")
check(not plus("gear") and not plus("other") and ns.main:GetHeight() == before, "plus en extra ruimte weg na annuleren")
h:Fire("OnMouseUp", "RightButton"); choose("Hide group")
icon("alt"):Fire("OnClick", "RightButton"); choose("Hide group")
check(not header("gear") and not icon("alt"), "verbergen via kop en icoon")
pick()
check(icon("gear").entry.dropOnly and icon("alt").entry.dropOnly and not icon("toBank"), "verborgen groepen alleen als doel")
check(visible(ns) == "other,quest,boe,grey,consum/keys,prof,alt,gear", "tijdelijke iconen achteraan in eigen volgorde")
local alt = icon("alt")
local tip
function GameTooltip:AddLine(text) tip = text end
alt:Fire("OnEnter")
check(alt.match:IsShown() and tip == "For later" and GameTooltip.anchor == "ANCHOR_TOP" and not CarefreeBagCategoryPopup:IsShown(), "alleen naam boven oplichtend icoon")
alt:Fire("OnLeave")
check(not alt.match:IsShown() and not GameTooltip:IsShown(), "naam en goud weg bij verlaten")
icon("prof"):Fire("OnEnter")
check(tip == "Professions" and not CarefreeBagCategoryPopup:IsShown(), "ook gevuld icoon toont alleen de naam bij slepen")
ClearCursor(); event("CURSOR_CHANGED")
check(not GameTooltip:IsShown() and not icon("prof").match:IsShown(), "annuleren verwijdert ook naam en markering")
check(not icon("alt") and not icon("gear") and not ch.assign[6948], "annuleren wist tijdelijke doelen")
pick()
icon("alt"):Fire("OnReceiveDrag"); RunTimers()
check(not CURSOR and ch.assign[6948] == "alt" and not icon("alt") and not icon("gear"), "ook na neerzetten weer verborgen")
ns.main:Hide()
ns = login()
check(not icon("alt") and ns.CS().assign[6948] == "alt", "verborgen na opnieuw inloggen")
ns.main.hiddenBtn:Fire("OnClick", "RightButton"); choose("For later")
ns.main.hiddenBtn:Fire("OnClick", "RightButton"); choose("Gear")
check(visible(ns) == normal and ch.collapsed.alt and table.concat(ch.order, ",") == order, "terughalen behoudt volgorde en stand")
pick()
header("gear"):Fire("OnReceiveDrag"); RunTimers()
check(ch.assign[6948] == "gear" and icon("alt").normalAlpha == 0.5, "lege kop accepteert item en lege bron blijft gedimd")
local m = ns.main
function m:GetPoint() return "TOPLEFT", UIParent, "TOPLEFT", 10, -200 end
local height = m:GetHeight()
icon("prof"):Fire("OnClick", "RightButton"); choose("Move back to bag")
check(header("prof") and m:GetHeight() > height and m.points[1][5] - m:GetHeight() == -200 - height, "uitklappen groeit omhoog")
local border = m.content.groupHighlight
check(border:IsShown() and border.points[1][2] == header("prof") and border:GetHeight() > ns.TILE + 16, "rand om kop en items")
border:Fire("OnUpdate", 1.2)
check(not border:IsShown(), "rand verdwijnt na uitklappen")
header("gear"):Fire("OnMouseUp", "RightButton"); choose("Hide group")
pick()
check(icon("gear").entry.dropOnly, "ook gevulde verborgen groep als doel")
ns.main:Hide()
ClearCursor(); event("CURSOR_CHANGED")
ns.ShowMain(); RunTimers()
check(not icon("gear") and not header("gear"), "annuleren met gesloten tas laat geen doelen achter")
ns.main:Hide()
MY_SURNAME = "Stormrage"
ns = login()
check(visible(ns) == fresh and not ns.CS().assign[6948] and ch.assign[6948] == "gear", "zelfde voornaam, ander karakter met eigen indeling")
local folded = ns.CS().folded
header("prof").toggle:Fire("OnClick")
header("gear").toggle:Fire("OnClick"); RunTimers()
check(visible(ns) == fresh and folded.prof and folded.gear and #ns.shownOrder.prof == 0, "ook lege kop blijft op zijn plek")
pick()
local p, g = plus("prof"), plus("gear")
p:Fire("OnEnter"); p:Fire("OnUpdate", 0.59)
check(p.edge:IsShown() and folded.prof, "goud, nog dicht voor 0,6 seconde")
p:Fire("OnLeave"); g:Fire("OnEnter"); g:Fire("OnUpdate", 0.2)
p:Fire("OnUpdate", 1); g:Fire("OnReceiveDrag"); RunTimers()
g:Fire("OnUpdate", 1)
check(folded.prof and folded.gear and ns.CS().assign[6948] == "gear" and #ns.shownOrder.gear == 0, "snel neerzetten in lege groep houdt beide dicht")
pick()
p:Fire("OnEnter"); ClearCursor(); event("CURSOR_CHANGED"); p:Fire("OnUpdate", 1)
check(folded.prof and not p.edge:IsShown(), "annuleren stopt openen en markering")
pick()
p:Fire("OnEnter"); ns.main:Hide(); p:Fire("OnUpdate", 1)
check(folded.prof, "tas sluiten stopt openen")
ClearCursor(); ns.ShowMain(); RunTimers()
pick()
p = plus("prof")
p:Fire("OnEnter"); p:Fire("OnUpdate", 0.6); RunTimers()
check(not folded.prof and ns.shownOrder.prof[1] == 2589 and p.edge:IsShown(), "na 0,6 seconde open met gouden rand")
p:Fire("OnReceiveDrag"); RunTimers()
check(not folded.prof and folded.gear and #ns.shownOrder.prof == 2, "na neerzetten open, lege bron onthoudt ingeklapte stand")
BAGS[0][1], BAGS[0][2] = nil, nil; event("BAG_UPDATE_DELAYED")
BAGS[0][1], BAGS[0][2] = linen, stone; event("BAG_UPDATE_DELAYED")
check(#ns.shownOrder.prof == 2 and visible(ns) == fresh, "open groep blijft open na leegmaken en hervullen")
check(not CarefreeBagDB.lastError, "geen addonfout")
