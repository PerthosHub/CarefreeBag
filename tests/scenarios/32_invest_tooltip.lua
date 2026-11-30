local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end
-- "Keep it!" (issue #27): items die naar verwachting veel meer waard worden. Alleen op Forever.
-- Doelprijs (lijst) / prijs nu (Auctionator, anders vendor) >= 1.5 = advies, met je stapel.
ITEMS = {
  [7068] = { name = "Elemental Fire", quality = 1, stack = 10, bind = 0, icon = 1, class = 7, price = 400 },
  [2589] = { name = "Linen Cloth", quality = 1, stack = 20, bind = 0, icon = 4, class = 7, price = 2 },
  [99001] = { name = "Pyrite", quality = 1, stack = 20, bind = 0, icon = 2, class = 7, price = 100 },
}
BAGS[0] = { n = 16, [1] = { itemID = 7068, count = 10 }, [2] = { itemID = 7068, count = 10 }, [3] = { itemID = 2589, count = 5 },
  [4] = { itemID = 99001, count = 3 } }
LOADED_ADDONS = {}
-- bestaat in het spel: alleen de items hierboven en Black Lotus (de rest van de lijst "bestaat niet")
C_Item.GetItemInfoInstant = function(id) if ITEMS[id] or id == 13468 then return id end end
function GetBuildInfo() return "11.0.0", "1", "", 16001 end
local NS = {}
LoadAddon(NS)
local function E(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
CarefreeBagDB = { lang = "en", autoBags = false, autoSellAsked = true, autoSell = false }
E("ADDON_LOADED", "CarefreeBag"); E("PLAYER_LOGIN")
SlashCmdList.CAREFREEBAG("show"); E("BAG_UPDATE_DELAYED"); RunTimers()
local function Tile(id) for _, f in ipairs(ALLFRAMES) do if f.isCarefreeItem and f.shown and f.group and f.group.itemID == id then return f end end end
local lines
local tt = { AddLine = function(_, l) lines[#lines + 1] = l end }
local function Tip(id) lines = {}; NS.InvestLine(tt, Tile(id).group); return table.concat(lines, " | ") end
local fire = Tile(7068).group

-- 0. Groene rand op het vakje (alleen zolang er nog een verkoopmoment komt); telt niet als "bekeken"
if os.date("%Y%m%d") + 0 <= 20270131 then
  check(Tile(7068).investKeep == true and Tile(7068).cfbInvest[1].shown and Tile(7068).cfbInvest[2].shown, "groene rand op Elemental Fire")
  check(not Tile(2589).investKeep, "geen groene rand op Linen Cloth")
  local inv0 = CarefreeBagDB.invest
  check(not (inv0 and inv0.items and inv0.items[7068] and inv0.items[7068].hover), "markering schrijft geen tooltip-uitkomst")
  -- AH al hoog: de rand gaat weer uit
  Auctionator = { API = { v1 = { GetAuctionPriceByItemLink = function() return 20000 end } } }
  NS.Refresh(); RunTimers()
  check(Tile(7068).investKeep == false and not Tile(7068).cfbInvest[1].shown, "AH al 2g: groene rand uit")
  Auctionator = nil
  NS.Refresh(); RunTimers()
  local on, off = 0, 0
  for _, l in ipairs(CarefreeBagDB.events or {}) do
    if l:find("green glow on: item 7068", 1, true) then on = on + 1 end
    if l:find("green glow off: item 7068, sell now", 1, true) then off = off + 1 end
  end
  check(on >= 1 and off == 1, "log: rand aan en uit, met reden")
  fire = Tile(7068).group
end

-- 1. Geen Auctionator: vergelijken met de vendor (4s), voor de piek van 8-10 dec (2.5g)
local a = NS.InvestAdvice(fire, 20261201)
check(a and a.each == 25000 and a.key == "dec" and not a.fromAH and math.abs(a.factor - 62.5) < 0.01, "vendor: 2.5g / 4s = 62.5x, moment dec")
check(math.abs(a.total - 25000 * 20 * 0.95) < 0.5, "stapel van 20 na 5% AH-kosten")
-- 2. Na 10 dec: het volgende moment (2g)
a = NS.InvestAdvice(fire, 20261211)
check(a and a.each == 20000 and a.key == "jan", "na 10 dec: eind dec - jan, 2g")
-- 3. Na januari: niets meer
check(NS.InvestAdvice(fire, 20270201) == nil, "na 31 jan 2027: geen advies")
-- 4. Met AH-prijs: 30s nu = 8.3x
Auctionator = { API = { v1 = { GetAuctionPriceByItemLink = function(c, link) if link:find("Elemental Fire") then return 3000 end end } } }
a = NS.InvestAdvice(fire, 20261201)
check(a and a.fromAH and math.abs(a.factor - 25000 / 3000) < 0.01, "AH 30s: factor 8.3x")
-- 5. AH al hoog (2g): 2.5g / 2g = 1.25 < 1.5 = geen advies
Auctionator.API.v1.GetAuctionPriceByItemLink = function(c, link) if link:find("Elemental Fire") then return 20000 end end
check(NS.InvestAdvice(fire, 20261201) == nil, "AH al 2g: onder 1.5x, geen 'Keep it'")
Auctionator = nil
-- 6. Item niet in de lijst
check(NS.InvestAdvice(Tile(2589).group, 20261201) == nil, "Linen Cloth: niet in de lijst")
-- 7. Ander ID dan in de lijst: op naam herkend, echte ID in de log
a = NS.InvestAdvice(Tile(99001).group, 20261201)
check(a and a.each == 15000 and a.key == "jan", "Pyrite op naam herkend, hoogste moment dat nog komt = jan (1.5g)")
local found = false
for _, l in ipairs(CarefreeBagDB.events or {}) do if l:find("Pyrite is item 99001", 1, true) then found = true end end
check(found, "ID van Pyrite in DB.events")
-- 8. Tooltipregel en Shift
local s = Tip(7068)
if os.date("%Y%m%d") + 0 <= 20270131 then
  check(s:find("Keep it! Could be", 1, true) and s:find("Your 20 =", 1, true) and s:find("Hold Shift for more", 1, true), "tooltip: Keep it + stapel + Shift-hint: " .. s)
  SHIFT = true; s = Tip(7068); SHIFT = false
  check(s:find("not a promise", 1, true) and s:find("Fire Protection", 1, true) and not s:find("Hold Shift", 1, true), "Shift: voorbehoud + reden")
end
-- 9. Niet op andere WoW-versies
function GetBuildInfo() return "1.15.8", "1", "", 11508 end
check(NS.InvestAdvice(fire, 20261201) == nil, "Classic Era: geen advies")
-- 10. Logs om van te leren (DB.invest + DB.events)
function GetBuildInfo() return "11.0.0", "1", "", 16001 end
local inv = CarefreeBagDB.invest
check(inv and inv.items[7068] and inv.items[7068].hover and inv.items[7068].vendor == 400, "DB.invest: laatste tooltip-uitkomst + vendorprijs van Elemental Fire")
check(inv.items[99001] and inv.items[99001].name == "Pyrite", "DB.invest: Pyrite onder zijn echte ID")
local function Ev(pat) for _, l in ipairs(CarefreeBagDB.events or {}) do if l:find(pat, 1, true) then return l end end end
check(Ev("Elemental Fire (7068): keep") and Ev("Elemental Fire (7068): sell now"), "events: keep en sell now (één keer per uitkomst)")
-- Dagelijkse AH-prijzen per ID (Auctionator) en ID-controle na inloggen
Auctionator = { API = { v1 = { GetAuctionPriceByItemLink = function() end,
  GetAuctionPriceByItemID = function(c, id) if id == 13468 then return 220000 end end } } }
E("PLAYER_LOGIN"); RunTimers(); RunTimers()
local today = tonumber(os.date("%Y%m%d"))
check(inv.items[13468] and inv.items[13468].ah[today] == 220000, "Black Lotus: AH-prijs van vandaag bewaard")
check(Ev("AH prices today: 1 of"), "events: hoeveel items een AH-prijs hadden")
check(Ev("item 12811 (Righteous Orb) does not exist"), "events: ID dat niet in het spel bestaat")
check(Ev("item 249399 (Frilled Lichen) does not exist"), "events: ook de nieuwe Forever-ID's worden gecontroleerd")
Auctionator = nil
