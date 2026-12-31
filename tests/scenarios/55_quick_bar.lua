-- flavors: classic retail forever
local function check(ok, msg) assert(ok, "MISLUKT: " .. msg); print("ok  " .. msg) end
UIParent:SetSize(1280, 800)
CarefreeBagDB = {lang="en"}
ITEMS[2589] = {name="Linen Cloth", quality=1, stack=20, icon=1, class=7}
ITEMS[6948] = {name="Hearthstone", quality=1, stack=1, icon=2, class=15}
BAGS[0] = {n=3, [1]={itemID=2589,count=5}, [2]={itemID=6948,count=1}}
local ns = LoadAddon({})
local function event(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
event("ADDON_LOADED","CarefreeBag"); event("PLAYER_LOGIN")
ns.ShowMain(); RunTimers()
local m, ch = ns.main, ns.CS()
local function header(key)
  for _, f in ipairs(ns.DragSections()) do if f.sec.key == key then return f.header end end
end
local function choose(text)
  for _, o in ipairs(MENU) do if o.text == text then o.fn(); RunTimers(); return end end
  error(text)
end
local function click(b) b:Fire("OnClick","LeftButton"); RunTimers() end
local a = CarefreeBagCategory1
a:Fire("OnClick","RightButton"); choose("Move back to bag")
check(not a:IsShown() and header("keys"), "sleutelring terug naar tas")
local inBar, x, y = true, 0, 0
function m.footer:IsMouseOver() return inBar end
function m.scroll:IsMouseOver() return not inBar end
function m.scroll:GetTop() return 500 end
function GetCursorPosition() return x,y end
local function start(source)
  source = source.title or source
  source:Fire("OnMouseDown","LeftButton")
  source.holdTimer:Fire("OnUpdate",0.15)
  x=x+4
  m.dragGuide:Fire("OnUpdate",0.02)
end
local function stop(source) (source.title or source):Fire("OnMouseUp","LeftButton"); RunTimers() end
local prof = header("prof")
function m:GetPoint() return "CENTER", UIParent, "CENTER", 0, self.centerY or 0 end
local height = m:GetHeight()
ns.MoveCategory("prof",true); RunTimers()
m.centerY = m.points[1][5]
check(m.centerY < 0 and math.abs(m.centerY - (m:GetHeight()-height)/2)<0.01, "onderkant blijft staan bij verplaatsen naar snelbalk")
ns.MoveCategory("prof",false); RunTimers()
check(m.points[1][5]==0 and m:GetHeight()==height, "geen verschuiving na heen en terug")
m.centerY = 0
prof = header("prof")
click(prof.toggle)
start(prof)
check(m.footer.placeholder:IsShown() and m.dragGuide:IsShown(), "lege snelbalk verschijnt bij slepen")
stop(prof)
check(a.entry.sec.key=="prof" and ch.folded.prof and not m.footer.placeholder:IsShown(), "ingeklapte groep naar snelbalk")
header("other"):Fire("OnMouseUp","RightButton"); choose("Move to quick bar")
local b = CarefreeBagCategory2
check(b.entry.sec.key=="other", "menu plaatst achteraan")
a:Fire("OnEnter"); click(a)
local p = CarefreeBagCategoryPopup
a:Fire("OnLeave"); b:Fire("OnEnter"); p:Fire("OnUpdate")
check(p.pinned and p.key=="prof" and p:IsShown(), "andere hover vervangt vastgezet venster niet")
function p:IsMouseOver() return true end
event("GLOBAL_MOUSE_DOWN")
BAGS[0][1].count=4; event("BAG_UPDATE_DELAYED")
check(p.pinned and p.slotCount==1, "itemklik en update houden venster vast")
local linen=BAGS[0][1]; BAGS[0][1]=nil; event("BAG_UPDATE_DELAYED")
check(p.pinned and p.empty:IsShown() and a.normalAlpha==0.5, "laatste item weg houdt vastgezet venster open")
BAGS[0][1]=linen; event("BAG_UPDATE_DELAYED")
click(b)
check(p.pinned and p.key=="other" and not p.empty:IsShown(), "klik wisselt categorie")
click(b)
check(not p:IsShown(), "tweede klik sluit")
click(a)
function p:IsMouseOver() return false end
event("GLOBAL_MOUSE_DOWN")
check(not p:IsShown(), "buiten klikken sluit")
CURSOR={itemID=6948,count=1}; event("CURSOR_CHANGED")
a:Fire("OnEnter"); a:Fire("OnUpdate",0.59)
check(a.match:IsShown() and not p:IsShown(), "goud zonder direct voorbeeld")
a:Fire("OnUpdate",0.02)
check(p:IsShown() and p.preview and p.drop:IsShown(), "sleepvoorbeeld na 0,6 seconde")
ClearCursor(); event("CURSOR_CHANGED")
check(not p:IsShown() and not a.match:IsShown(), "annuleren sluit sleepvoorbeeld")
local order = table.concat(ch.order,",")
x=-10; start(b); stop(b)
check(a.entry.sec.key=="other" and b.entry.sec.key=="prof" and table.concat(ch.order,",")==order, "eigen snelbalkvolgorde")
inBar,y=false,470
local before=header("gear").points[1][5]
start(b)
check(m.dragGuide.line and header("gear").points[1][5]==before-24, "gouden lijn en ruimte voor een kop")
stop(b)
check(header("prof").folded and ch.order[2]=="prof" and ch.order[3]=="gear", "op gekozen plek in eerdere stand")
local function search(text)
  m.search:SetText(text); m.search:Fire("OnTextChanged"); RunTimers()
end
search("linen")
check(ns.shownOrder.prof[1]==2589 and ch.folded.prof, "ingeklapte groep tijdelijk open")
search("")
check(#ns.shownOrder.prof==0, "na zoeken weer dicht")
header("prof"):Fire("OnMouseUp","RightButton"); choose("Hide group")
search("linen")
check(ns.shownOrder.prof[1]==2589 and ch.hiddenGroups.prof, "verborgen groep tijdelijk open")
search("")
check(not header("prof") and ch.hiddenGroups.prof, "na zoeken weer verborgen")
m.hiddenBtn:Fire("OnClick","RightButton"); choose("Professions")
check(header("prof").folded and not ch.hiddenGroups.prof, "via het oog terug in de eerdere stand")
ns.SetHidden(2589,true); RunTimers()
search("linen")
check(ns.shownOrder.hidden[1]==2589, "ook afzonderlijk verborgen item vindbaar")
search("")
check(not ns.shownOrder.hidden and ns.Hidden()[2589], "individueel verborgen blijft verborgen")
click(a); m:Hide(); ns.ShowMain(); RunTimers()
check(not p:IsShown() and a.entry.sec.key=="other", "tas sluiten wist alleen vastgezet venster")
SlashCmdList.CAREFREEBAG("resetgroups"); RunTimers()
check(not ch.quickOrder and not next(ch.folded) and a.entry.sec.key=="keys", "groepsreset herstelt ook de sleutelring")
check(not ns.DB.lastError,"geen addonfout")
