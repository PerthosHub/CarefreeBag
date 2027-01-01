-- CarefreeBag: MiniBag.lua
-- "Recent loot": een klein venster met de laatste items die erbij kwamen (loot, quest, kopen,
-- post, trade, bank). Eén vakje per item; komt er meer van bij, dan gaat het weer naar voren.
-- Verkocht of opgebruikt = grijs "spookje" met icoontje (rechtsklik bij de vendor = terugkopen);
-- naar de bank, post, handel of aangetrokken = vakje valt weg. Open/dicht via het icoontje in de grote
-- tas en het kruisje; B en de rugzakknop blijven alleen de grote tas openen (Johan, 2026-12-08).
-- De vakjes zijn WoW's eigen tasvak-knoppen (zoals in BagWindow.lua): rechtsklik, slepen en
-- vernietigen werken zoals in Blizzards tas.
-- Gedeelde namen staan in de addon-tabel `ns` (zie CLAUDE.md).
local ADDON, ns = ...
-- uit eerdere bestanden:
local CharEntry, Log, Scan, T = ns.CharEntry, ns.Log, ns.Scan, ns.T
local HideNewLook = ns.HideNewLook -- WoW's "nieuw"-rand: in de mini bag is alles nieuw

local MAX = 10            -- meer vakjes kan niet (optie 3-10)
local PAD, TOP = 10, 24   -- rand en titelbalk
local mini                -- het venster (nil tot het gebouwd is)
-- Twee onafhankelijke weergaven delen geschiedenis, itemgedrag en één scan.
local function NewView(prefix)
	return { prefix = prefix, buttons = {}, tiles = {}, parents = {}, ghosts = {} }
end
local window, bar = NewView("CarefreeBagMini"), NewView("CarefreeBagBarItem")
local slotTiles = window.tiles
local lastCounts          -- [itemID] = aantal bij de vorige keer kijken; nil = nog geen basis
local lastShape           -- welke tassen met hoeveel vakjes (bij verandering: nieuwe basis)
local madeInCombat = {}   -- vakjes die toch in een gevecht gemaakt zijn (voor de "blocked"-regel)

-- Instelling: aantal vakjes (account-breed), 3 tot 10.
function ns.MiniSlots()
	local n = tonumber(ns.DB and ns.DB.miniSlots) or 5
	return math.max(3, math.min(MAX, math.floor(n)))
end

local function Recent()
	local ch = CharEntry()
	if not ch then return nil, nil end
	ch.miniRecent = ch.miniRecent or {}
	return ch.miniRecent, ch
end

-- "Spookjes" (Johan, 2026-12-10): verkocht of opgebruikt = vakje blijft staan, grijs met een
-- icoontje erover, tot nieuwe loot het eruit duwt. [itemID] = { k = "sold"/"used", n = aantal }.
-- Naar de bank, post, handel, AH of aantrekken = gewoon weg (zoals vroeger).
local function Gone()
	local ch = CharEntry()
	if not ch then return {} end
	ch.miniGone = ch.miniGone or {}
	return ch.miniGone
end

local function FrameShown(name)
	local f = _G[name]
	return f and f.IsShown and f:IsShown() or false
end

---------------------------------------------------------------------------
-- Bijhouden wat erbij komt (ook als het venster dicht is)
---------------------------------------------------------------------------

