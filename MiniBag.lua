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
local buttons, slotTiles, bagParents = {}, {}, {}
local lastCounts          -- [itemID] = aantal bij de vorige keer kijken; nil = nog geen basis
local lastShape           -- welke tassen met hoeveel vakjes (bij verandering: nieuwe basis)
local shownN = ""         -- "gevuld/grijs" (alleen bij verandering in de log, geen regel per loot)
local lastHidNew = 0      -- vakjes met WoW's "nieuw"-effect (log alleen bij verandering)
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
	local counts, n = {}, 0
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
				counts[info.itemID] = (counts[info.itemID] or 0) + (info.stackCount or 1)
				n = n + 1
			end
		end
	end
	return counts, n, table.concat(shape, " ")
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
local lastDestroy = 0     -- GetTime() van het laatste vernietigde item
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
	lastDestroy = now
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

-- Waarom is een item helemaal uit je tassen? "sold"/"used" = spookje; nil + reden = gewoon weg.
local function GoneWhy(id)
	if FrameShown("MerchantFrame") then return "sold" end
	for _, name in ipairs({ "BankFrame", "MailFrame", "TradeFrame", "AuctionFrame", "AuctionHouseFrame", "GuildBankFrame" }) do
		if FrameShown(name) then return nil, name .. " open" end
	end
	if ns.bankOpen then return nil, "bank open" end
	if ns.mail and ns.mail.busy then return nil, "mail busy" end
	for slot = 1, GEAR_SLOTS do
		if InvID(slot) == id then return nil, "equipped" end
	end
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
	local counts, n, shape = CountAll()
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
				local what = why == "sold" and "sold" or (GetTime() - lastDestroy < 3 and "destroyed" or "used up")
				Log("recent loot: " .. id .. " " .. (name and ("[" .. name .. "] ") or "") .. what
					.. " (x" .. gone[id].n .. "), shown greyed out")
			else
				table.remove(list, i)
				Log("recent loot: " .. id .. " left your bags (" .. tostring(where) .. "), slot removed")
			end
		end
	end
	for id in pairs(gone) do if not inList[id] then gone[id] = nil end end
	if mini and mini:IsShown() and ns.MiniRefresh then ns.MiniRefresh() end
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
		if mini and mini:IsShown() and ns.MiniRefresh then ns.MiniRefresh() end
	end
end
ns.MiniGearSwap = GearSwap -- (tests)

---------------------------------------------------------------------------
-- Vakjes
---------------------------------------------------------------------------

-- Per tas een onzichtbaar ouder-frame met SetID(tas): WoW's knop leest de tas zelf
-- (nooit b:SetBagID(), zie BagWindow.lua BagParent).
local function BagParent(bag)
	local p = bagParents[bag]
	if not p then
		p = CreateFrame("Frame", nil, mini)
		p:SetAllPoints(mini)
		p:SetID(bag)
		bagParents[bag] = p
	end
	return p
end

local function NewButton(i)
	local b = CreateFrame("ItemButton", "CarefreeBagMini" .. i, mini, "ContainerFrameItemButtonTemplate")
	if InCombatLockdown() then
		madeInCombat[b] = true
		ns.Note("buttons", "recent loot button made during combat")
	end
	b:SetSize(ns.TILE, ns.TILE)
	b.isCarefreeItem = true -- zelfde tooltip als in de grote tas (Data.lua)
	b.isMini = true
	b.multi = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	b.multi:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
	b.multi:SetTextColor(0.4, 0.85, 1)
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
local function WarmMini()
	if not mini or InCombatLockdown() then return end
	local made = #buttons < MAX
	for i = #buttons + 1, MAX do buttons[i] = NewButton(i) end
	for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do BagParent(bag) end
	local keyBag = ns.KeyringBag and ns.KeyringBag()
	if keyBag then BagParent(keyBag) end
	-- Ingelogd in een gevecht: het venster stond al open zonder vakjes. Nu alsnog vullen.
	if made and mini:IsShown() then ns.MiniRefresh() end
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


local function Setup(b, g)
	local e = g.rep
	local info = e.info
	b.group = g
	local parent = BagParent(e.bag)
	if b:GetParent() ~= parent then b:SetParent(parent) end
	b:SetID(e.slot)
	pcall(ClearItemButtonOverlay, b)
	pcall(b.SetHasItem, b, info.iconFileID)
	SetItemButtonTexture(b, info.iconFileID)
	pcall(SetItemButtonQuality, b, info.quality, info.hyperlink, false, info.isBound)
	SetItemButtonCount(b, g.count)
	b.count = e.count -- splitsen gaat per stapel (zie BagWindow.lua)
	SetItemButtonDesaturated(b, info.isLocked)
	if ns.StockBadge then pcall(ns.StockBadge, b, g) end
	if ns.QuestMark then pcall(ns.QuestMark, b, g) end
	pcall(b.UpdateJunkItem, b, info.quality, info.hasNoValue)
	pcall(b.UpdateCooldown, b, info.iconFileID)
	if #g.slots > 1 then b.multi:SetText(#g.slots .. "x"); b.multi:Show() else b.multi:Hide() end
	b:Show()
	return HideNewLook(b)
end

---------------------------------------------------------------------------
-- Spookjes: verkocht of opgebruikt (geen echte tasplek meer, dus een gewone knop)
---------------------------------------------------------------------------

local ghosts = {}
ns.miniGhosts = ghosts -- (tests)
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

