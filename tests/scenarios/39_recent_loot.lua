local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end
-- Kleine tas "Recent loot" (MiniBag.lua): de laatste items die erbij kwamen, één vakje per item,
-- nieuwste vooraan; op = weg; aantal vakjes instelbaar; open/dicht onthouden per karakter.
ITEMS = {
  [4599] = { name = "Cured Ham Steak", quality = 1, stack = 20, bind = 0, icon = 3, class = 0, sub = 5, price = 10 },
  [2589] = { name = "Linen Cloth", quality = 1, stack = 20, bind = 0, icon = 4, class = 7, price = 5 },
  [2592] = { name = "Wool Cloth", quality = 1, stack = 20, bind = 0, icon = 5, class = 7, price = 6 },
  [858] = { name = "Lesser Healing Potion", quality = 1, stack = 5, bind = 0, icon = 6, class = 0, price = 7 },
  [774] = { name = "Malachite", quality = 1, stack = 20, bind = 0, icon = 7, class = 7, price = 8 },
}
BAGS[0] = { n = 16, [1] = { itemID = 4599, count = 5 } }
LOADED_ADDONS = {}

local NS
local function E(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
local function Load()
  NS = {}
  LoadAddon(NS)
  E("ADDON_LOADED", "CarefreeBag"); E("PLAYER_LOGIN"); RunTimers()
end
local function Recent() return CFC().miniRecent or {} end
local function Shown()
  local ids = {}
  for i = 1, 10 do
    local b = _G["CarefreeBagMini" .. i]
    if b and b.shown and b.group then ids[#ids + 1] = b.group.itemID end
  end
  return ids
end
local function S(t) return table.concat(t, ",") end

CarefreeBagDB = { lang = "en", autoBags = false }
Load()
check(#Recent() == 0, "inloggen: wat je al had is niet nieuw")
check(not NS.MiniIsOpen(), "standaard dicht")

-- Loot: linnen erbij
BAGS[0][2] = { itemID = 2589, count = 2 }
E("BAG_UPDATE_DELAYED")
check(S(Recent()) == "2589", "linnen vooraan: " .. S(Recent()))

-- Openen via het icoontje in de grote tas
SlashCmdList.CAREFREEBAG("show"); RunTimers()
check(NS.main.miniBtn ~= nil, "icoontje in de grote tas")
NS.main.miniBtn:Fire("OnClick", "RightButton")
local menu = CarefreeBagRecentMenu
check(menu:IsShown() and not NS.MiniIsOpen(), "rechtsklik toont opties")
check(menu.parent == UIParent and menu.window.preview and menu.window.used == 5 and not menu.window.icons[0], "los venster met vijf vakjes zonder rugzak")
check(menu.blizzard.caption.text ~= menu.recent.caption.text, "uitleg per keuze")
local owner, lines
function GameTooltip:SetOwner(frame) owner, lines = frame, {} end
function GameTooltip:AddLine(text) lines[#lines+1] = text end
for _, row in ipairs({menu.blizzard, menu.backpack, menu.recent, menu.window, menu.onOpen.backpack, menu.onOpen.recent, menu.minus, menu.plus}) do
  row:Fire("OnEnter")
  check(owner == row and GameTooltip:IsShown() and #lines >= 2 and lines[2] ~= "", "uitleg bij hover")
  row:Fire("OnLeave")
  check(not GameTooltip:IsShown(), "tooltip verdwijnt")
end
GameTooltip.SetOwner, GameTooltip.AddLine = nil, nil
check(not menu.numbers and not menu.capacity, "alleen min, aantal en plus")
for i = 1, 5 do menu.plus:Fire("OnClick") end
check(NS.MiniSlots() == 10 and menu.window.used == 10 and not menu.plus.enabled, "bovengrens los venster")
for i = 1, 7 do menu.minus:Fire("OnClick") end
check(NS.MiniSlots() == 3 and not menu.window.icons[4]:IsShown() and not menu.minus.enabled, "ondergrens los venster")
for i = 1, 2 do menu.plus:Fire("OnClick") end
menu.minus:Fire("OnClick")
check(NS.MiniSlots() == 4, "aantal via menu")
menu.plus:Fire("OnClick")
check(NS.MiniSlots() == 5 and menu.value.text == 5, "plus en teller")
menu:Hide()
NS.main.miniBtn:Fire("OnClick", "LeftButton")
menu.window:Fire("OnClick")
menu:Hide()
RunTimers()
check(NS.MiniIsOpen() and CFC().miniOpen == true, "open, en onthouden voor dit karakter")
check(S(Shown()) == "2589", "linnen in het eerste vakje: " .. S(Shown()))

-- Meer ham: ham gaat naar voren, linnen schuift op
BAGS[0][1].count = 6
E("BAG_UPDATE_DELAYED")
check(S(Shown()) == "4599,2589", "ham vooraan: " .. S(Shown()))
-- Nog meer linnen: weer vooraan, maar één vakje
BAGS[0][3] = { itemID = 2589, count = 1 }
E("BAG_UPDATE_DELAYED")
check(S(Shown()) == "2589,4599", "linnen weer vooraan, één vakje: " .. S(Shown()))
check(_G.CarefreeBagMini1.group.count == 3 and #_G.CarefreeBagMini1.group.slots == 2, "getal = alles bij elkaar (2 stapels)")
-- Stapels samenvoegen of verplaatsen in de tas: niets nieuws
BAGS[0][2].count = 3; BAGS[0][3] = nil
E("BAG_UPDATE_DELAYED")
check(S(Shown()) == "2589,4599", "verplaatsen is geen loot: " .. S(Shown()))

-- Rechtsklik: zelfde route als in de grote tas, en in de log
local b = _G.CarefreeBagMini1
check(b:GetBagID() == 0 and b:GetID() == 2, "vakje wijst naar de echte tasplek (0:2)")
b:Fire("PreClick", "RightButton")
check(table.concat(CarefreeBagDB.log, "\n"):find("recent loot: right%-click on 2589"), "rechtsklik in de log")

-- Naar de bank: vakje valt weg (geen spookje)
NS.bankOpen = true
BAGS[0][2] = nil
E("BAG_UPDATE_DELAYED")
NS.bankOpen = nil
check(S(Shown()) == "4599" and S(Recent()) == "4599", "linnen naar de bank: vakje weg: " .. S(Shown()))
check(table.concat(CarefreeBagDB.log, "\n"):find("recent loot: 2589 left your bags %(bank open%), slot removed"), "reden in de log")

-- Laadscherm: tassen even leeg, daarna terug = niets nieuw
local saved = BAGS[0]; BAGS[0] = { n = 16 }
E("BAG_UPDATE_DELAYED")
BAGS[0] = saved
E("BAG_UPDATE_DELAYED")
check(S(Recent()) == "4599", "laadscherm: geen valse loot: " .. S(Recent()))

-- Aantal vakjes: 3
CarefreeBagDB.miniSlots = 3
BAGS[0][4] = { itemID = 2592, count = 1 }; E("BAG_UPDATE_DELAYED")
BAGS[0][5] = { itemID = 858, count = 1 }; E("BAG_UPDATE_DELAYED")
BAGS[0][6] = { itemID = 774, count = 1 }; E("BAG_UPDATE_DELAYED")
check(S(Shown()) == "774,858,2592", "3 vakjes: alleen de 3 nieuwste: " .. S(Shown()))
check(#Recent() == 4, "de lijst onthoudt er meer (voor als je het aantal ophoogt)")
CarefreeBagDB.miniSlots = 99
check(NS.MiniSlots() == 10, "nooit meer dan 10")

-- B (tassen openen/sluiten) laat de kleine tas met rust
SlashCmdList.CAREFREEBAG("show"); RunTimers()
check(NS.MiniIsOpen(), "grote tas dicht: kleine blijft open")

-- /reload: open + lijst blijven
Load()
check(NS.MiniIsOpen(), "na reload weer open")
check(S(Recent()) == "774,858,2592,4599", "lijst blijft na reload: " .. S(Recent()))

-- Kruisje: dicht en onthouden
NS.MiniSetOpen(false, "X button")
check(not NS.MiniIsOpen() and CFC().miniOpen == nil, "kruisje: dicht en onthouden")
Load()
check(not NS.MiniIsOpen(), "na reload blijft hij dicht")
-- Dicht: blijft wel bijhouden
BAGS[0][7] = { itemID = 2589, count = 1 }; E("BAG_UPDATE_DELAYED")
check(Recent()[1] == 2589, "ook dicht houdt hij bij wat erbij komt")

-- Stapel splitsen en neerleggen: geen loot
BAGS[0][1].count = 10; E("BAG_UPDATE_DELAYED") -- ham: meer = vooraan
check(Recent()[1] == 4599, "ham vooraan")
C_Container.SplitContainerItem(0, 1, 4); E("BAG_UPDATE_DELAYED")
check(Recent()[1] == 4599, "split: ham staat er nog")
BAGS[0][9] = CURSOR; CURSOR = nil; E("BAG_UPDATE_DELAYED")
BAGS[0][8] = { itemID = 2592, count = 1 }; E("BAG_UPDATE_DELAYED") -- wol erbij
check(Recent()[1] == 2592, "gesplitste stapel neerleggen is geen loot: " .. S(Recent()))
C_Container.SplitContainerItem(0, 1, 2); E("BAG_UPDATE_DELAYED")
BAGS[0][11] = CURSOR; CURSOR = nil; E("BAG_UPDATE_DELAYED")
check(Recent()[1] == 2592, "nog een keer splitsen: geen loot: " .. S(Recent()))

-- Een tas die later laadt (of omgehangen wordt): wat erin zit is niet nieuw
BAGS[1] = { n = 6, [1] = { itemID = 774, count = 3 }, [2] = { itemID = 858, count = 2 } }
E("BAG_UPDATE_DELAYED")
check(Recent()[1] == 2592, "tas erbij: niets als nieuw gemarkeerd: " .. S(Recent()))
BAGS[1][3] = { itemID = 4599, count = 1 }; E("BAG_UPDATE_DELAYED")
check(Recent()[1] == 4599, "daarna werkt het weer gewoon")

-- CarefreeBag uit: kleine tas weg; weer aan: terug
NS.MiniSetOpen(true, "test")
NS.SetEnabled(false)
check(not NS.MiniIsOpen() and CFC().miniOpen == true, "CFB uit: verborgen, open blijft onthouden")
NS.SetEnabled(true)
check(NS.MiniIsOpen(), "CFB weer aan: kleine tas terug")

-- Ingelogd in een gevecht met de kleine tas open: na het gevecht gevuld
for i = 1, 10 do rawset(_G, "CarefreeBagMini" .. i, nil) end -- vakjes van de vorige keer laden weg
ITEMS[5000] = { name = "Test Ring", quality = 2, stack = 1, bind = 2, icon = 8, class = 4, price = 50 }
INVENTORY = { [11] = 5000 }
function GetInventoryItemID(unit, slot) return INVENTORY[slot] end
COMBAT = true
Load()
check(NS.MiniIsOpen() and #Shown() == 0, "in gevecht: open, nog geen vakjes")
COMBAT = nil
E("PLAYER_REGEN_ENABLED")
check(#Shown() > 0, "na het gevecht: vakjes gevuld (" .. #Shown() .. ")")

-- Uitrusting wisselen: het oude stuk in je tas is geen loot (beide volgordes van events)
NOW = NOW + 10
INVENTORY[11] = 858; BAGS[1][4] = { itemID = 5000, count = 1 }
E("PLAYER_EQUIPMENT_CHANGED", 11); E("BAG_UPDATE_DELAYED")
check(not S(Recent()):find("5000"), "gear uit (event eerst): niet in recent loot: " .. S(Recent()))
NOW = NOW + 10
BAGS[1][4] = nil; INVENTORY[11] = 5000
E("BAG_UPDATE_DELAYED"); E("PLAYER_EQUIPMENT_CHANGED", 11)
NOW = NOW + 10
INVENTORY[11] = 858; BAGS[1][4] = { itemID = 5000, count = 1 }
E("BAG_UPDATE_DELAYED"); E("PLAYER_EQUIPMENT_CHANGED", 11)
check(not S(Recent()):find("5000"), "gear uit (tas eerst): weer weggehaald: " .. S(Recent()))
NOW = NOW + 10
BAGS[1][4].count = 2; E("BAG_UPDATE_DELAYED")
check(Recent()[1] == 5000, "daarna echte loot van hetzelfde item telt wel: " .. S(Recent()))

-- WoW's eigen "nieuw"-effect op de knop (rand + flits): in de mini bag nooit tonen (alles is daar nieuw)
local b1 = _G.CarefreeBagMini1
local playing = true
b1.NewItemTexture = CreateFrame("Frame"); b1.NewItemTexture:Show()
b1.newitemglowAnim = { IsPlaying = function() return playing end, Stop = function() playing = false end }
-- zoals WoW: de knop zet het effect zelf weer aan bij het tonen
b1:SetScript("OnShow", function(self) self.NewItemTexture:Show() end)
b1:Hide()
BAGS[1][4].count = 3; E("BAG_UPDATE_DELAYED")
check(b1.shown and not b1.NewItemTexture.shown, "nieuw-rand verborgen in de mini bag")
check(not playing, "nieuw-gloed gestopt")
local logText = table.concat(CarefreeBagDB.log, "\n")
check(logText:find("recent loot: hid new%-item glow %(NewItemTexture,newitemglowAnim%) on 1 slots"), "in de log, met wat er aan stond")
local function HidLines()
  local n = 0
  for _, l in ipairs(CarefreeBagDB.log) do if l:find("hid new%-item") then n = n + 1 end end
  return n
end
local before = HidLines()
NS.MiniRefresh(); NS.MiniRefresh()
check(HidLines() == before, "niet elke verversing opnieuw in de log")

-- Verkocht bij de vendor: grijs spookje met muntje, blijft staan; rechtsklik = terugkopen
ITEMS[6000] = { name = "Shiny Trinket", quality = 0, stack = 20, bind = 0, icon = 9, class = 15, price = 25 }
BAGS[0].n = 30; E("BAG_UPDATE_DELAYED") -- grotere tas (nieuwe basis), ruimte voor de rest van de test
BAGS[0][12] = { itemID = 6000, count = 4 }; E("BAG_UPDATE_DELAYED")
check(Recent()[1] == 6000, "trinket vooraan")
MerchantFrame.shown = true
BAGS[0][12] = nil; E("BAG_UPDATE_DELAYED")
local gone = CFC().miniGone or {}
check(Recent()[1] == 6000 and gone[6000] and gone[6000].k == "sold" and gone[6000].n == 4, "verkocht: blijft vooraan als spookje (x4)")
local gh = NS.miniGhosts[1]
check(gh and gh.shown and gh.itemID == 6000 and gh.kind == "sold", "spookje in het eerste vakje")
check(not _G.CarefreeBagMini1.shown or _G.CarefreeBagMini1.group == nil, "geen echte knop onder het spookje")
check(table.concat(CarefreeBagDB.log, "\n"):find("recent loot: 6000 %[Shiny Trinket%] sold %(x4%), shown greyed out"), "verkocht in de log, met naam")
check(CFC().miniGone[6000].name == "Shiny Trinket", "naam onthouden")
gh:Fire("OnEnter"); gh:Fire("OnEnter")
local hovers = 0
for _, l in ipairs(CarefreeBagDB.log) do if l:find("hover ghost 6000 %(sold%), item tooltip ok") then hovers = hovers + 1 end end
check(hovers == 1, "aanwijzen: één keer in de log (" .. hovers .. ")")
-- Terugkopen
local BOUGHT
rawset(_G, "GetNumBuybackItems", function() return 2 end)
rawset(_G, "GetBuybackItemLink", function(i) return i == 2 and "|cff9d9d9d|Hitem:6000::::|h[Shiny Trinket]|h|r" or "|Hitem:2589::|h[x]|h" end)
rawset(_G, "BuybackItem", function(i) BOUGHT = i; BAGS[0][12] = { itemID = 6000, count = 4 } end)
gh:Fire("OnClick", "RightButton")
check(BOUGHT == 2, "rechtsklik koopt terug uit het juiste buyback-vakje")
E("BAG_UPDATE_DELAYED")
check(not (CFC().miniGone or {})[6000] and Recent()[1] == 6000 and _G.CarefreeBagMini1.group and _G.CarefreeBagMini1.group.itemID == 6000,
  "teruggekocht: weer een echt item")
check(not NS.miniGhosts[1].shown, "spookje weg")
-- Niet meer in de buyback-lijst: melding, niets gekocht
MerchantFrame.shown = true
BAGS[0][12] = nil; E("BAG_UPDATE_DELAYED")
BOUGHT = nil
rawset(_G, "GetNumBuybackItems", function() return 0 end)
NS.miniGhosts[1]:Fire("OnClick", "RightButton")
check(BOUGHT == nil and table.concat(CarefreeBagDB.log, "\n"):find("buy back 6000: not in the buyback list"), "niet terug te kopen: in de log")
MerchantFrame.shown = false

-- Opgebruikt (geen vendor open): spookje met kruisje
BAGS[0][13] = { itemID = 2592, count = 1 }; E("BAG_UPDATE_DELAYED")
BAGS[0][13] = nil; BAGS[0][8] = nil; BAGS[0][4] = nil; E("BAG_UPDATE_DELAYED")
check(Recent()[1] == 2592 and CFC().miniGone[2592] and CFC().miniGone[2592].k == "used", "opgebruikt: spookje 'used'")

-- Aantrekken: gewoon weg
NOW = NOW + 10
BAGS[0][14] = { itemID = 5000, count = 1 }; E("BAG_UPDATE_DELAYED")
local had5000 = false
for _, id in ipairs(Recent()) do if id == 5000 then had5000 = true end end
check(had5000, "ring in de lijst")
for b = 0, 1 do for s, it in pairs(BAGS[b]) do if type(it) == "table" and it.itemID == 5000 then BAGS[b][s] = nil end end end
INVENTORY[11] = 5000
E("BAG_UPDATE_DELAYED")
local still = false
for _, id in ipairs(Recent()) do if id == 5000 then still = true end end
check(not still and not CFC().miniGone[5000], "aangetrokken: geen spookje")

-- /reload: spookjes blijven
Load()
check(CFC().miniGone[6000] and CFC().miniGone[2592], "na reload: spookjes onthouden")
check(NS.miniGhosts[1] and NS.miniGhosts[1].shown and NS.miniGhosts[1].itemID == 2592, "na reload: spookje getekend")
-- Nieuwe loot duwt spookjes er aan de achterkant uit (lijst max 10)
for i = 1, 10 do
  ITEMS[7000 + i] = { name = "Junk " .. i, quality = 0, stack = 1, bind = 0, icon = 1, class = 15, price = 1 }
  BAGS[0][14 + i] = { itemID = 7000 + i, count = 1 }; E("BAG_UPDATE_DELAYED")
end
check(not CFC().miniGone[6000] and not CFC().miniGone[2592], "eruit geduwd: spookjes vergeten")
check(CarefreeBagDB.lastError == nil, "geen fout: " .. tostring(CarefreeBagDB.lastError))
