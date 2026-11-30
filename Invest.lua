-- Invest.lua: "Keep it!" in de tooltip van items die naar verwachting veel meer waard worden
-- (issue #27, Johans lijst van 2026-11-30). Alleen op WoW Forever, alleen de tooltip:
-- Auto Sell en "Bags full" veranderen niet.
--
-- Rekenen: doelprijs (vast, uit de lijst) gedeeld door de prijs van nu (Auctionator, anders de
-- vendorprijs). Pas vanaf 1.5x zegt CFB "Keep it!". Stijgt het AH, dan zakt de factor en
-- verdwijnt het advies vanzelf. Per item het hoogste moment dat nog komt; na de laatste datum
-- is de regel weg.
--
-- Lijst bijwerken: alleen MOMENTS en ITEMS hieronder. Prijzen in koper (1g = 10000).
local ADDON, ns = ...

-- uit eerdere bestanden:
local T = ns.T

local MIN_FACTOR = 1.5 -- vanaf hoeveel keer meer waard "Keep it!"
local AH_CUT = 0.05    -- het AH houdt 5% in (zoals in Data.lua)
local COLOR, GREEN, GREY = "|cff66ccff", "|cff40ff40", "|cff999999"
local G = 10000        -- 1 goud in koper

-- Verkoopmomenten: tot en met deze dag (jjjjmmdd) geldt de prijs van dat moment.
local MOMENTS = {
	{ key = "dec", last = 20261210 }, -- 8-10 december 2026: raid launch
	{ key = "jan", last = 20270131 }, -- eind december - januari 2027: casual 60-golf
}
local function MomentText(key)
	if key == "dec" then return T("around Dec 8-10") end
	return T("in late Dec - Jan")
end

-- Waarom wordt het meer waard (met Shift zichtbaar). Kort en algemeen, zodat het in 8 talen kan.
local WHY = {
	fire = function() return T("Needed for Fire Protection Potions for the new raids.") end,
	frost = function() return T("Needed for Frost Protection Potions for the new raids.") end,
	potion = function() return T("Needed for raid potions and elixirs.") end,
	flask = function() return T("Needed for raid flasks.") end,
	food = function() return T("Needed for raid food.") end,
	scarce = function() return T("Scarce Forever material, used in many new recipes.") end,
	craft = function() return T("Needed for end-game crafting, enchants and gear.") end,
	stone = function() return T("Needed for sharpening stones and weightstones.") end,
}

-- id = itemID (Classic); name = Engelse naam (reserve als het ID niet klopt of onbekend is:
-- dan herkent CFB het item op naam, alleen in een Engelse client, en zet het echte ID in de log).
-- dec/jan = verwachte gemiddelde prijs per stuk op dat moment.
local ITEMS = {
	-- Deel 1: laag risico
	{ id = 7068, name = "Elemental Fire", dec = 2.5 * G, jan = 2 * G, why = "fire" },
	{ id = 7067, name = "Elemental Earth", dec = 2 * G, jan = 4 * G, why = "stone" },
	{ id = 7070, name = "Elemental Water", dec = 1.5 * G, jan = 1.25 * G, why = "frost" },
	{ id = 7077, name = "Heart of Fire", dec = 2 * G, jan = 1.5 * G, why = "fire" },
	{ id = 7079, name = "Globe of Water", dec = 1.25 * G, jan = 1 * G, why = "frost" },
	{ id = 4402, name = "Small Flame Sac", dec = 8500, jan = 6500, why = "fire" },
	{ id = 1288, name = "Large Venom Sac", dec = 1 * G, jan = 8500, why = "potion" },
	{ id = 19441, name = "Huge Venom Sac", dec = 1 * G, jan = 8500, why = "potion" },
	{ name = "Pyrite", dec = 4000, jan = 1.5 * G, why = "scarce" },
	{ name = "Pristine Leather", dec = 5000, jan = 1.5 * G, why = "scarce" },
	{ name = "Pristine Hide", dec = 1.5 * G, jan = 4 * G, why = "scarce" },
	{ name = "Frilled Lichen", dec = 6000, jan = 1.75 * G, why = "scarce" },
	{ id = 8831, name = "Purple Lotus", dec = 4500, jan = 8500, why = "potion" },
	{ id = 13422, name = "Stonescale Eel", dec = 2 * G, jan = 3.5 * G, why = "flask" },
	{ id = 6358, name = "Oily Blackmouth", dec = 5500, jan = 8500, why = "potion" },
	{ id = 6359, name = "Firefin Snapper", dec = 6000, jan = 1 * G, why = "potion" },
	{ id = 12208, name = "Tender Wolf Meat", dec = 2000, jan = 3500, why = "food" },
	{ id = 12203, name = "Red Wolf Meat", dec = 2000, jan = 3500, why = "food" },
	{ id = 12207, name = "Giant Egg", dec = 2200, jan = 3500, why = "food" },
	{ id = 20424, name = "Sandworm Meat", dec = 5500, jan = 1 * G, why = "food" },
	{ id = 13755, name = "Winter Squid", dec = 8500, jan = 2 * G, why = "food" },
	{ id = 7912, name = "Solid Stone", dec = 3500, jan = 5500, why = "stone" },
	{ id = 12365, name = "Dense Stone", dec = 4500, jan = 7000, why = "stone" },
	{ id = 8169, name = "Thick Hide", dec = 5500, jan = 8500, why = "craft" },
	{ id = 8171, name = "Rugged Hide", dec = 2 * G, jan = 4 * G, why = "craft" },
	{ id = 4611, name = "Blue Pearl", dec = 4000, jan = 7000, why = "craft" },
	-- Deel 2: hogere instap
	{ id = 14227, name = "Ironweb Spider Silk", dec = 2.5 * G, jan = 4 * G, why = "craft" },
	{ id = 2452, name = "Swiftthistle", dec = 1 * G, jan = 1.5 * G, why = "potion" },
	{ id = 13464, name = "Golden Sansam", dec = 8500, jan = 1.4 * G, why = "potion" },
	{ id = 13926, name = "Golden Pearl", dec = 14 * G, jan = 28 * G, why = "craft" },
	{ id = 7078, name = "Essence of Fire", dec = 5.5 * G, jan = 8.5 * G, why = "craft" },
	{ id = 7080, name = "Essence of Water", dec = 5.5 * G, jan = 8.5 * G, why = "craft" },
	{ id = 7076, name = "Essence of Earth", dec = 6.5 * G, jan = 10 * G, why = "craft" },
	{ id = 7082, name = "Essence of Air", dec = 6.5 * G, jan = 10 * G, why = "craft" },
	{ id = 18512, name = "Larval Acid", dec = 2.5 * G, jan = 4 * G, why = "craft" },
	{ id = 12363, name = "Arcane Crystal", dec = 28 * G, jan = 42 * G, why = "craft" },
	{ id = 12811, name = "Righteous Orb", dec = 20 * G, jan = 35 * G, why = "craft" },
	{ id = 13468, name = "Black Lotus", dec = 38 * G, jan = 46 * G, why = "flask" },
	{ id = 13463, name = "Dreamfoil", dec = 1.1 * G, jan = 1.85 * G, why = "potion" },
	{ id = 8846, name = "Gromsblood", dec = 1 * G, jan = 1.65 * G, why = "flask" },
	{ id = 13466, name = "Plaguebloom", dec = 1.25 * G, jan = 2 * G, why = "potion" },
	{ id = 13465, name = "Mountain Silversage", dec = 1.15 * G, jan = 1.85 * G, why = "potion" },
}

local byID, byName = {}, {}
for _, it in ipairs(ITEMS) do
	if it.id then byID[it.id] = it end
	byName[it.name:lower()] = it
end

-- Alleen WoW Forever (interface 16001): op andere versies klopt de voorspelling niet.
local function IsForever()
	local toc = GetBuildInfo and select(4, GetBuildInfo())
	return toc == 16001
end

local function Today() return tonumber(date and date("%Y%m%d") or "") or 0 end

-- Welk item uit de lijst is dit? Eerst op ID, anders op (Engelse) naam.
local noted = {}
local function Find(g)
	local it = byID[g.itemID]
	if it then return it end
	local name = g.name or (GetItemInfo and g.link and GetItemInfo(g.link))
	it = name and byName[name:lower()]
	if it and not noted[g.itemID] then
		noted[g.itemID] = true
		-- zodat we het echte ID kunnen vastzetten in ITEMS
		ns.Note("invest", ("%s is item %s (list: %s)"):format(it.name, tostring(g.itemID), tostring(it.id or "no ID")))
	end
	return it
end

-- Het hoogste moment dat nog komt (of nil als alle momenten voorbij zijn).
local function Target(it, today)
	local best, key
	for _, m in ipairs(MOMENTS) do
		local p = it[m.key]
		if p and today <= m.last and (not best or p > best) then best, key = p, m.key end
	end
	return best, key
end

local function Money(m) return GetMoneyString and GetMoneyString(math.floor(m), true) or tostring(math.floor(m)) end

local function Factor(f)
	if f >= 100 then return "100x+" end
	if f >= 10 then return ("%dx"):format(math.floor(f + 0.5)) end
	return (("%.1f"):format(f):gsub("%.0$", "")) .. "x"
end

-- Advies voor een vakje: nil, of { each, key, factor, fromAH, total, why }.
function ns.InvestAdvice(g, today)
	if not (g and g.itemID) or not IsForever() then return nil end
	local it = Find(g)
	if not it then return nil end
	local each, key = Target(it, today or Today())
	if not each then return nil end
	local ah = ns.AHPrice and ns.AHPrice(g.link)
	local now = ah or g.price or 0
	if now <= 0 then return nil end
	local f = each / now
	if f < MIN_FACTOR then return nil end
	return { each = each, key = key, factor = f, fromAH = ah ~= nil, count = g.count or 1,
		total = each * (g.count or 1) * (1 - AH_CUT), why = it.why }
end

-- Regel(s) onder de AH/vendor-regel (Data.lua, HookAHTooltip).
function ns.InvestLine(tt, g)
	local a = ns.InvestAdvice(g)
	if not a then return end
	if not (ns.AHPrice and ns.AHPrice(g.link)) then tt:AddLine(" ") end -- anders staat de lege regel er al
	local white = function(s) return "|r|cffffffff" .. s .. "|r" .. GREEN end
	local text = T("Keep it! Could be %s each %s."):format(white(Money(a.each)), MomentText(a.key)) .. " "
	if a.fromAH then
		text = text .. T("That is %s today's AH price."):format(white(Factor(a.factor)))
	else
		text = text .. T("That is %s the vendor price."):format(white(Factor(a.factor)))
	end
	if a.count > 1 then text = text .. " " .. T("Your %d = %s."):format(a.count, white(Money(a.total))) end
	local shift = IsShiftKeyDown and IsShiftKeyDown()
	if not shift then text = text .. " |r" .. GREY .. T("Hold Shift for more.") end
	tt:AddLine(COLOR .. "CarefreeBag:|r " .. GREEN .. text .. "|r", 1, 1, 1, true)
	if shift then
		tt:AddLine(GREY .. T("Estimate for WoW Forever, not a promise.") .. "|r", 1, 1, 1, true)
		local why = WHY[a.why]
		if why then tt:AddLine(GREY .. why() .. "|r", 1, 1, 1, true) end
	end
end