local function CountAll()
	local counts, n, bagOf, slotOf = {}, 0, {}, {}
	local bags = {}
	for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do bags[#bags + 1] = bag end
	local keyBag = ns.KeyringBag and ns.KeyringBag()
	if keyBag then bags[#bags + 1] = keyBag end
	local shape = {}
	for _, bag in ipairs(bags) do
		local okN, slots = pcall(C_Container.GetContainerNumSlots, bag)
		shape[#shape + 1] = bag .. ":" .. tostring(okN and slots or 0)
		for slot = 1, (okN and slots or 0) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.itemID then
				bagOf[info.itemID], slotOf[info.itemID] = bag, slot
				counts[info.itemID] = (counts[info.itemID] or 0) + (info.stackCount or 1)
				n = n + 1
			end
		end
	end
	return counts, n, table.concat(shape, " "), bagOf, slotOf
end

-- Item aan de muis (bijv. een gesplitste stapel): telt nog als in je tassen.
local function CursorID()
	if not GetCursorInfo then return nil end
	local ok, kind, id = pcall(GetCursorInfo)
	if ok and kind == "item" then return id end
end

-- Uitrusting wisselen: het oude stuk komt in je tas, maar is geen loot (Johan, 2026-12-08).
-- Bij PLAYER_EQUIPMENT_CHANGED onthouden we wat er uit ging; telt dat item kort daarna mee,
-- dan niet vooraan zetten. Kwam BAG_UPDATE_DELAYED toch eerst? Dan haalt GearSwap het weer weg.
local equipped = {}       -- [inventaris-vak] = itemID (wat je aan had)
local fromGear = {}       -- [itemID] = tot wanneer (GetTime) het niet als loot telt
local addedAt = {}        -- [itemID] = GetTime() toen het vooraan kwam
local FADE_AFTER, FADE_TIME, RETURN_TIME = 180, 30, 3
local MIN_ALPHA = 0.20
local loginTime, savedAges = GetTime(), {}

-- Bewaar alleen gespeelde seconden. addedAt blijft voorbehouden aan echte
-- aanwinsten in deze sessie, ook voor de controle op uitrusting wisselen.
local function LootAge(id, now)
	if addedAt[id] then return now - addedAt[id] end
	return (savedAges[id] or (FADE_AFTER + FADE_TIME)) + (now - loginTime)
end

ns.OnEvent("PLAYER_LOGOUT", "recent loot", function()
	local list, ch = Recent()
	if not ch then return end
	local now, ages = GetTime(), {}
	for _, id in ipairs(list) do
		local age = LootAge(id, now)
		if age < FADE_AFTER + FADE_TIME and not Gone()[id] then ages[id] = age end
	end
	ch.miniLootAges = ages
end)
local GEAR_SLOTS = 19     -- 1-19 = uitrusting (tassen 20+ regelt de "bags changed"-basis)

local function InvID(slot)
	if not GetInventoryItemID then return nil end
	local ok, id = pcall(GetInventoryItemID, "player", slot)
	return ok and id or nil
end

local function SnapGear()
	for slot = 1, GEAR_SLOTS do equipped[slot] = InvID(slot) end
end

-- Weggooien en aantrekken in de log (Johan, 2026-12-13: een blauw item verdween 13 seconden na
-- de loot, zonder vendor of bank, en geen log zei hoe). Alleen loggen, niets tegenhouden.
local askedDestroy        -- { name, t }: WoW vroeg "Destroy ...?" (DELETE_ITEM_CONFIRM)
local destroyedName
local lastDestroy = -10     -- GetTime() van het laatste vernietigde item
local gearOn, gearOff = {}, {} -- wisselingen van dit moment, één logregel (een set = 12+ vakken)

-- Wie DeleteCursorItem aanriep: de eerste addon in de stack (niet deze hook of ns.Try), anders WoW
-- zelf. "Blizzard_StaticPopup" = WoW's eigen vraag "Destroy ...?".
local function Caller()
	if not debugstack then return "?" end
	local ok, stack = pcall(debugstack, 2)
	if not ok or type(stack) ~= "string" then return "?" end
	-- Per regel alleen de addon-map (bestanden kunnen in submappen staan of afgekapt zijn: "...").
	for line in stack:gmatch("[^\n]+") do
		local addon = line:match("AddOns[\\/]([^\\/%]\"]+)[\\/]")
		local own = line:find(ADDON .. "[\\/]MiniBag") or line:find(ADDON .. "[\\/]Core")
		if addon and not own then
			local file = line:match("AddOns[\\/][^\\/]+[\\/]([^\\/%]\":]-)%.lua")
			return addon .. (file and ("/" .. file) or "")
		end
	end
	return "game"
end

local function OnDestroy()
	local now = GetTime()
	local asked = askedDestroy and now - askedDestroy.t < 15 and askedDestroy.name or nil
	askedDestroy = nil
	lastDestroy, destroyedName = now, asked
	Log("destroyed: " .. (asked and ("[" .. tostring(asked) .. "] after WoW's question") or "item on the cursor, no question from WoW")
		.. " (by " .. Caller() .. ")")
end

local function GearLog()
	if #gearOn == 0 and #gearOff == 0 then return end
	Log("gear: on " .. (#gearOn > 0 and table.concat(gearOn, ",") or "-") .. " | off " .. (#gearOff > 0 and table.concat(gearOff, ",") or "-"))
	gearOn, gearOff = {}, {}
end

-- Naam van een item (voor tooltip-reserve en log); nil als WoW hem nog niet kent.
local function ItemName(id)
	local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if not get then return nil end
	local ok, name = pcall(get, id)
	return ok and name or nil
end

-- Bewaar alleen voor recente items aanwijzingen die na verdwijnen niet meer leesbaar zijn.
local hints, turnedIn, pendingQuest = {}, {}, {}
local function Duration(bag, slot)
	if not (C_TooltipInfo and C_TooltipInfo.GetBagItem) then return end
	local data = C_TooltipInfo.GetBagItem(bag, slot)
	for _, line in ipairs(data and data.lines or {}) do
		-- Alleen een afzonderlijke duurregel, nooit cooldowns of de handelstermijn.
		local text = (line.leftText or ""):match("^Duration:%s*(.+)")
		if text then
			local hours = tonumber(text:match("(%d+)%s*hr"))
			local minutes = tonumber(text:match("(%d+)%s*min"))
			local seconds = tonumber(text:match("(%d+)%s*sec"))
			if not text:find("day") and (minutes or seconds) then
				return GetTime() + (hours or 0)*3600 + (minutes or 0)*60 + (seconds or 0), seconds and 3 or 60
			end
		end
	end
end

local function Remember(id, bag, slot)
	if not slot then return end
	local hint = hints[id] or {}
	hints[id] = hint
	if not hint.quest and C_Container.GetContainerItemQuestInfo then
		local ok, q = pcall(C_Container.GetContainerItemQuestInfo, bag, slot)
		if ok and q then
			hint.quest = q.questID ~= 0 and q.questID or nil
			if not hint.quest and q.isQuestItem and ns.QuestState then
				local found, state = pcall(ns.QuestState, bag, slot, id, nil, true)
				if found and state and state.quest then hint.quest = state.quest.questID end
			end
		end
	end
	if not hint.checked then
		local ok, deadline, precision = pcall(Duration, bag, slot)
		if ok then hint.checked, hint.deadline, hint.precision = true, deadline, precision end
	end
end

-- Alleen de bijbehorende quest of een bevestigde verwijdering een specifieke reden geven.
local function GoneWhy(id)
	for slot = 1, GEAR_SLOTS do
		if InvID(slot) == id then return nil, "equipped" end
	end
	if GetTime() - lastDestroy < 3 and destroyedName and destroyedName == ItemName(id) then return "destroyed" end
	local hint = hints[id]
	if hint and hint.quest and turnedIn[hint.quest] and turnedIn[hint.quest] >= GetTime() then return "quest" end
	for _, name in ipairs({ "BankFrame", "MailFrame", "AuctionFrame", "AuctionHouseFrame", "GuildBankFrame" }) do
		if FrameShown(name) then return nil, name .. " open" end
	end
	if ns.bankOpen then return nil, "bank open" end
	if ns.mail and ns.mail.busy then return nil, "mail busy" end
	if FrameShown("TradeFrame") then return "traded" end
	if hint and hint.deadline and GetTime() >= hint.deadline - 2 and GetTime() <= hint.deadline + hint.precision then return "expired" end
	if FrameShown("MerchantFrame") then return "sold" end
	return "used"
end

-- Nieuw item vooraan; hetzelfde item maar één keer in de lijst. Weer echt = geen spookje meer.
local function PutFront(list, id)
	local gone = Gone()
	gone[id] = nil
	for i = #list, 1, -1 do if list[i] == id then table.remove(list, i) end end
	table.insert(list, 1, id)
	while #list > MAX do
		local old = table.remove(list)
		gone[old] = nil
	end
end

local function Track()
	if not ns.DB then return end
	local list = Recent()
	if not list then return end
	local counts, n, shape, bagOf, slotOf = CountAll()
	local before = lastCounts -- nil = eerste keer kijken: dan weten we niet waarom iets weg is
	local onCursor = CursorID()
	-- Gesplitst of opgepakt: de stapel is even kleiner, maar niet weg. Basis niet verlagen,
	-- anders lijkt het neerleggen straks nieuwe loot.
	if onCursor and lastCounts and (counts[onCursor] or 0) < (lastCounts[onCursor] or 0) then
		counts[onCursor] = lastCounts[onCursor]
	end
	if not lastCounts then
		-- Eerste keer kijken (inloggen): dat is de basis, niets is "nieuw". Nog niets in de tassen
		-- (WoW heeft ze nog niet geladen)? Dan wachten op de volgende keer.
		if n == 0 then return end
		lastCounts, lastShape = counts, shape
	elseif n == 0 and next(lastCounts) then
		-- Laadscherm: tassen even leeg. Niets doen, anders lijkt straks alles nieuw.
		return
	elseif shape ~= lastShape then
		-- Andere tassen (tas om, of een tas/sleutelring die later laadt): nieuwe basis,
		-- anders lijkt alles in die tas nieuw. Omhangen voegt zelf geen items toe.
		Log("recent loot: bags changed (" .. tostring(lastShape) .. " -> " .. shape .. "), nothing marked new")
		lastCounts, lastShape = counts, shape
	else
		local new = {}
		for id, c in pairs(counts) do
			if c > (lastCounts[id] or 0) then new[#new + 1] = id end
		end
		table.sort(new) -- vaste volgorde als er meer tegelijk binnenkomt
		local now = GetTime()
		local gear = {} -- een set wisselen = 12+ items tegelijk: één logregel (log 11-12)
		for _, id in ipairs(new) do
			if fromGear[id] and fromGear[id] >= now then
				fromGear[id] = nil
				gear[#gear + 1] = id
			else
				PutFront(list, id)
				hints[id] = nil
				addedAt[id] = now
			end
		end
		if #gear > 0 then
			Log("recent loot: " .. #gear .. " item(s) came from your gear, not marked new (" .. table.concat(gear, ",") .. ")")
		end
		lastCounts = counts
	end
	-- Helemaal op: verkocht of opgebruikt = spookje; bank/post/handel/aantrekken = weg (de rest schuift op).
	local gone = Gone()
	local inList = {}
	for i = #list, 1, -1 do
		local id = list[i]
		if counts[id] then
			Remember(id, bagOf[id], slotOf[id])
			if gone[id] then gone[id] = nil; Log("recent loot: " .. id .. " is back in your bags, no longer a ghost") end
			inList[id] = true
		elseif gone[id] then
			inList[id] = true
		else
			local why, where
			if before then why, where = GoneWhy(id) else where = "gone before login" end
			if why then
				local name = ItemName(id)
				gone[id] = { k = why, n = before[id] or 1, name = name }
				inList[id] = true
				if why == "used" and hints[id] and hints[id].quest then
					pendingQuest[id] = { quest = hints[id].quest, untilTime = GetTime() + 3 }
				end
				local what = why == "used" and "used up" or why
				Log("recent loot: " .. id .. " " .. (name and ("[" .. name .. "] ") or "") .. what
					.. " (x" .. gone[id].n .. "), shown greyed out")
			else
				table.remove(list, i)
				Log("recent loot: " .. id .. " left your bags (" .. tostring(where) .. "), slot removed")
			end
		end
	end
	for id, p in pairs(pendingQuest) do
		if not gone[id] or p.untilTime < GetTime() then pendingQuest[id] = nil end
	end
	for id in pairs(hints) do if not inList[id] or gone[id] then hints[id] = nil end end
	for id in pairs(addedAt) do if not inList[id] then addedAt[id] = nil end end
	for id in pairs(gone) do if not inList[id] then gone[id] = nil end end
	ns.MiniRefresh()
end
ns.MiniTrack = Track -- (tests)

local function GearSwap(slot)
	slot = tonumber(slot)
	if not slot or slot < 1 or slot > GEAR_SLOTS then return end
	local old, new = equipped[slot], InvID(slot)
	equipped[slot] = new
	if old == new then return end
	if #gearOn == 0 and #gearOff == 0 then C_Timer.After(0.5, GearLog) end
	if new then gearOn[#gearOn + 1] = new .. (ItemName(new) and (" [" .. ItemName(new) .. "]") or "") end
	if old then gearOff[#gearOff + 1] = tostring(old) end
	if not old then return end
	local now = GetTime()
	fromGear[old] = now + 3
	-- Al vooraan gezet (tas-event kwam eerst)? Weer weghalen.
	local list = Recent()
	if list and addedAt[old] and now - addedAt[old] <= 2 then
		for i = #list, 1, -1 do if list[i] == old then table.remove(list, i) end end
		addedAt[old], fromGear[old] = nil, nil
		Log("recent loot: " .. old .. " came from your gear, removed again")
		ns.MiniRefresh()
	end
end
ns.MiniGearSwap = GearSwap -- (tests)

---------------------------------------------------------------------------
-- Vakjes
---------------------------------------------------------------------------

-- Per tas een onzichtbaar ouder-frame met SetID(tas): WoW's knop leest de tas zelf
-- (nooit b:SetBagID(), zie BagWindow.lua BagParent).
local function BagParent(view, bag)
	local bagParents, mini = view.parents, view.frame
	local p = bagParents[bag]
	if not p then
		p = CreateFrame("Frame", nil, mini)
		p:SetAllPoints(mini)
		p:SetID(bag)
		bagParents[bag] = p
	end
	return p
end

local function SmallCount(label)
	if not label or type(label) == "function" then return end
	local font = label:GetFont()
	if font then label:SetFont(font, 9, "OUTLINE") end
end

local function NewButton(view, i)
	local b = CreateFrame("ItemButton", view.prefix .. i, view.frame, "ContainerFrameItemButtonTemplate")
	if InCombatLockdown() then
		madeInCombat[b] = true
		ns.Note("buttons", "recent loot button made during combat")
	end
	b:SetSize(ns.TILE, ns.TILE)
	b.isCarefreeItem = true -- zelfde tooltip als in de grote tas (Data.lua)
	b.isMini = true
	if view ~= bar then ns.PrepareQuestClick(b) end
	if view == bar then
		b.isLootBar = true
		-- Alleen de kwaliteitsrand, op maat van het kleine icoon.
		local normal = b:GetNormalTexture()
		if normal then normal:SetAlpha(0) end
		if b.IconBorder and type(b.IconBorder) ~= "function" then
			b.IconBorder:ClearAllPoints()
			b.IconBorder:SetAllPoints(b)
		end
		SmallCount(b.Count or _G[b:GetName() .. "Count"])
		b:EnableMouseWheel(true)
		b:SetScript("OnMouseWheel", function(self, delta)
			if IsShiftKeyDown() and ns.StockWheel and self.group then ns.StockWheel(self, delta) end
		end)
	else
		b.multi = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
		b.multi:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
		b.multi:SetTextColor(0.4, 0.85, 1)
	end
	-- Zelfde rechtsklik als in de grote tas (BagWindow.lua NewItemButton): tas wisselen,
	-- alle stapels bij mail of trade. Geen velden op de knop zetten tijdens de klik (taint).
	b:HookScript("PreClick", function(self, button)
		local g = self.group
		ns.lastClick = { frame = self, combatMade = madeInCombat[self], id = g and g.itemID, bag = g and g.rep and g.rep.bag, slot = g and g.rep and g.rep.slot,
			button = tostring(button), shift = IsShiftKeyDown and IsShiftKeyDown() or false, t = GetTime(), mini = true }
		if button == "LeftButton" and not CursorHasItem() and ns.BankPickup then
			pcall(ns.BankPickup, self.group, self:GetBagID(), self:GetID())
		end
		if button ~= "RightButton" then return end
		Log("recent loot: right-click on " .. tostring(g and g.itemID))
		if ns.StatsCount then ns.StatsCount("mr") end
		if ns.BagRightClick then pcall(ns.BagRightClick, self:GetBagID(), self:GetID()) end
		if ns.MailAttachRest then pcall(ns.MailAttachRest, self.group, self:GetBagID(), self:GetID()) end
		if ns.TradeAddRest then pcall(ns.TradeAddRest, self.group, self:GetBagID(), self:GetID()) end
	end)
	b:HookScript("OnDragStart", function(self)
		Log("recent loot: dragged " .. tostring(self.group and self.group.itemID))
		if ns.BankPickup then pcall(ns.BankPickup, self.group, self:GetBagID(), self:GetID()) end
	end)
	b:Hide()
	return b
end

-- Alle vakjes vooraf maken, buiten gevecht (zie WarmButtons in BagWindow.lua: vakjes uit een
-- gevecht gaven "UseContainerItem geblokkeerd").
local function WarmView(view)
	local buttons, mini = view.buttons, view.frame
	if not mini or InCombatLockdown() then return end
	local made = #buttons < MAX
	for i = #buttons + 1, MAX do buttons[i] = NewButton(view, i) end
	for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do BagParent(view, bag) end
	local keyBag = ns.KeyringBag and ns.KeyringBag()
	if keyBag then BagParent(view, keyBag) end
	-- Ingelogd in een gevecht: het venster stond al open zonder vakjes. Nu alsnog vullen.
	if made and mini:IsShown() then ns.MiniRefresh() end
end

local function WarmMini()
	WarmView(window)
	WarmView(bar)
end

-- Alle stapels van één item bij elkaar (zoals de grote tas met "stapels samen").
local function Groups()
	local items = Scan()
	local byID = {}
	for _, e in ipairs(items) do
		local g = byID[e.itemID]
		if not g then
			g = { key = "i" .. e.itemID, slots = {}, count = 0, quality = e.quality, name = e.name, link = e.link,
				itemID = e.itemID, price = e.price, value = 0, ahValue = 0 }
			byID[e.itemID] = g
		end
		g.slots[#g.slots + 1] = e
		g.count = g.count + e.count
		g.value = g.value + (e.price or 0) * e.count
		if not g.rep or e.count > g.rep.count then g.rep = e end
	end
	return byID
end


local function Setup(view, b, g)
	local e = g.rep
	local info = e.info
	b.group = g
	local parent = BagParent(view, e.bag)
	if b:GetParent() ~= parent then b:SetParent(parent) end
	b:SetID(e.slot)
	pcall(ClearItemButtonOverlay, b)
	pcall(b.SetHasItem, b, info.iconFileID)
	SetItemButtonTexture(b, info.iconFileID)
	pcall(SetItemButtonQuality, b, info.quality, info.hyperlink, false, info.isBound)
	SetItemButtonCount(b, g.count)
	ns.SetBadge(b, g)
	b.count = e.count -- splitsen gaat per stapel (zie BagWindow.lua)
	SetItemButtonDesaturated(b, info.isLocked)
	if ns.StockBadge then pcall(ns.StockBadge, b, g) end
	if view ~= bar and ns.QuestMark then pcall(ns.QuestMark, b, g) end
	ns.UpdateQuestClick(b)
	pcall(b.UpdateJunkItem, b, info.quality, info.hasNoValue)
	pcall(b.UpdateCooldown, b, info.iconFileID)
	if b.multi then
		if #g.slots > 1 then b.multi:SetText(#g.slots .. "x"); b.multi:Show() else b.multi:Hide() end
	end
	b:Show()
	return HideNewLook(b)
end

---------------------------------------------------------------------------
-- Spookjes: verkocht of opgebruikt (geen echte tasplek meer, dus een gewone knop)
---------------------------------------------------------------------------

ns.miniGhosts = window.ghosts -- (tests)
local lastHover -- laatst aangewezen spookje (log alleen bij verandering)
local MARK = { sold = "Interface\\Buttons\\UI-GroupLoot-Coin-Up", used = "Interface\\Buttons\\UI-GroupLoot-Pass-Up" }

local function BuybackIndex(id)
	if not (GetNumBuybackItems and GetBuybackItemLink) then return nil end
	local ok, n = pcall(GetNumBuybackItems)
	for i = (ok and n or 0), 1, -1 do -- hoogste nummer = laatst verkocht
		local link = GetBuybackItemLink(i)
		if link and tonumber(link:match("item:(%d+)")) == id then return i end
	end
end

-- Rechtsklik bij de vendor = terugkopen via WoW's eigen Buyback.
local function BuyBack(id)
	if not FrameShown("MerchantFrame") then
		Log("recent loot: buy back " .. id .. ": not at a vendor")
		return
	end
	local i = BuybackIndex(id)
	if not i or not BuybackItem then
		Log("recent loot: buy back " .. id .. ": not in the buyback list")
		if UIErrorsFrame then UIErrorsFrame:AddMessage(T("This item is no longer in the vendor's buyback list."), 1, 0.1, 0.1) end
		return
	end
	Log("recent loot: buy back " .. id .. " (buyback slot " .. i .. ")")
	if ns.StatsCount then ns.StatsCount("mb") end
	BuybackItem(i)
end
ns.MiniBuyBack = BuyBack -- (tests)

local function NewGhost(view, i)
	local mini = view.frame
	local gb = CreateFrame("Button", nil, mini)
	gb:SetSize(ns.TILE, ns.TILE)
	gb.icon = gb:CreateTexture(nil, "ARTWORK")
	gb.icon:SetAllPoints(gb)
	gb.countText = gb:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	if view == bar then SmallCount(gb.countText) end
	gb.countText:SetPoint("BOTTOMRIGHT", gb, "BOTTOMRIGHT", -3, 3)
	-- Klein icoontje linksonder: het item zelf moet herkenbaar blijven (Johan, 2026-12-10).
	gb.mark = gb:CreateTexture(nil, "OVERLAY")
	gb.mark:SetSize(ns.TILE * 0.45, ns.TILE * 0.45)
	gb.mark:SetPoint("BOTTOMLEFT", gb, "BOTTOMLEFT", 1, 1)
	-- Boven het lege vakje (dat heeft een eigen tooltip), anders pakt dat de muis.
	if gb.SetFrameLevel and mini.GetFrameLevel then gb:SetFrameLevel(mini:GetFrameLevel() + 5) end
	if gb.RegisterForClicks then gb:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
	gb:SetScript("OnEnter", function(self)
		if not self.itemID then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		local okTip = pcall(GameTooltip.SetItemByID, GameTooltip, self.itemID)
		if not okTip then GameTooltip:AddLine(self.name or tostring(self.itemID)) end
		GameTooltip:AddLine(" ")
		if self.kind == "sold" then
			GameTooltip:AddLine(T("Sold"), 1, 0.82, 0)
			if FrameShown("MerchantFrame") then GameTooltip:AddLine(T("Right-click: buy back"), 0.4, 0.85, 1) end
		else
			local reason = { quest = T("Turned in for a quest"), destroyed = T("Destroyed"),
				traded = T("Traded"), expired = T("Probably expired") }
			GameTooltip:AddLine(reason[self.kind] or T("No longer in your bags"), 1, 0.82, 0)
		end
		GameTooltip:Show()
		-- Log: per spookje één keer (niet bij elke keer aanwijzen)
		if lastHover ~= self.itemID then
			lastHover = self.itemID
			Log("recent loot: hover ghost " .. self.itemID .. " (" .. tostring(self.kind) .. "), item tooltip " .. (okTip and "ok" or "failed"))
		end
	end)
	gb:SetScript("OnLeave", function() GameTooltip:Hide() end)
	gb:SetScript("OnClick", function(self, button)
		Log("recent loot: " .. tostring(button) .. " on ghost " .. tostring(self.itemID) .. " (" .. tostring(self.kind) .. ")")
		if button == "RightButton" and self.kind == "sold" and self.itemID then BuyBack(self.itemID) end
	end)
	gb:Hide()
	view.ghosts[i] = gb
	return gb
end

local function SetupGhost(gb, id, info)
	gb.itemID, gb.kind = id, info.k
	local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id)) or 134400
	gb.icon:SetTexture(icon)
	gb.name = info.name
	if gb.icon.SetDesaturated then gb.icon:SetDesaturated(true) end
	if gb.icon.SetAlpha then gb.icon:SetAlpha(gb:GetParent() == bar.frame and 1 or 0.75) end
	gb.countText:SetText((info.n or 1) > 1 and tostring(info.n) or "")
	gb.mark:SetTexture(MARK[info.k] or MARK.used)
	gb:Show()
end

local function Place(n)
	local w = 2 * PAD + n * ns.TILE + (n - 1) * ns.GAP
	mini:SetSize(w, TOP + ns.TILE + PAD)
	for i = 1, MAX do
		local x = PAD + (i - 1) * (ns.TILE + ns.GAP)
		local t = slotTiles[i]
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", mini, "TOPLEFT", x, -TOP)
		t:SetShown(i <= n)
	end
end

local function Render(view, n, byID)
	local buttons, slotTiles, ghosts = view.buttons, view.tiles, view.ghosts
	local list = Recent() or {}
	local gone = Gone()
	local ids, used, nGhost = {}, 0, 0
	local hidNew, hidWhat = 0, {}
	local isGhost = {} -- [vakje] = true als daar een spookje staat
	for _, id in ipairs(list) do
		if used >= n then break end
		local g = byID[id]
		if g then
			used = used + 1
			local b = buttons[used]
			if b then
				b:ClearAllPoints()
				b:SetAllPoints(slotTiles[used])
				local was = Setup(view, b, g)
				if #was > 0 then
					hidNew = hidNew + 1
					for _, k in ipairs(was) do hidWhat[k] = true end
				end
				ids[#ids + 1] = tostring(id)
			end
		elseif gone[id] then
			used = used + 1
			nGhost = nGhost + 1
			isGhost[used] = true
			local gb = ghosts[used] or NewGhost(view, used)
			gb:ClearAllPoints()
			gb:SetAllPoints(slotTiles[used])
			if view == bar then
				local markSize = slotTiles[used]:GetWidth() * 0.45
				gb.mark:SetSize(markSize, markSize)
			end
			SetupGhost(gb, id, gone[id])
			ids[#ids + 1] = id .. "(" .. gone[id].k .. ")"
		end
	end
	for i = 1, MAX do
		local b = buttons[i]
		if b and (i > used or isGhost[i]) then b.group = nil; b:Hide() end
		local gb = ghosts[i]
		if gb and not isGhost[i] then gb.itemID = nil; gb:Hide() end
	end
	if used > nGhost and #buttons == 0 then ns.Note("recent loot", "items not shown: buttons not made yet (combat)") end
	-- Alleen loggen als het aantal (gevuld/grijs) verandert, geen regel per loot.
	local shownKey = #ids .. "/" .. nGhost
	if shownKey ~= view.shownN then
		view.shownN = shownKey
		Log("recent loot: " .. #ids .. " of " .. n .. " slots filled" .. (nGhost > 0 and (", " .. nGhost .. " greyed out") or "")
			.. (#ids > 0 and (" (" .. table.concat(ids, ",") .. ")") or ""))
	end
	-- WoW's "nieuw"-effect verborgen: alleen loggen als het aantal verandert (geen regel per verversing).
	if hidNew ~= view.lastHidNew then
		view.lastHidNew = hidNew
		if hidNew > 0 then
			local what = {}
			for k in pairs(hidWhat) do what[#what + 1] = k end
			table.sort(what)
			Log("recent loot: hid new-item glow (" .. table.concat(what, ",") .. ") on " .. hidNew .. " slots")
		end
	end
end

-- Eén muiscontrole voor de hele balk, ook in de ruimte tussen de knoppen.
local function UpdateLootFade(f, elapsed)
	local now = GetTime()
	if elapsed and bar.nextUpdate and now < bar.nextUpdate then return end
	bar.nextUpdate = now + 0.04
	local over = f:IsMouseOver() and true or false
	if over ~= bar.hover then
		bar.hover = over
		f.title:SetShown(over)
		bar.leftAt = not over and now or nil
	end
	local blend = over and 0 or (bar.leftAt and math.min(1, (now - bar.leftAt) / RETURN_TIME) or 1)
	for i = 1, bar.count do
		local b, ghost = bar.buttons[i], bar.ghosts[i]
		if b and b.group then
			local age = LootAge(b.group.itemID, now)
			local fade = math.min(1, math.max(0, (age - FADE_AFTER) / FADE_TIME))
			b:SetAlpha(1 - (1 - MIN_ALPHA) * fade * blend)
		elseif ghost and ghost.itemID then
			ghost:SetAlpha(1 - (1 - MIN_ALPHA) * blend)
		end
	end
end

local retry
function ns.MiniRefresh()
	if not ns.DB or not ns.DB.enabled then return end
	local floating = mini and mini:IsShown()
	local docked = bar.frame and bar.frame:IsShown()
	if not floating and not docked then return end
	local groups = Groups()
	if floating then
		local n = ns.MiniSlots()
		Place(n)
		Render(window, n, groups)
	end
	if docked then
		Render(bar, bar.count, groups)
		UpdateLootFade(bar.frame)
	end
	if ns.needInfo and not retry then
		retry = true
		C_Timer.After(1, function() retry = nil; ns.MiniRefresh() end)
	end
end

---------------------------------------------------------------------------
-- Venster
---------------------------------------------------------------------------

local function SavePos()
	local point, _, rel, x, y = mini:GetPoint(1)
	ns.DB.miniPos = { point = point, rel = rel, x = x, y = y }
end

-- Eerste keer: net boven de grote tas, rechts uitgelijnd (of rechtsonder in beeld).
local function FirstPos()
	mini:ClearAllPoints()
	local right, top = ns.main and ns.main:IsShown() and ns.main:GetRight(), ns.main and ns.main:IsShown() and ns.main:GetTop()
	local uw = UIParent and UIParent.GetWidth and UIParent:GetWidth()
	if right and top and uw and uw > 0 then
		mini:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", right - uw, top + 4)
	else
		mini:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -80, 420)
	end
	SavePos()
end

local function InitView(view, f)
	view.frame = f
	for i = 1, MAX do
		local t = CreateFrame("Frame", nil, f)
		t:SetSize(ns.TILE, ns.TILE)
		if view == window then
			t.tex = t:CreateTexture(nil, "BACKGROUND")
			t.tex:SetAllPoints(t)
			t.tex:SetTexture(ns.SLOT_TEX)
			t:EnableMouse(true)
		end
		t:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddLine(T("Recent loot"))
			GameTooltip:AddLine(T("New items appear here."), 1, 1, 1, true)
			GameTooltip:Show()
		end)
		t:SetScript("OnLeave", function() GameTooltip:Hide() end)
		view.tiles[i] = t
	end
	-- Shift + muiswiel op een item = "Keep N", net als in de grote tas (Stock.lua).
	if view == bar then return end
	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(_, delta)
		if not (IsShiftKeyDown and IsShiftKeyDown() and ns.StockWheel) then return end
		for _, b in ipairs(view.buttons) do
			if b:IsShown() and b.group and b:IsMouseOver() then ns.StockWheel(b, delta); return end
		end
	end)
end

-- De rugzak bepaalt de hoogte. Meet de buitenste rand in dezelfde schaal,
-- ook als de sleutelring smaller is of een eigen schaal heeft.
local function PanelBounds(slots)
	local bag = MainMenuBarBackpackButton
	local x, y = bag:GetCenter()
	local height, scale = bag:GetHeight(), bag:GetEffectiveScale()
	local side, width = nil, 0
	for _, slot in ipairs(slots) do
		local a, b = slot:GetCenter()
		local k = slot:GetEffectiveScale() / scale
		local dx = a*k - x
		local direction = dx < 0 and -1 or 1
		if math.abs(b*k - y) > height/2 or (side and side ~= direction) then return end
		side = direction
		width = math.max(width, math.abs(dx) + slot:GetWidth()*k/2 - bag:GetWidth()/2)
	end
	if width >= 32 and height >= 24 then return side, width, height end
end

local function BuildLootBar()
	local f = CreateFrame("Frame", "CarefreeBagLootBar", MainMenuBarBackpackButton, "BackdropTemplate")
	f:Hide()
	f:SetFrameStrata("MEDIUM")
	f:SetFrameLevel(MainMenuBarBackpackButton:GetFrameLevel() + 2)
	f:EnableMouse(false)
	-- Dek de tasvakjes af tot onder de rand, maar laat de ronde hoeken vrij.
	local function Fill(x, y)
		local bg = f:CreateTexture(nil, "BACKGROUND")
		bg:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
		bg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -x, y)
		bg:SetColorTexture(0.085, 0.065, 0.055, 1)
	end
	Fill(4, 2)
	Fill(2, 4)
	-- Een doorlopende rand zonder het middenstuk van de actiebalk.
	if f.SetBackdrop then
		f:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10 })
		f:SetBackdropBorderColor(0.75, 0.64, 0.47, 1)
	end
	local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	title:SetPoint("BOTTOM", f, "TOP", 0, 5)
	title:SetJustifyH("CENTER")
	title:SetWordWrap(false)
	title:SetTextColor(1, 0.82, 0)
	local font, size = title:GetFont()
	if font then title:SetFont(font, size, "OUTLINE") end
	title:SetShadowOffset(0, 0)
	title:SetText(T("Recent loot"))
	f.title = title
	title:Hide()
	bar.hover = false
	f:SetScript("OnUpdate", UpdateLootFade)
	f:SetScript("OnHide", function()
		bar.hover, bar.leftAt = false, nil
		title:Hide()
	end)
	InitView(bar, f)
	WarmView(bar)
end

local function LootMetrics(width, height, n)
	local available = width - 16
	local size = math.floor(math.min(height - 10, MainMenuBarBackpackButton:GetWidth() - 8, available))
	local capacity = math.floor((available + 6)/(size + 6))
	return math.min(MAX, n + 1, capacity), size, available
end

function ns.LootPreviewCount(slots)
	if #slots > 0 then
		local side, width, height = PanelBounds(slots)
		if side then return LootMetrics(width, height, #slots) end
	end
	return #slots
end

local function LayoutLootBar(side, width, height, n)
	local f = bar.frame
	f:ClearAllPoints()
	f:SetSize(width, height)
	local left, right = "BOTTOMLEFT", "BOTTOMRIGHT"
	f:SetPoint(side < 0 and right or left, MainMenuBarBackpackButton, side < 0 and left or right, 0, 0)
	local pad = 8
	local count, size, available = LootMetrics(width, height, n)
	local bottom = math.floor((height - size) / 2)
	bar.count = count
	local step = (available - size) / math.max(1, bar.count - 1)
	for i, tile in ipairs(bar.tiles) do
		tile:ClearAllPoints()
		if i <= bar.count then
			local index = side < 0 and i - 1 or bar.count - i
			tile:SetSize(size, size)
			local x = bar.count == 1 and (width - size)/2 or pad + index * step
			tile:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", math.floor(x + 0.5), bottom)
		end
		tile:SetShown(i <= bar.count)
	end
end

function ns.ShowLootBar(slots)
	if not slots then
		if bar.frame then bar.frame:Hide() end
		return
	end
	local side, width, height = PanelBounds(slots)
	if not side then return false end
	if not bar.frame then BuildLootBar() end
	LayoutLootBar(side, width, height, #slots)
	bar.frame:Show()
	ns.MiniRefresh()
	return true
end

local function Build()
	if mini then return end
	local ok, f = pcall(CreateFrame, "Frame", "CarefreeBagMiniFrame", UIParent, "BackdropTemplate")
	if not ok then f = CreateFrame("Frame", "CarefreeBagMiniFrame", UIParent) end
	mini = f
	ns.mini = f
	f:SetFrameStrata("MEDIUM")
	f:SetToplevel(true)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 16, edgeSize = 16,
			insets = { left = 4, right = 4, top = 4, bottom = 4 } })
	end
	-- Versleepbaar, maar nooit buiten beeld (ook als de plek van de andere computer komt).
	f:SetMovable(true)
	f:EnableMouse(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePos(); Log("recent loot: moved") end)
	-- Niet in UISpecialFrames: Escape sluit hem niet, hij blijft staan tot jij hem dichtdoet.
	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.title:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -8)
	f.title:SetText(T("Recent loot"))
	local okC, close = pcall(CreateFrame, "Button", nil, f, "UIPanelCloseButton")
	if okC and close then
		close:SetSize(22, 22)
		close:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
		close:SetScript("OnClick", function() ns.MiniSetOpen(false, "X button") end)
	end
	InitView(window, f)
	f:SetScript("OnShow", function() ns.MiniRefresh() end)
	f:Hide()
	local p = ns.DB.miniPos
	if p and p.point then
		f:SetPoint(p.point, UIParent, p.rel or p.point, p.x or 0, p.y or 0)
		f.placed = true
	end
	ns.Try("recent loot buttons", WarmMini)
end

-- Open of dicht zetten (onthouden per karakter, ook na /reload).
function ns.MiniSetOpen(open, why)
	local _, ch = Recent()
	if open then
		if not mini then Build() end
		if not ns.DB.enabled then Log("recent loot: not shown, CarefreeBag is off"); return end
		if not mini.placed then FirstPos(); mini.placed = true end
		if ch and why ~= "fallback" then ch.miniOpen = true end
		if not mini:IsShown() then
			local sw, sh = 0, 0
			if GetPhysicalScreenSize then sw, sh = GetPhysicalScreenSize() end
			Log(("recent loot: opened (%s), %d slots, screen %sx%s%s"):format(why or "?", ns.MiniSlots(), tostring(sw), tostring(sh),
				InCombatLockdown() and ", in combat" or ""))
			if why ~= "fallback" and why ~= "login" and why ~= "CarefreeBag on" and ns.StatsCount then ns.StatsCount("mo") end
		end
		mini:Show()
		ns.MiniRefresh()
	else
		if ch then ch.miniOpen = nil; ch.dismissLootFallback = ns.lootFallback or nil end
		if mini and mini:IsShown() then
			Log("recent loot: closed (" .. (why or "?") .. ")")
			mini:Hide()
		end
	end
	if ns.MiniButtonState then ns.MiniButtonState() end
	if ns.RefreshConfig then ns.RefreshConfig() end
end

-- Automatisch uitwijken verandert de opgeslagen keuze voor het losse venster niet.
function ns.MiniFallback(active)
	local ch = CharEntry()
	if not ch then return end
	if active and not ch.dismissLootFallback and not ns.MiniIsOpen() then
		ns.MiniSetOpen(true, "fallback")
	elseif not active and ns.lootFallback and not ch.miniOpen and mini then
		mini:Hide()
		if ns.MiniButtonState then ns.MiniButtonState() end
	end
	ns.lootFallback = active
end

function ns.MiniIsOpen() return mini ~= nil and mini:IsShown() end

-- CarefreeBag uit: verbergen (open blijft onthouden). Weer aan: terug als hij open stond.
function ns.MiniEnabledChanged()
	local _, ch = Recent()
	if not ns.DB.enabled then
		if mini and mini:IsShown() then Log("recent loot: hidden, CarefreeBag is off"); mini:Hide() end
	elseif ch and ch.miniOpen and not ns.MiniIsOpen() then
		ns.MiniSetOpen(true, "CarefreeBag on")
	end
end

function ns.ToggleMini(why)
	ns.MiniSetOpen(not ns.MiniIsOpen(), why)
end

function ns.SetMiniSlots(n)
	ns.DB.miniSlots = math.max(3, math.min(10, n))
	Log("recent loot: " .. ns.DB.miniSlots .. " slots")
	ns.MiniRefresh()
	if ns.RefreshConfig then ns.RefreshConfig() end
end


---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

ns.OnEvent("PLAYER_LOGIN", "recent loot", function()
	local ch = CharEntry()
	loginTime, savedAges = GetTime(), (ch and ch.miniLootAges) or {}
	SnapGear()
	-- Na de rest van het opstarten (Start.lua bouwt de vensters in zijn eigen PLAYER_LOGIN).
	C_Timer.After(1, function()
		ns.Try("recent loot", function()
			Build()
			Track()
			local _, ch = Recent()
			if ch and ch.miniOpen and ns.DB.enabled then ns.MiniSetOpen(true, "login") end
		end)
	end)
end)
ns.OnEvent("BAG_UPDATE_DELAYED", "recent loot", function() Track() end)
ns.OnEvent("PLAYER_EQUIPMENT_CHANGED", "recent loot", function(_, slot) GearSwap(slot) end)
ns.OnEvent("QUEST_TURNED_IN", "recent loot", function(_, quest)
	if not quest then return end
	local now = GetTime()
	for q, untilTime in pairs(turnedIn) do if untilTime < now then turnedIn[q] = nil end end
	turnedIn[quest] = now + 3
	local gone = Gone()
	for id, p in pairs(pendingQuest) do
		if p.quest == quest and p.untilTime >= now and gone[id] then
			gone[id].k, pendingQuest[id] = "quest", nil
			ns.MiniRefresh()
		end
	end
end)
ns.OnEvent("DELETE_ITEM_CONFIRM", "recent loot", function(_, name) askedDestroy = { name = name, t = GetTime() } end)
if DeleteCursorItem then hooksecurefunc("DeleteCursorItem", function() ns.Try("destroy log", OnDestroy) end) end
for _, ev in ipairs({ "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN", "GET_ITEM_INFO_RECEIVED", "MERCHANT_SHOW", "MERCHANT_CLOSED" }) do
	ns.OnEvent(ev, "recent loot", function() ns.MiniRefresh() end)
end
for _, ev in ipairs({ "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "BAG_UPDATE_DELAYED" }) do
	ns.OnEvent(ev, "recent loot buttons", WarmMini)
end