local function NewGhost(i)
	local gb = CreateFrame("Button", nil, mini)
	gb:SetSize(ns.TILE, ns.TILE)
	gb.icon = gb:CreateTexture(nil, "ARTWORK")
	gb.icon:SetAllPoints(gb)
	gb.countText = gb:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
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
			GameTooltip:AddLine(T("Used up"), 1, 0.82, 0)
			GameTooltip:AddLine(T("No longer in your bags: used, read, turned in or destroyed."), 1, 1, 1, true)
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
	ghosts[i] = gb
	return gb
end

local function SetupGhost(gb, id, info)
	gb.itemID, gb.kind = id, info.k
	local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id)) or 134400
	gb.icon:SetTexture(icon)
	gb.name = info.name
	if gb.icon.SetDesaturated then gb.icon:SetDesaturated(true) end
	if gb.icon.SetAlpha then gb.icon:SetAlpha(0.75) end -- grijs maar herkenbaar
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

function ns.MiniRefresh()
	if not mini or not mini:IsShown() then return end
	if not ns.DB.enabled then
		Log("recent loot: hidden, CarefreeBag is off")
		mini:Hide()
		return
	end
	local n = ns.MiniSlots()
	Place(n)
	local list = Recent() or {}
	local gone = Gone()
	local byID = Groups()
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
				b:SetPoint("TOPLEFT", slotTiles[used], "TOPLEFT", 0, 0)
				local was = Setup(b, g)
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
			local gb = ghosts[used] or NewGhost(used)
			gb:ClearAllPoints()
			gb:SetPoint("TOPLEFT", slotTiles[used], "TOPLEFT", 0, 0)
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
	if shownKey ~= shownN then
		shownN = shownKey
		Log("recent loot: " .. #ids .. " of " .. n .. " slots filled" .. (nGhost > 0 and (", " .. nGhost .. " greyed out") or "")
			.. (#ids > 0 and (" (" .. table.concat(ids, ",") .. ")") or ""))
	end
	-- WoW's "nieuw"-effect verborgen: alleen loggen als het aantal verandert (geen regel per verversing).
	if hidNew ~= lastHidNew then
		lastHidNew = hidNew
		if hidNew > 0 then
			local what = {}
			for k in pairs(hidWhat) do what[#what + 1] = k end
			table.sort(what)
			Log("recent loot: hid new-item glow (" .. table.concat(what, ",") .. ") on " .. hidNew .. " slots")
		end
	end
	if ns.needInfo and not mini.infoRetry then
		mini.infoRetry = true
		C_Timer.After(1, function() mini.infoRetry = nil; ns.MiniRefresh() end)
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
	for i = 1, MAX do
		local t = CreateFrame("Frame", nil, f)
		t:SetSize(ns.TILE, ns.TILE)
		t.tex = t:CreateTexture(nil, "BACKGROUND")
		t.tex:SetAllPoints(t)
		t.tex:SetTexture(ns.SLOT_TEX)
		t:EnableMouse(true)
		t:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddLine(T("Recent loot"))
			GameTooltip:AddLine(T("New items appear here."), 1, 1, 1, true)
			GameTooltip:Show()
		end)
		t:SetScript("OnLeave", function() GameTooltip:Hide() end)
		slotTiles[i] = t
	end
	-- Shift + muiswiel op een item = "Keep N", net als in de grote tas (Stock.lua).
	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(_, delta)
		if not (IsShiftKeyDown and IsShiftKeyDown() and ns.StockWheel) then return end
		for _, b in ipairs(buttons) do
			if b:IsShown() and b.group and b:IsMouseOver() then ns.StockWheel(b, delta); return end
		end
	end)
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
		if ch then ch.miniOpen = true end
		if not mini:IsShown() then
			local sw, sh = 0, 0
			if GetPhysicalScreenSize then sw, sh = GetPhysicalScreenSize() end
			Log(("recent loot: opened (%s), %d slots, screen %sx%s%s"):format(why or "?", ns.MiniSlots(), tostring(sw), tostring(sh),
				InCombatLockdown() and ", in combat" or ""))
			if why ~= "login" and why ~= "CarefreeBag on" and ns.StatsCount then ns.StatsCount("mo") end
		end
		mini:Show()
		ns.MiniRefresh()
	else
		if ch then ch.miniOpen = nil end
		if mini and mini:IsShown() then
			Log("recent loot: closed (" .. (why or "?") .. ")")
			mini:Hide()
		end
	end
	if ns.MiniButtonState then ns.MiniButtonState() end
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

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

ns.OnEvent("PLAYER_LOGIN", "recent loot", function()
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
ns.OnEvent("DELETE_ITEM_CONFIRM", "recent loot", function(_, name) askedDestroy = { name = name, t = GetTime() } end)
if DeleteCursorItem then hooksecurefunc("DeleteCursorItem", function() ns.Try("destroy log", OnDestroy) end) end
for _, ev in ipairs({ "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN", "GET_ITEM_INFO_RECEIVED", "MERCHANT_SHOW", "MERCHANT_CLOSED" }) do
	ns.OnEvent(ev, "recent loot", function() if mini and mini:IsShown() then ns.MiniRefresh() end end)
end
for _, ev in ipairs({ "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "BAG_UPDATE_DELAYED" }) do
	ns.OnEvent(ev, "recent loot buttons", WarmMini)
end
