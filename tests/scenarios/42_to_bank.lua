local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end
-- Vaste groep To Bank (issue #32): aan/uit bij de vaste groepen (standaard uit), en per karakter
-- "Move automatically" (standaard aan). Bank open = alles uit To Bank naar de bank, behalve wat je
-- met "Keep N" in je tassen houdt. Bank vol: melden, niet blijven proberen.
ITEMS = {
  [2318] = { name = "Light Leather", quality = 1, stack = 20, bind = 0, icon = 2, class = 7, price = 4 },
  [2589] = { name = "Linen Cloth", quality = 1, stack = 20, bind = 0, icon = 4, class = 7, price = 2 },
  [4599] = { name = "Cured Ham Steak", quality = 1, stack = 20, bind = 0, icon = 3, class = 0, sub = 5, price = 10 },
  [118] = { name = "Minor Healing Potion", quality = 1, stack = 5, bind = 0, icon = 5, class = 0, sub = 1, price = 5 },
  [6948] = { name = "Hearthstone", quality = 1, stack = 1, bind = 1, icon = 6 },
}
BANK_CONTAINER = -1
BAGS[0] = { n = 16, [1] = { itemID = 2318, count = 20 }, [2] = { itemID = 2318, count = 15 }, [3] = { itemID = 2589, count = 7 },
  [4] = { itemID = 4599, count = 5 }, [5] = { itemID = 118, count = 3 }, [6] = { itemID = 6948, count = 1, bound = true } }
BAGS[-1] = { n = 6 }
LOADED_ADDONS = {}
local NS = {}
LoadAddon(NS)
local function E(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
CarefreeBagDB = { lang = "en", autoBags = false, autoSellAsked = true, autoSell = false }
E("ADDON_LOADED", "CarefreeBag"); E("PLAYER_LOGIN")
SlashCmdList.CAREFREEBAG("show"); E("BAG_UPDATE_DELAYED"); RunTimers()
local function Chat(pat) for i = #LOG, 1, -1 do if LOG[i]:find("CHAT") and LOG[i]:find(pat, 1, true) then return LOG[i] end end end
local function Logged(pat) return table.concat(CarefreeBagDB.log or {}, "\n"):find(pat, 1, true) end
local function total(b, id) local n = 0; for s = 1, BAGS[b].n do local it = BAGS[b][s]; if it and it.itemID == id then n = n + it.count end end; return n end
local function Sec(id) return NS.SectionOf({ itemID = id, classID = ITEMS[id].class, subclassID = ITEMS[id].sub or 0, quality = 1 }) end
local function Title() for _, s in ipairs(NS.SectionList()) do if s.key == "toBank" then return s.title end end end
local function Bank() E("BANKFRAME_OPENED"); for _ = 1, 40 do RunTimers() end end

-- 1. Standaard: groep uit, schakelaar per karakter aan
check(CarefreeBagDB.fixedOn.toBank == false, "To Bank staat standaard uit")
check(NS.BankAuto() == true and CFC().bankAutoOff == nil, "automatisch wegzetten staat standaard aan")
check(Title() == nil, "groep uit: niet in de tas")
check(NS.FixOrder()[#NS.FixOrder()-1] == "other", "Other staat vlak boven Keys")
CFC().assign[2589] = "toBank"
check(Sec(2589) ~= "toBank", "groep uit: gesleept item valt terug")

-- 2. Aanzetten via de opties (vinkje vóór de naam), rij heeft het vinkje "Move automatically"
SlashCmdList.CAREFREEBAG(""); RunTimers()
local row; for _, f in ipairs(ALLFRAMES) do if f.key == "toBank" and f.onCb and f.shown then row = f end end
check(row and row.onCb:IsShown(), "To Bank heeft een aan/uit-vinkje in de opties")
row.onCb:SetChecked(true); row.onCb:Fire("OnClick"); RunTimers()
check(CarefreeBagDB.fixedOn.toBank == true and Logged("fixed group toBank on"), "To Bank aangezet (en gelogd)")
check(row.cb1:IsShown() and row.cb1:GetChecked() and row.cb1.label.text == "Move automatically", "vinkje 'Move automatically' staat aan")
check(Sec(2589) == "toBank" and Title() == "To Bank", "linnen staat in To Bank")

-- 3. Bank open: linnen helemaal weg, leer houdt Keep 10, de rest blijft staan
CFC().assign[2318] = "toBank"; CFC().stock = { [2318] = 10 }
Bank()
check(total(0, 2589) == 0 and total(-1, 2589) == 7, "linnen in de bank (" .. total(0, 2589) .. "/" .. total(-1, 2589) .. ")")
check(total(0, 2318) == 10 and total(-1, 2318) == 25, "leer: Keep 10 blijft in de tassen, 25 naar de bank")
check(total(0, 4599) == 5 and total(0, 118) == 3, "items buiten To Bank blijven staan")
check(CURSOR == nil, "niets aan de muis")
check(Chat("To the bank:") and Chat("Linen Cloth x7"), "chatregel met wat er naar de bank ging")
check(Logged("to bank: moved 7 item(s), 1 kind(s)"), "log: hoeveel items uit To Bank")
E("BANKFRAME_CLOSED")

-- 4. Schakelaar uit (per karakter): niets vanzelf, titel zegt het
row.cb1:SetChecked(false); row.cb1:Fire("OnClick"); RunTimers()
check(CFC().bankAutoOff == true and NS.BankAuto() == false and CarefreeBagDB.bankAuto == nil, "uit: alleen bij dit karakter onthouden")
check(Logged("to bank: move automatically off"), "log: schakelaar uit")
check(Title():find("moving is off", 1, true), "titel: (moving is off)")
CFC().assign[4599] = "toBank"; CFC().stock = {}
Bank()
check(total(0, 4599) == 5 and total(-1, 4599) == 0, "schakelaar uit: ham blijft in de tassen")
check(Logged("to bank: moving is off"), "log: waarom niets verplaatst")
E("BANKFRAME_CLOSED")

-- 5. Weer aan + bank vol: wat past gaat, de rest wordt gemeld (niet blijven proberen)
row.cb1:SetChecked(true); row.cb1:Fire("OnClick"); RunTimers()
CFC().assign[118] = "toBank"
local function Free() local n = 0; for s = 1, BAGS[-1].n do if not BAGS[-1][s] then n = n + 1 end end; return n end
for s = 1, BAGS[-1].n do if not BAGS[-1][s] and Free() > 1 then BAGS[-1][s] = { itemID = 6948, count = 1 } end end
local free = Free()
check(free == 1, "bank heeft nog één vrij vakje")
Bank()
local moved = total(-1, 4599) + total(-1, 118)
check(moved == 5 or moved == 3, "één soort past nog (" .. moved .. ")")
check(Chat("Bank full, still in your bags:"), "chatregel: bank vol")
check(Logged("to bank: bank full"), "log: bank vol")
check(CURSOR == nil, "niets aan de muis")
E("BANKFRAME_CLOSED")

-- 6. Slepen naar To Bank bij open bank: meteen weg
for s = 1, BAGS[-1].n do if BAGS[-1][s] and BAGS[-1][s].itemID == 6948 then BAGS[-1][s] = nil end end
for s = 1, BAGS[-1].n do if BAGS[-1][s] and (BAGS[-1][s].itemID == 4599 or BAGS[-1][s].itemID == 118) then BAGS[0][10 + s] = BAGS[-1][s]; BAGS[-1][s] = nil end end
CFC().assign[4599], CFC().assign[118] = nil, nil
E("BANKFRAME_OPENED"); for _ = 1, 10 do RunTimers() end
check(total(0, 4599) == 5, "ham staat nog in de tassen")
NS.Assign()[4599] = "toBank"; NS.BankMoveSoon("dropped")
for _ = 1, 20 do RunTimers() end
check(total(0, 4599) == 0 and total(-1, 4599) == 5, "na slepen bij open bank: meteen in de bank")
E("BANKFRAME_CLOSED")

-- 7. Een eigen groep van iemand anders die "To Bank" heet, blijft een eigen groep
table.insert(CFC().cats, { key = "tobank", name = "To Bank" })
CFC().assign[2589] = "tobank"
check(Sec(2589) == "tobank", "eigen groep 'tobank' blijft los van de vaste groep")
check(NS.NewCatKey("To Bank") ~= "toBank" and NS.NewCatKey("Keys") ~= "keys", "nieuwe groep krijgt nooit de sleutel van een vaste groep")
check(CarefreeBagDB.lastError == nil, "geen fout: " .. tostring(CarefreeBagDB.lastError))
