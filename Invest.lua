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
	{ id = 249391, name = "Pyrite", dec = 4000, jan = 1.5 * G, why = "scarce" },
	{ id = 249427, name = "Pristine Leather", dec = 5000, jan = 1.5 * G, why = "scarce" },
	{ id = 249428, name = "Pristine Hide", dec = 1.5 * G, jan = 4 * G, why = "scarce" },
	{ id = 249399, name = "Frilled Lichen", dec = 6000, jan = 1.75 * G, why = "scarce" },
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

---------------------------------------------------------------------------
-- Leren van echte gegevens: alles in DB.invest (SavedVariables), zodat we na een paar weken
-- de voorspelling kunnen vergelijken met wat er in het spel gebeurde.
--   DB.invest.items[sleutel] = { name, id, ah = { [jjjjmmdd] = AH-prijs }, vendor, hover = { datum, uitkomst } }
--   sleutel = itemID, of "naam" voor items uit de lijst zonder ID.
-- Problemen (ID bestaat niet, naam klopt niet, geen prijs) ook als ns.Note("invest", ...) in DB.events.
---------------------------------------------------------------------------
local MAX_DAYS = 90 -- per item hooguit zoveel dagen AH-prijs bewaren

local function Store(it, itemID)
	if not ns.DB then return nil end
	ns.DB.invest = ns.DB.invest or {}
	local inv = ns.DB.invest
	inv.items = inv.items or {}
	local key = itemID or it.id or it.name
	local r = inv.items[key]
	if not r then r = { name = it.name, id = itemID or it.id, ah = {} }; inv.items[key] = r end
	r.ah = r.ah or {}
	return r
end

local function KeepDays(days)
	local list = {}
	for d in pairs(days) do list[#list + 1] = d end
	if #list <= MAX_DAYS then return end
	table.sort(list)
	for i = 1, #list - MAX_DAYS do days[list[i]] = nil end
end

-- AH-prijs van vandaag per item uit de lijst (Auctionator per itemID). Bij inloggen en AH dicht.
local function DailyPrices()
	if not IsForever() or not ns.DB then return end
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	local byIDFn = api and api.GetAuctionPriceByItemID
	local today, n, priced = Today(), 0, 0
	for _, it in ipairs(ITEMS) do
		if it.id then
			n = n + 1
			local price
			if byIDFn then
				local ok, p = pcall(byIDFn, "CarefreeBag", it.id)
				if ok and type(p) == "number" and p > 0 then price = p end
			end
			if price then
				priced = priced + 1
				local r = Store(it)
				if r then r.ah[today] = price; KeepDays(r.ah) end
			end
		end
	end
	local inv = ns.DB.invest or {}
	ns.DB.invest = inv
	if inv.lastDay ~= today or inv.lastPriced ~= priced then
		inv.lastDay, inv.lastPriced = today, priced
		if not api then
			ns.Note("invest", "no Auctionator: no AH prices for the list")
		else
			ns.Note("invest", ("AH prices today: %d of %d items with ID%s"):format(priced, n, byIDFn and "" or " (Auctionator has no price-by-ID)"))
		end
	end
end

-- Bestaan de ID's uit de lijst in dit spel, en heten ze zoals in de lijst? (Engelse client)
local checked
local function CheckIDs(retry)
	if not IsForever() or (checked and not retry) then return end
	checked = true
	if not retry and ns.DB then
		-- één keer per dag per versie, anders loopt DB.events vol bij elke login
		ns.DB.invest = ns.DB.invest or {}
		local stamp = Today() .. " " .. tostring(ns.VERSION)
		if ns.DB.invest.idCheck == stamp then return end
		ns.DB.invest.idCheck = stamp
	end
	local english = not GetLocale or GetLocale() == "enUS" or GetLocale() == "enGB"
	local waiting = 0
	for _, it in ipairs(ITEMS) do
		if not it.id then
			if not retry then ns.Note("invest", ("%s: no item ID in the list yet (found by name when you see it)"):format(it.name)) end
		else
			local exists = true
			if C_Item and C_Item.GetItemInfoInstant then exists = C_Item.GetItemInfoInstant(it.id) ~= nil
			elseif GetItemInfoInstant then exists = GetItemInfoInstant(it.id) ~= nil end
			if not exists then
				if not retry then ns.Note("invest", ("item %d (%s) does not exist in this game"):format(it.id, it.name)) end
			else
				local name = GetItemInfo and GetItemInfo(it.id)
				if not name then
					waiting = waiting + 1
					if not retry and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, it.id) end
					if retry then ns.Note("invest", ("item %d (%s): no item info from the game"):format(it.id, it.name)) end
				elseif english and name ~= it.name then
					ns.Note("invest", ("item %d is \"%s\" in the game, the list says \"%s\""):format(it.id, name, it.name))
				end
			end
		end
	end
	if waiting > 0 and not retry then C_Timer.After(30, function() ns.Try("invest check", CheckIDs, true) end) end
