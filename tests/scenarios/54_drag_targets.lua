-- flavors: classic retail forever
local function check(ok, msg) assert(ok, "MISLUKT: " .. msg); print("ok  " .. msg) end
UIParent:SetSize(1280, 800)
CarefreeBagDB = {lang="en", maxCols=5}
BAGS[0] = {n=6}
for i=1,6 do
  ITEMS[i] = {name="Test "..i, quality=1, stack=1, icon=i, class=i==6 and 15 or 7}
  BAGS[0][i] = {itemID=i, count=1}
end
local ns=LoadAddon({})
local function event(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
event("ADDON_LOADED", "CarefreeBag"); event("PLAYER_LOGIN")
ns.ShowMain(); RunTimers()
local m=ns.main
check(math.abs(m.moneyAnchor:GetScale()-0.855)<0.0001, "geld en munten nog tien procent kleiner")
local prof, other=DropTarget("prof"), DropTarget("other")
function m.scroll:IsMouseOver() return true end
function prof.area:IsMouseOver() return true end
m.scroll:Fire("OnUpdate")
check(prof.area:GetHeight()==27+ns.TILE+ns.GAP and prof.toggle:IsShown() and prof.sort:IsShown() and prof.mail:IsShown(), "hele categorie inclusief items activeert knoppen")
check(not other.toggle:IsShown(), "andere categorie blijft rustig")
function prof.area:IsMouseOver() return false end
function other.area:IsMouseOver() return true end
m.scroll:Fire("OnUpdate")
check(other.toggle:IsShown() and not prof.toggle:IsShown() and not prof.mail:IsShown(), "alleen de aangewezen categorie")
local src=CarefreeBagItem6
check(src.secKey=="other" and #ns.shownOrder.prof==5, "volle rij boven de bron")
local y, height, group=src.points[1][5], m:GetHeight(), src.group
local updates=0
function src:UpdateCooldown() updates=updates+1 end
CURSOR={itemID=6,count=1}
event("CURSOR_CHANGED")
prof:Fire("OnEnter"); prof.iconButton:Fire("OnEnter"); m.scroll:Fire("OnUpdate")
check(not other.toggle:IsShown() and not prof.sort:IsShown() and not prof.mail:IsShown() and not prof.edit:IsShown(), "geen bediening tijdens slepen")
event("ITEM_LOCK_CHANGED",0,6)
event("BAG_UPDATE_COOLDOWN")
event("GET_ITEM_INFO_RECEIVED",99999,true)
check(src.group==group and updates==1, "geen nieuwe itemopbouw bij slepen, slot, cooldown en andere iteminfo")
local target=DropTarget("prof")
check(src.points[1][5]==y and m:GetHeight()==height, "bron blijft op dezelfde rij")
check(target:GetHeight()==27+ns.TILE+ns.GAP and target.points[2][1]=="TOPRIGHT", "doel beslaat kop en volledige gevulde rij")
target:Fire("OnEnter")
check(target.edge:IsShown(), "doel licht op")
event("BAG_UPDATE_DELAYED")
check(src.points[1][5]==y and target.edge:IsShown(), "ook na tasupdate tijdens slepen")
ClearCursor(); event("CURSOR_CHANGED")
check(other.toggle:IsShown(), "bediening keert terug bij annuleren")
check(not target:IsShown() and not target.edge:IsShown() and not ns.Assign()[6], "annuleren verwijdert de rand en leert niets")
CURSOR={itemID=6,count=1}
event("CURSOR_CHANGED")
target:Fire("OnReceiveDrag"); RunTimers()
check(ns.Assign()[6]=="prof" and not CURSOR and #ns.shownOrder.prof==6, "loslaten in gevulde groep")
check(not ns.DB.lastError, "geen addonfout")
