local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end
-- #33: tas slepen aan het hoekje rechtsonder. Breedte = kolommen, hoogte = maximum (daarna scrollen).
ITEMS = {}
BAGS[0] = { n = 60 }
for i = 1, 60 do
  ITEMS[1000 + i] = { name = "Item " .. i, quality = 1, stack = 1, bind = 0, icon = i, price = 5 }
  BAGS[0][i] = { itemID = 1000 + i, count = 1 }
end
UIParent.w, UIParent.h = 1920, 1200
local CX, CY = 0, 0
function GetCursorPosition() return CX, CY end
local make = CreateFrame
function CreateFrame(kind, name, parent, template)
  local f = make(kind, name, parent, template)
  if template == "MinimalScrollBar" then
    f.template = template
    function f:RegisterCallback(event, fn, owner) self.move = function(value) fn(owner, value) end end
    function f:Init(visible, step) self.visible, self.step = visible, step end
    function f:SetScrollPercentage(value) self.value = value; self.move(value) end
  end
  return f
end
local NS = {}
LoadAddon(NS)
local function E(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
CarefreeBagDB = { lang = "en", autoBags = false, autoSellAsked = true, autoSell = false, maxCols = 10 }
E("ADDON_LOADED", "CarefreeBag"); E("PLAYER_LOGIN"); RunTimers()
local main, grip = CarefreeBagFrame, CarefreeBagResizeGrip
-- echte ankers onthouden (de mock geeft anders altijd CENTER)
function main:GetPoint() return unpack(self.points[1]) end
SlashCmdList.CAREFREEBAG("show"); RunTimers()
local STEP = NS.TILE + NS.GAP
local function Drag(dx, dy)
  CX, CY = 500, 500; grip:Fire("OnMouseDown", "LeftButton")
  CX, CY = 500 + dx, 500 - dy; grip:Fire("OnUpdate"); RunTimers()
  grip:Fire("OnMouseUp", "LeftButton"); RunTimers()
end
-- plek van de hoek linksboven, gerekend vanaf de ankerhoek rechtsonder
local function TopLeft() local _, _, _, x, y = main:GetPoint(1); return x - main.w, y + main.h end

check(CarefreeBagDB.maxViewH == nil and main.scrollMax == 0, "standaard: hoogte vanzelf, niets te scrollen")
local x0, y0, w0 = TopLeft()
w0 = main.w
Drag(0, 0)
check(main.w == w0 and CarefreeBagDB.maxCols == 10 and CarefreeBagDB.maxViewH == nil, "alleen klikken: niets verandert")

CarefreeBagDB.maxViewH = 900; Drag(0, 0)
check(CarefreeBagDB.maxViewH == 900, "alleen klikken: ingestelde hoogte blijft")
CarefreeBagDB.maxViewH = nil

local before = main:GetWidth()
local reads, info = 0, C_Container.GetContainerItemInfo
function C_Container.GetContainerItemInfo(...) reads = reads + 1; return info(...) end
CX, CY = 500, 500; grip:Fire("OnMouseDown", "LeftButton")
for i = 1, 12 do CX = CX - STEP/4; grip:Fire("OnUpdate"); RunTimers() end
check(main:GetWidth() == before - 3*STEP + main.scrollExtra and NS.DB.maxCols == 10, "live smaller tijdens slepen")
check(main.scrollMax > 0 and CarefreeBagItem8.points[1][4] == 0, "achtste item live naar volgende rij")
local oldView = main.scroll:GetHeight()
CY = 550; grip:Fire("OnUpdate")
check(main.scroll:GetHeight() == oldView - 50, "hoogte volgt cursor")
CY = 500; grip:Fire("OnUpdate")
check(reads == 0, "geen itemscans tijdens twaalf muisbewegingen")
grip:Fire("OnMouseUp", "LeftButton"); RunTimers()
check(reads >= 60, "inhoud pas bij loslaten opnieuw gelezen")
C_Container.GetContainerItemInfo = info

check(CarefreeBagDB.maxCols == 7 and main.w == w0 - 3 * STEP + main.scrollExtra, "smaller gesleept: 7 kolommen (" .. tostring(CarefreeBagDB.maxCols) .. ")")
check(CarefreeBagDB.maxViewH and main.scrollMax > 0, "zelfde hoogte, past niet meer: scrollen")
local bar = main.scrollBar
check(bar.backing and main.footer.edge:IsShown(), "gedekte scrollbalk en scheiding bij scrollen")
check(bar:IsShown() and bar.template == "MinimalScrollBar" and bar.visible < 1 and bar.step > 0, "smalle Blizzard-scrollbalk")
function main.scroll:GetVerticalScroll() return self.offset or 0 end
function main.scroll:SetVerticalScroll(v) self.offset = v end
bar.move(0.5)
local previous = main.scrollMax / 2
check(main.scroll.offset == previous, "slepen naar halverwege")
main.hiddenBtn:Fire("OnClick"); RunTimers()
check(main.scroll.offset == 0, "verborgen items vanaf de bovenkant")
main.hiddenBtn:Fire("OnClick"); RunTimers()
check(main.scroll.offset == previous and bar.value == 0.5, "scrollpositie hersteld")
main.scroll:Fire("OnMouseWheel", 1)
check(bar.value < 0.5, "muiswiel en schuif blijven synchroon")
local x1, y1 = TopLeft()
check(math.abs(x1 - x0) < 0.01 and math.abs(y1 - y0) < 0.01, "hoek linksboven blijft op zijn plek")
check(CarefreeBagDB.pos and select(4, main:GetPoint(1)) == CarefreeBagDB.pos.x, "plek opgeslagen")
local logged; for _, l in ipairs(CarefreeBagDB.log) do if l:find("resize: 10 -> 7 columns", 1, true) then logged = true end end
check(logged, "log: van 10 naar 7 kolommen")

Drag(0, -5000)
check(main.scroll.h == 2 * STEP, "heel laag gesleept: altijd minstens twee rijen")
Drag(0, 5000)
check(CarefreeBagDB.maxViewH == nil, "zo hoog dat alles past: hoogte weer vanzelf")
check(main.footer.edge:IsShown() and not bar:IsShown(), "alleen de schaduw blijft als alles past")
Drag(-5000, 0)
check(CarefreeBagDB.maxCols == 5, "nooit smaller dan 5 kolommen")
Drag(9000, 0)
check(CarefreeBagDB.maxCols == 30, "nooit breder dan 30 kolommen")

-- tas dicht tijdens het slepen: slepen stopt, geen fout
CX, CY = 500, 500; grip:Fire("OnMouseDown", "LeftButton")
CX = 500 - 4 * STEP; grip:Fire("OnUpdate"); main:Hide(); RunTimers()
check(grip.scripts.OnUpdate == nil, "tas dicht: slepen gestopt")
local cols = CarefreeBagDB.maxCols
CX = 0; grip:Fire("OnMouseUp", "LeftButton"); RunTimers()
check(CarefreeBagDB.maxCols == cols, "loslaten daarna doet niets meer")
