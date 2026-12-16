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

Drag(-3 * STEP, 0)
check(CarefreeBagDB.maxCols == 7 and main.w == w0 - 3 * STEP, "smaller gesleept: 7 kolommen (" .. tostring(CarefreeBagDB.maxCols) .. ")")
check(CarefreeBagDB.maxViewH and main.scrollMax > 0, "zelfde hoogte, past niet meer: scrollen")
local x1, y1 = TopLeft()
check(math.abs(x1 - x0) < 0.01 and math.abs(y1 - y0) < 0.01, "hoek linksboven blijft op zijn plek")
check(CarefreeBagDB.pos and select(4, main:GetPoint(1)) == CarefreeBagDB.pos.x, "plek opgeslagen")
local logged; for _, l in ipairs(CarefreeBagDB.log) do if l:find("resize: 10 -> 7 columns", 1, true) then logged = true end end
check(logged, "log: van 10 naar 7 kolommen")

Drag(0, -5000)
check(main.scroll.h == 2 * STEP, "heel laag gesleept: altijd minstens twee rijen")
Drag(0, 5000)
check(CarefreeBagDB.maxViewH == nil, "zo hoog dat alles past: hoogte weer vanzelf")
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