end

-- Wat de tooltip besliste, één keer per item per sessie in de log, en altijd de laatste keer in DB.invest.
local told = {}
local function Remember(g, it, result, detail)
	local r = Store(it, g.itemID)
	if r then
		r.vendor = g.price
		r.hover = { day = Today(), result = result, detail = detail }
	end
	local line = ("%s (%s): %s%s"):format(it.name, tostring(g.itemID), result, detail and (", " .. detail) or "")
	if told[g.itemID] ~= result then
		told[g.itemID] = result
		ns.Note("invest", line)
	end
end

-- Advies voor een vakje: { each, key, factor, fromAH, total, why }, of nil + reden
-- (geen reden = niet in de lijst of niet op Forever).
-- quiet = voor de markering op het vakje: niets bijhouden als "tooltip bekeken".
function ns.InvestAdvice(g, today, quiet)
	if not (g and g.itemID) or not IsForever() then return nil end
	local it = Find(g)
	if not it then return nil end
	local function No(result, detail)
		if not quiet then Remember(g, it, result, detail) end
		return nil, result .. (detail and (", " .. detail) or "")
	end
	local noAH = ns.NoAH(g.rep or g) -- soulbound e.d.: niet te veilen, dus ook niet bewaren om te verkopen
	if noAH then return No("can't be auctioned", noAH) end
	local each, key = Target(it, today or Today())
	if not each then return No("list expired") end
	local ah = ns.AHPrice and ns.AHPrice(g.link)
	local now = ah or g.price or 0
	if now <= 0 then return No("no price", "no AH price and no vendor price") end
	local f = each / now
	local detail = ("target %d (%s), now %d (%s), %.2fx"):format(each, key, now, ah and "AH" or "vendor", f)
	if not quiet and ah and ns.DB then local r = Store(it, g.itemID); if r then r.ah[Today()] = ah; KeepDays(r.ah) end end
	if f < MIN_FACTOR then return No("sell now", detail) end
	if not quiet then Remember(g, it, "keep", detail) end
	return { each = each, key = key, factor = f, fromAH = ah ~= nil, count = g.count or 1,
		total = each * (g.count or 1) * (1 - AH_CUT), why = it.why, name = it.name }, detail
end

---------------------------------------------------------------------------
-- Markering op de vakjes: vaste groene rand bij "Keep it!" (zelfde vorm als de oranje
-- rand van quest-restjes in QuestItems.lua, maar het icoon wordt niet grijs).
---------------------------------------------------------------------------
local function Rings(b)
	if b.cfbInvest then return b.cfbInvest end
	local p = {}
	-- twee lagen over elkaar: één laag was in het spel te zwak
	for i, sub in ipairs({ 4, 5 }) do
		local t = b:CreateTexture(nil, "OVERLAY", nil, sub)
		t:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
		t:SetBlendMode("ADD")
		t:SetVertexColor(0.1, 1, 0.1)
		t:SetPoint("CENTER")
		t:SetSize(ns.TILE * 1.85, ns.TILE * 1.85)
		t:Hide()
		p[i] = t
	end
	b.cfbInvest = p
	return p
end

local marked = {} -- itemID -> stond de rand aan (alleen veranderingen in de log)

-- Aangeroepen voor elk vakje in het tassenvenster (BagWindow.lua, SetupItemButton), na QuestMark.
function ns.InvestMark(b, g)
	local a, reason = ns.InvestAdvice(g, nil, true)
	local show = a ~= nil
	if show and (b.questKind == "start" or (b.cfbQuest and b.cfbQuest.border:IsShown())) then
		show, reason = false, "quest mark goes first"
	end
	if reason and marked[g.itemID] ~= show then
		marked[g.itemID] = show
		ns.Note("invest", ("green glow %s: item %s, %s"):format(show and "on" or "off", tostring(g.itemID), reason))
	end
	b.investKeep = show
	if not show and not b.cfbInvest then return end
	for _, t in ipairs(Rings(b)) do t:SetShown(show) end
end

ns.OnEvent("PLAYER_LOGIN", "invest", function()
	C_Timer.After(20, function() ns.Try("invest check", CheckIDs); ns.Try("invest prices", DailyPrices) end)
end)
-- Na een AH-bezoek heeft Auctionator nieuwe prijzen gescand.
ns.OnEvent("AUCTION_HOUSE_CLOSED", "invest", function()
	C_Timer.After(2, function()
		ns.Try("invest prices", DailyPrices)
		-- groene randen meteen bij de nieuwe prijzen
		if ns.main and ns.main:IsShown() and ns.Refresh then pcall(ns.Refresh) end
	end)
end)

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
