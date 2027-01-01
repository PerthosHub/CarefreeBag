-- CarefreeBag: Stock.lua
-- "Keep N" per item (issues #22 + #24, Johans ontwerp 2026-11-27): Shift + muiswiel op een item
-- in je tassen = hoeveel je er altijd bij je wilt hebben. Dan doet CFB vanzelf:
--  * vendor: bijkopen tot N (als de vendor het verkoopt, alleen voor goud);
--  * bank: aanvullen tot N uit de bank, en alles boven N naar de bank;
--  * AH: een lijstje met wat je tekort komt (AuctionList.lua);
--  * tassen: zak je onder N, dan één regel in de chat ("Running low").
-- N = 0: alles naar de bank (zo heb je ook een "naar de bank"-item, #24). Per karakter: ch.stock[itemID] = N.
-- Shift + muiswiel is een bewuste uitzondering op "geen verborgen trucjes" (Johans keuze,
-- 2026-11-27); daarom staat het in de tooltip van elk stapelbaar item, en het getal op het vakje.
-- Gedeelde namen staan in de addon-tabel `ns` (zie CLAUDE.md).
local ADDON, ns = ...
-- uit eerdere bestanden:
local Log, Print, Scan, T = ns.Log, ns.Print, ns.Scan, ns.T

local STEPS = { 1, 2, 3, 4, 5, 10, 15, 20, 25, 30, 40, 50, 60, 80, 100, 120, 150, 200 }
local MAX_BUY = 200      -- noodrem: nooit meer dan dit in één keer kopen
local MAX_BANK_STEPS = 150 -- noodrem voor verplaatsen bij de bank (één stapel per stap)

-- Instellingen van dit karakter: [itemID] = N.
function ns.Stock()
	local ch = ns.CharEntry()
	if not ch then return {} end
	ch.stock = ch.stock or {}
	return ch.stock
end

-- Hoeveel van elk item zit er in je tassen (zonder bank en sleutelring)? Eén keer scannen.
local function Counts()
	local n = {}
	for _, e in ipairs(Scan()) do
		if not e.key then n[e.itemID] = (n[e.itemID] or 0) + (e.count or 1) end
	end
	return n
end
local function Have(id) return Counts()[id] or 0 end

local function ItemName(id)
	local ok, name, link = pcall(C_Item.GetItemInfo, id)
	return (ok and (link or name)) or ("item " .. tostring(id))
end

local function Money(m) return GetMoneyString and GetMoneyString(math.floor(m), true) or tostring(m) end

-- Volgende stap van het muiswiel. Omhoog: uit → 1 → 2 … 200. Omlaag: … 1 → 0 (alles naar de bank) → uit.
local function Next(n, up)
	if up then
		if n == nil or n == 0 then return 1 end
		for _, s in ipairs(STEPS) do if s > n then return s end end
		return n
	end
	if n == nil or n == 0 then return nil end
	if n == 1 then return 0 end
	local prev = 1
	for _, s in ipairs(STEPS) do
		if s >= n then return prev end
		prev = s
	end
	return prev
end
ns.StockNext = Next -- voor de tests

---------------------------------------------------------------------------
-- Op het vakje en in de tooltip
---------------------------------------------------------------------------

-- Kleur van het Keep N-getal: goud = op peil, oranje = te weinig (ook in het AH-lijstje).
function ns.StockColor(n, have)
	if n and n > 0 and have < n then return 1, 0.6, 0.2 end
	return 1, 0.82, 0
end

-- Klein getal rechtsboven op het vakje (linksboven staat "2x", rechtsonder het aantal):
-- goud = op peil, oranje = te weinig. "0" = alles naar de bank.
function ns.StockBadge(b, g)
	if b.isLootBar then return end -- ook na Shift + muiswiel alleen het Blizzard-aantal
	local n = g and ns.Stock()[g.itemID]
	if n == nil then
		if b.stockText then b.stockText:Hide() end
		return
	end
	if not b.stockText then
		b.stockText = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
		b.stockText:SetPoint("TOPRIGHT", b, "TOPRIGHT", -2, -2)
	end
	b.stockText:SetText(tostring(n))
	b.stockText:SetTextColor(ns.StockColor(n, Have(g.itemID)))
	b.stockText:Show()
end

local GOLD, GREY = "|cffffd100", "|cffaaaaaa"

-- Tooltipregels (Data.lua, tooltip van een CFB-vakje). Kort: "CFB: Stash: 40. Hold Shift for more."
-- (of "CFB: Shift: auto-restock"). Shift ingedrukt: "CarefreeBag: Auto-restock & stash: 40 (now 36)." + uitleg (#31).
-- Alleen bij stapelbare items of als er al iets is ingesteld: daar is het voor.
function ns.StockLine(tt, g)
	if not (tt and g and g.itemID) then return end
	local n = ns.Stock()[g.itemID]
	if n == nil and not (g.rep and (g.rep.maxStack or 1) > 1) then return end
	local name = GOLD .. T("Auto-restock & stash") .. "|r"
	local brand, full = ns.TipBrand()
	if full then
		local now = n == nil and "" or ": " .. (n == 0 and T("0, all go to the bank.") or T("%d (now %d)."):format(n, Have(g.itemID)))
		tt:AddLine(brand .. name .. now, 1, 1, 1, true)
		tt:AddLine(T("Scroll the mouse wheel to set how many you always carry."), 1, 1, 1, true)
		tt:AddLine("• " .. T("Vendor: buys up to that number, if the vendor sells it."), 1, 1, 1, true)
		tt:AddLine("• " .. T("Bank: fills up to it, the rest goes to the bank."), 1, 1, 1, true)
		tt:AddLine("• " .. T("Auction House: shows a list of what you are low on."), 1, 1, 1, true)
		tt:AddLine("• " .. T("0 = everything goes to the bank."), 1, 1, 1, true)
		if n == nil then
			tt:AddLine(GREY .. T("Not set for this item.") .. "|r", 1, 1, 1, true)
		end
		return
	end
	if n == nil then
		tt:AddLine(brand .. GREY .. T("Shift: auto-restock") .. "|r", 1, 1, 1, true)
	else
		tt:AddLine(brand .. T("Stash: %d."):format(n) .. " " .. GREY .. T("Hold Shift for more.") .. "|r", 1, 1, 1, true)
	end
end

-- Shift indrukken of loslaten met de muis op een CFB-vakje: tooltip opnieuw opbouwen.
local function RefreshTip()
	local owner = GameTooltip and GameTooltip.GetOwner and GameTooltip:GetOwner()
	if owner and owner.isCarefreeItem and GameTooltip:IsShown() then
		local enter = owner:GetScript("OnEnter")
		if enter then pcall(enter, owner) end
	end
end

local lastHave = {} -- voor "Running low": wat je had bij de vorige keer kijken

-- Eén stap omhoog of omlaag voor een item (tas en AH-lijstje). Geeft het nieuwe aantal (nil = uit).
function ns.StockStep(id, up, quiet) -- quiet: wie roept, logt zelf (AH-lijstje)
	local s = ns.Stock()
	local was = s[id] or 0
	local n = Next(s[id], up)
	s[id] = n
	if was == 0 and (n or 0) > 0 and ns.LowListNew then ns.LowListNew(id) end -- AuctionList.lua
	if not quiet then Log("keep in bags " .. tostring(id) .. " = " .. tostring(n)) end
	lastHave[id] = Have(id) -- het instellen zelf geeft geen "Running low"
	if ns.LowListRefresh then ns.LowListRefresh() end
	return n
end

-- Shift + muiswiel op een vakje (BagWindow.lua, scrollgebied).
function ns.StockWheel(b, delta)
	local g = b and b.group
	if not g then return end
	ns.StockStep(g.itemID, (delta or 0) > 0)
	ns.StockBadge(b, g)
	-- tooltip meteen bijwerken (zelfde knop, opnieuw opbouwen)
	if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(b) then
		local enter = b:GetScript("OnEnter")
		if enter then pcall(enter, b) end
	end
end

---------------------------------------------------------------------------
-- Vendor: bijkopen tot N
---------------------------------------------------------------------------

local function MerchantID(i)
	if GetMerchantItemID then
		local ok, id = pcall(GetMerchantItemID, i)
		if ok and id then return id end
	end
	local link = GetMerchantItemLink and GetMerchantItemLink(i)
	return link and tonumber(link:match("item:(%d+)"))
end

-- prijs (per aankoop), aantal per aankoop, beschikbaar (-1 = onbeperkt), te koop, andere munt nodig
local function MerchantInfo(i)
	if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
		local ok, t = pcall(C_MerchantFrame.GetItemInfo, i)
		if ok and type(t) == "table" then return t.price, t.stackCount, t.numAvailable, t.isPurchasable, t.hasExtendedCost end
	end
	if GetMerchantItemInfo then
		local _, _, price, qty, avail, purchasable, _, ext = GetMerchantItemInfo(i)
		return price, qty, avail, purchasable, ext
	end
end

-- Onthouden wat vendors onbeperkt voor goud verkopen (account-breed): eigen groep in het AH-lijstje (AuctionList.lua).
local function LearnVendor()
	if not (MerchantFrame and MerchantFrame:IsShown()) then return end
	ns.DB.vendorItems = ns.DB.vendorItems or {}
	local known, new = ns.DB.vendorItems, 0
	for i = 1, (GetMerchantNumItems and GetMerchantNumItems() or 0) do
		local id = MerchantID(i)
		local _, _, avail, _, ext = MerchantInfo(i)
		if id and avail == -1 and not ext and not known[id] then known[id] = true; new = new + 1 end
	end
	if new > 0 then Log(("vendor: %d new item(s) remembered, own group in the AH list"):format(new)) end
end

local lastBuy = -10
local function BuyUp()
	if not ns.DB.enabled or not (MerchantFrame and MerchantFrame:IsShown()) then return end
	local stock = ns.Stock()
	if not next(stock) then return end
	if GetTime() - lastBuy < 3 then return end -- MERCHANT_SHOW kan dubbel komen: niet twee keer kopen
	lastBuy = GetTime()
	local have = Counts()
	local money = GetMoney and GetMoney() or 0
	for i = 1, (GetMerchantNumItems and GetMerchantNumItems() or 0) do
		local id = MerchantID(i)
		local want = id and stock[id]
		if want and want > 0 then
			local need = math.min(want - (have[id] or 0), MAX_BUY)
			local price, pack, avail, purchasable, ext = MerchantInfo(i)
			pack = (pack and pack > 0) and pack or 1
			price = price or 0
			if need > 0 and purchasable ~= false and not ext then
				-- nooit meer dan je getal: verkoopt de vendor per 5 en mis je er 1, dan niets kopen
				-- (Johan, 2026-11-27: 19 van 20 werd 24)
				local packs = math.floor(need / pack)
				if avail and avail >= 0 then packs = math.min(packs, avail) end -- -1 = onbeperkt
				if price > 0 then packs = math.min(packs, math.floor(money / price)) end
				if packs > 0 then
					if pack == 1 then
						-- per aankoop hooguit één volle stapel
						local max = (GetMerchantItemMaxStack and GetMerchantItemMaxStack(i)) or 20
						local left = packs
						while left > 0 do
							local k = math.min(left, math.max(1, max))
							BuyMerchantItem(i, k)
							left = left - k
						end
					else
						for _ = 1, packs do BuyMerchantItem(i) end
					end
					money = money - packs * price
					Print(T("Bought %s x%d for %s (you keep %d)."):format(ItemName(id), packs * pack, Money(packs * price), want))
					Log(("keep: bought %s x%d for %d copper"):format(tostring(id), packs * pack, packs * price))
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Bank: aanvullen tot N, en alles boven N naar de bank
---------------------------------------------------------------------------

-- Gewone tas (geen beroeps- of reagent-tas) met plek voor dit item: eerst een stapel met ruimte.
local function BagSpot(id, items, free)
	local okI, max = pcall(function() return select(8, C_Item.GetItemInfo(id)) end)
	max = okI and max or 1
	for _, e in ipairs(items) do
		if e.itemID == id and not e.key and not e.info.isLocked and (e.count or 1) < max then return e.bag, e.slot end
	end
	for _, f in ipairs(free) do
		if not f.reagent then
			local family = 0
			if f.bag ~= 0 then
				local okF, _, fam = pcall(C_Container.GetContainerNumFreeSlots, f.bag)
				family = okF and fam or 0
			end
			if family == 0 then return f.bag, f.slot end
		end
	end
end

-- Stapels van dit item in de bank.
local function BankStacks(id)
	local list = {}
	for _, bag in ipairs(ns.BankBags()) do
		for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.itemID == id then list[#list + 1] = { bag = bag, slot = slot, count = info.stackCount or 1, locked = info.isLocked } end
		end
	end
	return list
end

local job -- { steps, before = { [id] = aantal in de tassen bij de start }, tb = { [id] = true }, full = { [id] = true } }

-- Bezig met verplaatsen bij de bank? Dan wacht het wisselen van tassen (BagSwap.lua).
function ns.StockBusy() return job ~= nil end

-- Waarom To Bank niets deed: alleen loggen als de reden verandert (geen spam).
local lastWhy
local function Why(msg)
	if msg == lastWhy then return end
	lastWhy = msg
	Log("to bank: " .. msg)
end

-- Hoeveel van elk item wil je in je tassen houden? "Keep N" (ch.stock), plus de vaste groep
-- To Bank (#32): die items 0, tenzij je er zelf een "Keep N" voor hebt (dan houd je N).
-- Per ID de kleinste toegestane stapel uit deze scan. Een ander exemplaar kan bij BoE horen.
local approved, asked, pending = {}, {}, false
local function Wants(items)
	local w, tb = {}, {}
	for id, n in pairs(ns.Stock()) do w[id] = n end
	for _, e in ipairs(items) do
		if not e.key and (w[e.itemID] == nil or tb[e.itemID]) then
			local key = ns.SectionOf(e)
			local mode = ns.BankMode(key)
			if (mode == "auto" or (mode == "ask" and approved[key] and approved[key][e.itemID])) and not ns.SetProtected(e, "AutoBank") then
				local src = tb[e.itemID]
				if not src or e.count < src.count then w[e.itemID], tb[e.itemID] = 0, e end
			end
		end
	end
	return w, tb
end

local function Finish()
	if not job then return end
	local toBank, fromBank, full = {}, {}, {}
	local now = Counts()
	local tbItems, tbKinds = 0, 0
	for id, before in pairs(job.before) do
		local d = (now[id] or 0) - before
		if d < 0 then toBank[#toBank + 1] = ItemName(id) .. " x" .. -d end
		if d > 0 then fromBank[#fromBank + 1] = ItemName(id) .. " x" .. d end
		if d < 0 and job.tb[id] then tbItems, tbKinds = tbItems - d, tbKinds + 1 end
	end
	for id in pairs(job.full) do
		if (now[id] or 0) > 0 then full[#full + 1] = ItemName(id) end
	end
	table.sort(full)
	if #toBank > 0 then Print(T("To the bank: %s."):format(table.concat(toBank, ", "))) end
	if #fromBank > 0 then Print(T("From the bank: %s."):format(table.concat(fromBank, ", "))) end
	if #full > 0 then Print(T("Bank full, still in your bags: %s."):format(table.concat(full, ", "))) end
	if #toBank + #fromBank > 0 then Log("keep: bank done in " .. job.steps .. " step(s)") end
	if job.steps > MAX_BANK_STEPS then Log("keep: stopped after " .. MAX_BANK_STEPS .. " steps" .. (job.wait and (", waiting for " .. job.wait) or "")) end
	if tbKinds > 0 then
		Log(("to bank: moved %d item(s), %d kind(s)"):format(tbItems, tbKinds))
		if ns.StatsCount then ns.StatsCount("tm") end -- gebruiksstatistieken (Stats.lua)
	end
	if #full > 0 then Why("bank full, left in bags: " .. #full .. " kind(s)") elseif tbKinds > 0 then Why("ok") end
	job = nil
end

-- Eén verplaatsing per stap; daarna even wachten tot WoW klaar is.
local function BankStep()
	if not job then return end
	job.steps = job.steps + 1
	if not ns.bankOpen or job.steps > MAX_BANK_STEPS or not ns.DB.enabled then Finish(); return end
	local again = function() C_Timer.After(0.3, BankStep) end
	job.wait = nil -- waar deze stap op wacht (voor de log als we moeten stoppen)
	if CursorHasItem() then job.wait = "item on the cursor"; again(); return end
	local items, free = Scan()
	local have = {}
	for _, e in ipairs(items) do
		if e.info.isLocked then job.wait = "locked item " .. tostring(e.itemID); again(); return end -- WoW is nog bezig
		if not e.key then have[e.itemID] = (have[e.itemID] or 0) + (e.count or 1) end
	end
	local wants, tb = Wants(items)
	for id, want in pairs(wants) do
		local n = have[id] or 0
		if n > want and not job.full[id] then
			-- te veel: de kleinste stapel eerst naar de bank (past hij niet helemaal, dan splitsen)
			local surplus, src = n - want, tb[id]
			if not src then -- Keep N geldt voor het hele item-ID.
				for _, e in ipairs(items) do
					if e.itemID == id and not e.key and not ns.SetProtected(e, "AutoBank") and (not src or e.count < src.count) then src = e end
				end
			end
			local spot = src and ns.BankSpot(id)
			if not spot and src then
				-- bankstapel nog op slot (net iets op gelegd)? Even wachten, dat is geen "vol"
				for _, s in ipairs(BankStacks(id)) do if s.locked then job.wait = "locked bank stack " .. id; again(); return end end
				job.full[id] = true -- bank vol: niet blijven proberen
			end
			if spot then
				if job.before[id] == nil then job.before[id] = n end
				if tb[id] then job.tb[id] = true end
				if src.count <= surplus then C_Container.PickupContainerItem(src.bag, src.slot)
				else C_Container.SplitContainerItem(src.bag, src.slot, surplus) end
				C_Container.PickupContainerItem(spot.bag, spot.slot)
				-- bankstapel vol geraakt: de rest terug in hetzelfde vakje
				if CursorHasItem() then C_Container.PickupContainerItem(src.bag, src.slot) end
				again()
				return
			end
		elseif want > 0 and n < want then
			-- te weinig: uit de grootste bankstapel (meer dan nodig = splitsen)
			local need, src = want - n, nil
			for _, s in ipairs(BankStacks(id)) do
				if s.locked then job.wait = "locked bank stack " .. id; again(); return end
				if not src or s.count > src.count then src = s end
			end
			local bag, slot = BagSpot(id, items, free)
			if src and bag then
				if job.before[id] == nil then job.before[id] = n end
				if src.count <= need then C_Container.PickupContainerItem(src.bag, src.slot)
				else C_Container.SplitContainerItem(src.bag, src.slot, need) end
				C_Container.PickupContainerItem(bag, slot)
				if CursorHasItem() then C_Container.PickupContainerItem(src.bag, src.slot) end
				again()
				return
			end
		end
	end
	Finish()
end

local waits = 0
local BankStart
local function AskTransfer(items)
	for _, e in ipairs(items) do
		local key = ns.SectionOf(e)
		if not e.key and not asked[key] and ns.Stock()[e.itemID] == nil and ns.BankMode(key) == "ask" and not ns.SetProtected(e) then
			local visit, ids = asked, {}
			for _, item in ipairs(items) do
				if not item.key and ns.SectionOf(item) == key and ns.Stock()[item.itemID] == nil then ids[item.itemID] = true end
			end
			asked[key], pending = true, true
			local function resume(yes)
				if visit ~= asked or not ns.bankOpen then return end
				pending = false
				if yes then approved[key] = ids end
				C_Timer.After(0.1, BankStart)
			end
			StaticPopupDialogs["CAREFREEBAG_TRANSFER"] = {
				text = T("Move %s to the bank?"), button1 = YES, button2 = NO,
				timeout = 0, hideOnEscape = true, whileDead = true,
				OnAccept = function() resume(true) end, OnCancel = function() resume(false) end,
			}
			StaticPopup_Show("CAREFREEBAG_TRANSFER", key == "toBank" and T("To Bank") or ns.CatByKey(key).name)
			return true
		end
	end
end

ns.OnEvent("BANKFRAME_CLOSED", "transfer", function()
	approved, asked, pending = {}, {}, false
	StaticPopup_Hide("CAREFREEBAG_TRANSFER")
end)

BankStart = function()
	if job or pending or not ns.bankOpen or not ns.DB.enabled then return end
	local items = Scan()
	if AskTransfer(items) then return end
	local w = Wants(items)
	if not next(w) then
		-- To Bank: waarom er niets gebeurt (alleen bij verandering in de log)
		if not ns.On("toBank") then Why("group is off")
		elseif not ns.BankAuto() then Why("moving is off")
		else Why("nothing in the group") end
		return
	end
	-- Niet tegelijk met tassen wisselen of verkopen: even wachten (hooguit 10 keer).
	local busy = (InCombatLockdown and InCombatLockdown() and "in combat")
		or (ns.BagSwapBusy and ns.BagSwapBusy() and "bag swap")
		or (ns.SellBusy and ns.SellBusy() and "selling")
	if busy then
		Why("waiting: " .. busy)
		waits = waits + 1
		if waits <= 10 then C_Timer.After(1, function() ns.Try("keep bank", BankStart) end)
		else Why("gave up: " .. busy) end
		return
	end
	waits = 0
	job = { steps = 0, before = {}, tb = {}, full = {} }
	BankStep()
end

-- Na het slepen naar To Bank bij open bank (BagWindow.lua): meteen wegzetten.
function ns.BankMoveSoon(why)
	Log("to bank: start (" .. tostring(why) .. ")")
	C_Timer.After(0.3, function() ns.Try("keep bank", BankStart) end)
end

---------------------------------------------------------------------------
-- Te weinig in je tassen (het lijstje bij het AH: AuctionList.lua)
---------------------------------------------------------------------------

-- Zak je onder N (en had je eerst genoeg)? Eén regel in de chat. Niet bij vendor of bank (daar vult CFB zelf aan).
local function CheckLow()
	local have = Counts()
	local busy = ns.bankOpen or (MerchantFrame and MerchantFrame:IsShown())
	for id, want in pairs(ns.Stock()) do
		local n, before = have[id] or 0, lastHave[id]
		if want > 0 and not busy and before and before >= want and n < want then
			Print(T("Running low: %s %d/%d."):format(ItemName(id), n, want))
		end
		lastHave[id] = n
	end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

ns.OnEvent("MERCHANT_SHOW", "keep", function()
	C_Timer.After(0.3, function() ns.Try("vendor items", LearnVendor); ns.Try("keep buy", BuyUp) end)
end)
ns.OnEvent("BANKFRAME_OPENED", "keep", function() waits = 0; C_Timer.After(0.5, function() ns.Try("keep bank", BankStart) end) end)
ns.OnEvent("BAG_UPDATE_DELAYED", "keep", function() if next(ns.Stock()) then CheckLow() end end)
ns.OnEvent("MODIFIER_STATE_CHANGED", "keep", function(_, key)
	if type(key) == "string" and key:find("SHIFT") then RefreshTip() end
end)
