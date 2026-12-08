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
NS.main.miniBtn:Fire("OnClick")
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

-- Op: vakje valt weg
BAGS[0][2] = nil
E("BAG_UPDATE_DELAYED")
check(S(Shown()) == "4599" and S(Recent()) == "4599", "linnen op: vakje weg: " .. S(Shown()))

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
check(CarefreeBagDB.lastError == nil, "geen fout: " .. tostring(CarefreeBagDB.lastError))
