-- CarefreeBag: BagWindow.lua
-- Het tassenvenster: stijl, knoppen, menu's, Layout en slepen.
-- Gedeelde namen staan in de addon-tabel `ns` (zie CLAUDE.md).
local ADDON, ns = ...
-- uit eerdere bestanden:
local AHPrice, Assign, CatByKey, CharEntry, CS, Hidden = ns.AHPrice, ns.Assign, ns.CatByKey, ns.CharEntry, ns.CS, ns.Hidden
local HookAHTooltip, Log, On = ns.HookAHTooltip, ns.Log, ns.On
local Print, Scan, SectionOf, T = ns.Print, ns.Scan, ns.SectionOf, ns.T

---------------------------------------------------------------------------
-- Stijl
---------------------------------------------------------------------------

ns.TILE, ns.GAP, ns.PAD = 37, 4, 16
-- Dezelfde waarden voor de ontwikkelpreview en de verpakte addon.
ns.designDefaults = {
	title = 13, font = 1, icon = 17, action = 17, minusGap = 6, titleGap = 5, count = 11,
	search = 220, logo = 110, tile = 37, gap = 4, padding = 16, columns = 0,
	hold = 150, hover = 600, edgeTime = 150, intensity = 34, fade = 1, delay = 200,
	duration = 220, backdrop = 60, contents = 80, gold = 1, custom = 1, fixed = 2,
	countAlpha = 72, background = 1,
}
ns.style = {}
ns.devBuild = ns.VERSION:find("-dev", 1, true) ~= nil
function ns.ApplyDesign(values)
	for k, v in pairs(ns.designDefaults) do ns.style[k] = values and values[k] or v end
	ns.TILE, ns.GAP = ns.style.tile, ns.style.gap
end
ns.ApplyDesign()
local style = ns.style
ns.palette = { {1,0.82,0}, {0.4,0.8,1}, {1,1,1}, {0.55,1,0.55}, {1,0.61,0.22}, {0.85,0.68,1} }

local GOLD = { 1, 0.82, 0 }
local DIALOG_BACKDROP = BACKDROP_DIALOG_32_32 or {
	bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
	edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
	tile = true, tileEdge = true, tileSize = 32, edgeSize = 32,
	insets = { left = 11, right = 12, top = 12, bottom = 11 },
}
ns.SLOT_TEX = "Interface\\PaperDoll\\UI-Backpack-EmptySlot"

function ns.NewWindow(name, title, w, h, backgroundAlpha)
	local ok, f = pcall(CreateFrame, "Frame", name, UIParent, "BackdropTemplate")
	if not ok then f = CreateFrame("Frame", name, UIParent) end
	f:SetSize(w, h)
	f:SetFrameStrata("MEDIUM")
	f:SetToplevel(true)
	local skin = f
	if name == "CarefreeBagFrame" then
		skin = CreateFrame("Frame", nil, f, "BackdropTemplate")
		f.skin = skin
		skin:SetAllPoints()
		if skin.SetIgnoreParentAlpha then skin:SetIgnoreParentAlpha(true) end
		skin:SetFrameLevel(f:GetFrameLevel())
		skin:EnableMouse(false)
	end
	if skin.SetBackdrop then skin:SetBackdrop(DIALOG_BACKDROP) end
	-- Donkere laag achter de WoW-textuur, binnen de dialoogrand.
	if backgroundAlpha then
		local bg = skin:CreateTexture(nil, "BACKGROUND", nil, -8)
		skin.tint = bg
		bg:SetColorTexture(0.05, 0.05, 0.05, backgroundAlpha)
		bg:SetPoint("TOPLEFT", f, "TOPLEFT", 11, -12)
		bg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 11)
	end
	f:SetMovable(true)
	f:EnableMouse(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	-- Zonder OnDragStop blijft het venster na loslaten aan de muis plakken.
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	local okH, header
	if title then okH, header = pcall(CreateFrame, "Frame", nil, f, "DialogHeaderTemplate") end
	if okH and header and header.Setup then
		pcall(header.Setup, header, title)
		f.SetHeaderText = function(_, t) pcall(header.Setup, header, t) end
	elseif title then
		local t = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		t:SetPoint("TOP", f, "TOP", 0, -12)
		t:SetText(title)
		f.SetHeaderText = function(_, s) t:SetText(s) end
	end
	local okC, close = pcall(CreateFrame, "Button", nil, f, "UIPanelCloseButton")
	if okC then
		close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, (title or name == "CarefreeBagFrame") and -4 or -9)
		close:SetScript("OnClick", function() f.why = "X button"; f:Hide() end)
	end
	if UISpecialFrames then
		-- Escape moet de beroepsvraag bereiken voordat het sluiten van de tas
		-- de vraag als onderbroken behandelt.
		if name == "CarefreeBagMaterials" then table.insert(UISpecialFrames, 1, name)
		else tinsert(UISpecialFrames, name) end
	end
	f:Hide()
	return f
end

function ns.MakeButton(parent, text, w)
	local ok, btn = pcall(CreateFrame, "Button", nil, parent, "UIPanelButtonTemplate")
	if not ok then btn = CreateFrame("Button", nil, parent) end
	btn:SetSize(w or 100, 22)
	if btn.SetText then btn:SetText(text) end
	return btn
end

function ns.Tooltip(frame, title, ...)
	local lines = { ... }
	frame:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(title)
		for _, l in ipairs(lines) do GameTooltip:AddLine(l, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Goud onderaan de tassen. Met goud: geen koper, maar het zilver altijd (ook "0"),
-- want GetMoneyString laat een 0 weg (1g 0s werd "1g").
function ns.FooterMoney(m)
	m = math.floor(m or 0)
	local function MS(x) return GetMoneyString and GetMoneyString(x, true) or tostring(x) end
	if m < 10000 then return MS(m) end
	local s = math.floor(m / 100) % 100
	local silver
	if SILVER_AMOUNT_TEXTURE then
		local ok, t = pcall(string.format, SILVER_AMOUNT_TEXTURE, s, 0, 0)
		if ok then silver = t end
	end
	return MS(m - m % 10000) .. " " .. (silver or (s .. "s"))
end

---------------------------------------------------------------------------
-- Optievenster en bankpaneel zitten vast naast de tassen: links (standaard)
-- of rechts, per karakter. Een pijltje aan de kant van de tassen wisselt.
---------------------------------------------------------------------------

local sidePanels = {}

function ns.PanelSide()
	local ch = CharEntry()
	return (ch and ch.panelSide == "right") and "right" or "left"
end

local function OnRight(f)
	return (f.temporarySide or ns.PanelSide()) == "right"
end

local function PlaceSideArrow(f)
	local a = f.sideArrow
	if not a then return end
	local right = OnRight(f)
	a:ClearAllPoints()
	-- Aan de kant van de tassen, wijzend naar de tassen (en eroverheen). Valt het venster
	-- half buiten beeld, dan zit het pijltje nog aan de kant die wel te zien is.
	if right then a:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -7)
	else a:SetPoint("TOPRIGHT", f, "TOPRIGHT", -38, -7) end -- naast het kruisje
	local tex = right and "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-" or "Interface\\Buttons\\UI-SpellbookIcon-NextPage-"
	a:SetNormalTexture(tex .. "Up")
	a:SetPushedTexture(tex .. "Down")
	a:SetShown(f.docked ~= false)
end

-- Venster naast de tassen zetten, aan de gekozen kant.
function ns.DockPanel(f)
	f:ClearAllPoints()
	if OnRight(f) then f:SetPoint("TOPLEFT", ns.main, "TOPRIGHT", 4, 0)
	else f:SetPoint("TOPRIGHT", ns.main, "TOPLEFT", -4, 0) end
	PlaceSideArrow(f)
end

function ns.SidePanelOpen(except)
	for _, p in ipairs(sidePanels) do
		if p ~= except and p.docked ~= false and p:IsShown() then return true end
	end
end

function ns.AddSideArrow(f, temporary)
	sidePanels[#sidePanels + 1] = f
	local a = CreateFrame("Button", nil, f)
	a:SetSize(24, 24)
	a:SetFrameLevel(f:GetFrameLevel() + 10)
	a:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	a:SetScript("OnClick", function()
		if temporary then
			f.temporarySide = OnRight(f) and "left" or "right"
			ns.DockPanel(f)
			return
		end
		local ch = CharEntry()
		if not ch then return end
		ch.panelSide = (ns.PanelSide() == "right") and "left" or "right"
		Log("panels on the " .. ch.panelSide .. " of the bags")
		for _, p in ipairs(sidePanels) do if p.docked ~= false then ns.DockPanel(p) end end
		if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB) end
	end)
	a:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(T("Move to the other side of your bags"))
		GameTooltip:Show()
	end)
	a:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.sideArrow = a
	PlaceSideArrow(f)
end

---------------------------------------------------------------------------
-- Hoofdvenster
---------------------------------------------------------------------------

local itemPool, headerPool = {}, {}
local usedItems, usedHeaders = 0, 0
local savedOffset, nextOffset
local showHidden = false -- true = verbergmodus: verborgen groep zichtbaar, klik = verbergen/terughalen
local inLayout;  ns.layoutPending, inLayout = false, false
local lastFree, lastItems = {}, {}
-- Alle nieuwe items als gezien markeren (tas dicht of beginnen met zoeken), zoals WoW's tassen.
local function ClearNew()
	if C_NewItems and C_NewItems.RemoveNewItem then
		for _, e in ipairs(lastItems) do
			local okN, isNew = pcall(C_NewItems.IsNewItem, e.bag, e.slot)
			if okN and isNew then pcall(C_NewItems.RemoveNewItem, e.bag, e.slot) end
		end
	end
end
ns.searchText = ""
-- Vaste volgorde zolang het venster open is: [sectie] = { key, key, ... }.
-- Leeg = opnieuw sorteren (bij openen, of als je een categorie wijzigt).
local frozen = {}
function ns.ResetOrder() frozen = {} end

local function CursorItemID()
	local kind, id = GetCursorInfo()
	if kind == "item" then return id end
end

-- Komt het item op de cursor uit je tassen? Dan staat het vakje waar het uit komt op slot.
-- Zo niet, dan komt het van ergens anders (wat je aan hebt, de bank).
local function FromBags(id)
	for _, e in ipairs(lastItems) do
		if e.itemID == id then
			local ok, info = pcall(C_Container.GetContainerItemInfo, e.bag, e.slot)
			if ok and info and info.isLocked then return e end
		end
	end
	return false
end
local StoreCursorItem -- staat verderop, na FirstFreeSlot

-- Gesplitste stapel (Shift-klik, bijv. 10 van 20) op de cursor. CFB toont één vakje per item, dus
-- er is geen leeg vakje om hem op te leggen: terugleggen op het item voegde hem weer samen
-- (Johan, 2026-11-24). Zolang een gesplitste stapel aan de muis hangt, ligt er over elk item een
-- vanger: klik of loslaten = in een vrij vakje. Achtergrond, vulbalk en "+" doen hetzelfde.
local split -- { id = itemID } zolang de gesplitste stapel op de cursor zit
ns.splitKeep = {} -- [itemID] = zelf gesplitst: aparte vakjes tot je de tas sluit (en samenvoegen weer mag)
local function SplitOnCursor()
	if not split then return false end
	if not CursorHasItem() or CursorItemID() ~= split.id then split = nil; return false end
	return true
end
local splitWatch = CreateFrame("Frame")
splitWatch:Hide()
local function ShowCatchers(on)
	for _, b in ipairs(itemPool) do
		if b.splitCatch then b.splitCatch:SetShown(on and b:IsShown() and true or false) end
	end
end
local function CheckSplit()
	-- ook na een Refresh (nieuwe tegels) blijven de vangers kloppen
	if SplitOnCursor() then ShowCatchers(true); return end
	ShowCatchers(false); splitWatch:Hide()
end
splitWatch:SetScript("OnUpdate", CheckSplit)
local function OnSplit(bag, slot)
	local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
	if not (ok and info and info.itemID) then return end
	-- Gesplitst in de bank: gewoon WoW (bij je stapel leggen = erbij, zie MergeCursorInto).
	for _, id in ipairs(ns.BankBags and ns.BankBags() or {}) do
		if id == bag then return end
	end
	-- Twee hooks zien dezelfde splitsing: alles mag dubbel, alleen niet twee keer loggen. Nooit
	-- hier stoppen, anders kan een volgende splitsing van hetzelfde item gemist worden.
	local again = split and split.id == info.itemID and SplitOnCursor()
	split = { id = info.itemID }
	-- Zelf gesplitst = bewust losse stapels: elk een eigen vakje (GroupItems) en niet vanzelf
	-- samenvoegen (Chores.lua). Tas dicht = vergeten, dan mag alles weer samen (Johan, 2026-11-25).
	ns.splitKeep[info.itemID] = true
	if not again then Log("split " .. info.itemID .. " from " .. tostring(bag) .. ":" .. tostring(slot)) end
	ShowCatchers(true); splitWatch:Show()
end
if C_Container and C_Container.SplitContainerItem then hooksecurefunc(C_Container, "SplitContainerItem", OnSplit) end
if _G.SplitContainerItem then hooksecurefunc("SplitContainerItem", OnSplit) end
-- Item op de cursor dat (nog) geen eigen vakje heeft: van buiten je tassen, of een gesplitste stapel.
local function Loose(id) return SplitOnCursor() or not FromBags(id) end

-- Sorteren per categorie: soort, stapelprijs, nieuwste als laatst of handmatig.
local SORTS = { "value", "newest", "manual" }
local SORT_NAME = { value = "Stack price", newest = "Newest last", manual = "Manual" }
local SORT_TIP = {
	value = "Most valuable stack first (with Auctionator: AH value).",
	newest = "What you got last is at the end.",
	manual = "Your own order: drag items onto each other.",
}
local function SortMode(sec)
	CS().sort = CS().sort or {}
	local m = CS().sort[sec.key]
	if m and SORT_NAME[m] then return m end
	return sec.byValue and "value" or "newest"
end

-- Per karakter: wanneer is een item voor het eerst gezien, en jouw eigen volgorde.
local function CharData()
	return CharEntry() or { seen = {}, manual = {} }
end

local lastOrder = {} -- per groep: de item-ID's in de volgorde zoals ze nu in beeld staan
ns.shownOrder = lastOrder -- (alleen lezen; tests)

-- Komt het item op de cursor uit dezelfde groep als deze tegel?
local function ReorderTarget(b)
	local id = CursorItemID()
	local g = b.group
	if not id or not g or id == g.itemID or not b.secKey then return false end
	-- Van buiten je tassen (bank, wat je aan hebt): geen volgorde, maar in je tassen leggen.
	local source = FromBags(id)
	return source and SectionOf(source) == b.secKey
end

local function Reorder(b)
	if not ReorderTarget(b) then return false end
	local id, target, key = CursorItemID(), b.group.itemID, b.secKey
	local list = {}
	for _, v in ipairs(lastOrder[key] or {}) do list[#list + 1] = v end
	local from, to
	for i, v in ipairs(list) do
		if v == id and not from then from = i end
		if v == target and not to then to = i end
	end
	if not from or not to then return false end
	-- Eén gedrag: het item neemt de plek van de tegel in, de rest schuift op.
	table.remove(list, from)
	table.insert(list, to, id)
	CS().sort = CS().sort or {}
	if CS().sort[key] ~= "manual" then
		CS().sort[key] = "manual"
		Print(T("Sorting set to manual for this group."))
	end
	CharData().manual[key] = list
	Log("reorder " .. key .. ": " .. id .. " -> plek van " .. target)
	ClearCursor()
	b.swapMark:Hide(); b.watch:Hide()
	ns.ResetOrder(); ns.Refresh()
	return true
end

local madeInCombat = {} -- vakjes die toch in een gevecht gemaakt zijn (voor de log)
local function NewItemButton(i)
	local b = CreateFrame("ItemButton", "CarefreeBagItem" .. i, ns.main.content, "ContainerFrameItemButtonTemplate")
	if InCombatLockdown() then
		madeInCombat[b] = true
		ns.Note("buttons", "item button made during combat")
	end
	b:SetSize(ns.TILE, ns.TILE)
	b.isCarefreeItem = true
	-- Volgorde aanpassen: sleep een item op een ander item in dezelfde groep (gouden rand =
	-- hier komt het, de rest schuift op).
	b.swapMark = b:CreateTexture(nil, "OVERLAY", nil, 7)
	b.swapMark:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	b.swapMark:SetBlendMode("ADD")
	b.swapMark:SetVertexColor(1, 0.82, 0)
	b.swapMark:SetPoint("CENTER")
	b.swapMark:SetSize(ns.TILE * 1.8, ns.TILE * 1.8)
	b.swapMark:Hide()
	-- Nieuw item: WoW's eigen rand (UpdateNewItem in SetupItemButton), weg bij aanwijzen of als
	-- de tas dicht gaat. Geen eigen gloed meer (Johan, 2026-12-10: zo dicht mogelijk bij WoW).
	b.watch = CreateFrame("Frame", nil, b)
	b.watch:Hide()
	b.watch:SetScript("OnUpdate", function()
		if not CursorHasItem() or not b:IsMouseOver() then
			b.swapMark:Hide(); b.watch:Hide(); return
		end
		b.swapMark:Show()
	end)
	b:HookScript("OnEnter", function(self)
		if ReorderTarget(self) then self.watch:Show() end
	end)
	b:HookScript("OnLeave", function(self) self.swapMark:Hide(); self.watch:Hide() end)
	-- Rechtsklik op een tas: slim wisselen als alle tasvakken vol zijn (BagSwap.lua).
	-- Rechtsklik bij de mailbox of tijdens traden: alle stapels van dit vakje erin (Mail.lua).
	b:HookScript("PreClick", function(self, button)
		-- Onthouden voor de log als WoW daarna iets blokkeert (Start.lua, Blocked).
		-- Geen velden op de knop zelf zetten tijdens de klik: dat kan WoW als "taint" zien.
		local g = self.group
		ns.lastClick = { frame = self, combatMade = madeInCombat[self], id = g and g.itemID, bag = g and g.rep and g.rep.bag, slot = g and g.rep and g.rep.slot,
			button = tostring(button), shift = IsShiftKeyDown and IsShiftKeyDown() or false, t = GetTime() }
		-- Oppakken (klik zonder iets aan de muis) bij de bank: de rest volgt als het in de bank landt.
		if button == "LeftButton" and not CursorHasItem() and ns.BankPickup then
			pcall(ns.BankPickup, self.group, self:GetBagID(), self:GetID())
		end
		if button ~= "RightButton" then return end
		if ns.BagRightClick then pcall(ns.BagRightClick, self:GetBagID(), self:GetID()) end
		if ns.MailAttachRest then pcall(ns.MailAttachRest, self.group, self:GetBagID(), self:GetID()) end
		if ns.TradeAddRest then pcall(ns.TradeAddRest, self.group, self:GetBagID(), self:GetID()) end
	end)
	-- Slepen = ook oppakken.
	b:HookScript("OnDragStart", function(self)
		if ns.BankPickup then pcall(ns.BankPickup, self.group, self:GetBagID(), self:GetID()) end
	end)
	local origDrag = b:GetScript("OnReceiveDrag")
	b:SetScript("OnReceiveDrag", function(self, ...)
		if Reorder(self) then return end
		-- Iets van buiten je tassen (bijv. de bank, wat je aan hebt): op hetzelfde item = bij die
		-- stapel erbij (issue #15), anders naar een vrij vakje, niet ruilen.
		local id = CursorItemID()
		if id and not FromBags(id) then
			if self.group and self.group.itemID == id and ns.MergeCursorInto(id, self.group.rep) then return end
			if StoreCursorItem(true) then return end
		end
		if origDrag then return origDrag(self, ...) end
	end)
	-- Vanger voor een gesplitste stapel (zie SplitOnCursor): alleen zichtbaar zolang die aan de muis hangt.
	local c = CreateFrame("Button", nil, b)
	c:SetAllPoints(b)
	c:SetFrameLevel(b:GetFrameLevel() + 6)
	c:RegisterForClicks("LeftButtonUp")
	c:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	-- Volle tassen: op een stapel van hetzelfde item = er weer bij.
	local function catch()
		if SplitOnCursor() and not StoreCursorItem(true) then
			local id = CursorItemID()
			if not (b.group and b.group.itemID == id and ns.MergeCursorInto(id, b.group.rep)) then
				StoreCursorItem() -- geeft de melding "Inventory is full"
			end
		end
		CheckSplit()
	end
	c:SetScript("OnClick", catch)
	c:SetScript("OnReceiveDrag", catch)
	c:Hide()
	b.splitCatch = c
	-- WoW's splitsvenster roept owner:SplitStack(n) aan. Ook hier luisteren: als WoW de functie
	-- C_Container.SplitContainerItem al vóór CFB in een local had gezet, mist de hook hierboven hem.
	if type(b.SplitStack) == "function" then
		hooksecurefunc(b, "SplitStack", function(self) OnSplit(self:GetBagID(), self:GetID()) end)
	end
	b.multi = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	b.multi:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
	b.multi:SetTextColor(0.4, 0.85, 1)

	-- Een gewone knop bovenop de tegel, alleen zichtbaar in de verbergmodus.
	local o = CreateFrame("Button", nil, b)
	o:SetAllPoints(b)
	o:SetFrameLevel(b:GetFrameLevel() + 5)
	o:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	o.tex = o:CreateTexture(nil, "OVERLAY")
	o.tex:SetAllPoints(o)
	o.eye = o:CreateTexture(nil, "OVERLAY", nil, 2)
	o.eye:SetTexture("Interface\\Icons\\Spell_Shadow_EvilEye")
	o.eye:SetVertexColor(1, 0.18, 0.18)
	o.eye:SetSize(18, 18)
	o.eye:SetPoint("TOPRIGHT")
	o:SetScript("OnClick", function(self)
		local g = b.group
		if g then ns.SetHidden(g.itemID, not Hidden()[g.itemID]) end
	end)
	o:SetScript("OnEnter", function(self)
		local g = b.group
		if not g then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if g.link then GameTooltip:SetHyperlink(g.link) end
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(Hidden()[g.itemID] and T("CarefreeBag: click to show this item again") or T("CarefreeBag: click to hide this item"), GOLD[1], GOLD[2], GOLD[3])
		GameTooltip:Show()
	end)
	o:SetScript("OnLeave", function() GameTooltip:Hide() end)
	o:Hide()
	b.overlay = o
	ns.PrepareQuestClick(b)
	return b
end

local function GetItemButton()
	HookAHTooltip() -- pas bij het eerste gebruik (niet bij het klaarzetten), na de tooltips van andere addons
	usedItems = usedItems + 1
	local b = itemPool[usedItems]
	if not b then
		b = NewItemButton(usedItems)
		itemPool[usedItems] = b
	end
	return b
end

-- Rode vierkante knop zoals Blizzard die gebruikt (128-RedButton-...).
local function HasAtlas(a) return a and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(a) ~= nil end
local function SetRedKit(b, kit, fallback)
	if HasAtlas(kit) then
		b:SetNormalAtlas(kit)
		if HasAtlas(kit .. "-Pressed") then b:SetPushedAtlas(kit .. "-Pressed") end
		if HasAtlas(kit .. "-Highlight") then b:SetHighlightAtlas(kit .. "-Highlight", "ADD")
		else b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD") end
	elseif fallback then
		b:SetNormalTexture(fallback)
		b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	end
end
local function RedButton(parent, name, size, kit, fallback, iconAtlases)
	local b = CreateFrame("Button", name, parent)
	b:SetSize(size, size)
	SetRedKit(b, kit, fallback)
	if iconAtlases and HasAtlas(kit) then
		for _, a in ipairs(iconAtlases) do
			if HasAtlas(a) then
				b.icon = b:CreateTexture(nil, "OVERLAY")
				b.icon:SetAtlas(a)
				b.icon:SetSize(size * 0.6, size * 0.6)
				b.icon:SetPoint("CENTER", 0, 1)
				break
			end
		end
	end
	return b
end

ns.SetRedKit = SetRedKit

local MAIL_ICON = "|TInterface\\Minimap\\Tracking\\Mailbox:14:14|t"
function ns.MailIndicator(mode)
	if mode == "send" then return "|cff888888" .. T("Auto") .. "|r " .. MAIL_ICON end
	if mode == "attach" then return MAIL_ICON end
	return ""
end
local CHECK_ICON = "|TInterface\\Buttons\\UI-CheckBox-Check:14:14|t"

-- Keuzelijst: zelfde stijl overal; klik je ernaast, dan gaat hij dicht.
local menuCatcher
function ns.NewMenu(name, parent)
	local m = CreateFrame("Frame", name, parent or UIParent, "BackdropTemplate")
	m:SetFrameStrata("FULLSCREEN_DIALOG")
	m:SetClampedToScreen(true)
	if m.SetBackdrop then
		m:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
			insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		m:SetBackdropColor(0, 0, 0, 0.95)
	end
	m:SetScript("OnHide", function() if menuCatcher and menuCatcher.menu == m then menuCatcher:Hide() end end)
	m:Hide()
	return m
end
function ns.ShowMenu(m)
	if not menuCatcher then
		menuCatcher = CreateFrame("Button", "CarefreeBagMenuCatcher", UIParent)
		menuCatcher:SetAllPoints(UIParent)
		menuCatcher:SetFrameStrata("FULLSCREEN")
		menuCatcher:RegisterForClicks("AnyUp")
		menuCatcher:SetScript("OnClick", function(self)
			if self.menu then self.menu:Hide() end
			self:Hide()
		end)
		menuCatcher:Hide()
	end
	if menuCatcher.menu and menuCatcher.menu ~= m then menuCatcher.menu:Hide() end
	menuCatcher.menu = m
	menuCatcher:Show()
	m:Show()
end

-- Keuzemenu aan een knopje (▼): WoW's eigen menu (zoals rechtsklik op een speler), of ons
-- eigen menu als die er niet is. choices = { { text = "...", fn = function() end }, ... };
-- een regel zonder fn is een kopje. Gebruikt door QuestReminder.lua.
local choiceMenu
function ns.ActionDropdown(parent, width, choices)
	-- Forever en retail. De inhoud wordt steeds voor de huidige rij opgebouwd.
	if MenuUtil then
		local ok, dropdown = pcall(CreateFrame, "DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
		if ok and dropdown and dropdown.SetupMenu and dropdown.SetDefaultText then
			dropdown:SetWidth(width)
			dropdown:SetupMenu(function(_, root)
				for _, c in ipairs(choices()) do
					if c.divider and root.CreateDivider then root:CreateDivider() end
					root:CreateButton(c.text, c.fn)
				end
			end)
			return dropdown
		end
		if ok and dropdown then dropdown:Hide() end
	end
	-- Oudere clients zonder Blizzard_Menu.
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(width, 24)
	local arrow = b:CreateTexture(nil, "ARTWORK")
	arrow:SetSize(24, 24)
	arrow:SetPoint("RIGHT")
	arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
	local label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetPoint("RIGHT", arrow, "LEFT", -5, 0)
	b.SetDefaultText = function(_, text) label:SetText(text) end
	b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	b:SetScript("OnClick", function() ns.ChoiceMenu(b, nil, choices()) end)
	return b
end

function ns.ChoiceMenu(anchor, title, choices)
	if MenuUtil and MenuUtil.CreateContextMenu then
		local ok = pcall(MenuUtil.CreateContextMenu, anchor, function(_, root)
			if title then root:CreateTitle(title) end
			for _, c in ipairs(choices) do
				if c.divider and root.CreateDivider then root:CreateDivider() end
				if c.checked and root.CreateCheckbox then
					root:CreateCheckbox(c.text, c.checked, c.fn)
				elseif c.radio and root.CreateRadio then
					root:CreateRadio(c.text, c.radio, c.fn)
				elseif c.fn then root:CreateButton(c.text, function() c.fn() end) else root:CreateTitle(c.text) end
			end
		end)
		if ok then return end
	end
	if not choiceMenu then
		choiceMenu = ns.NewMenu("CarefreeBagChoiceMenu")
		choiceMenu.buttons = {}
		choiceMenu.title = choiceMenu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		choiceMenu.title:SetPoint("TOPLEFT", choiceMenu, "TOPLEFT", 10, -8)
	end
	local m = choiceMenu
	local y = -8
	m.title:SetText(title or "")
	if title then y = y - 16 end
	for i, c in ipairs(choices) do
		local b = m.buttons[i]
		if not b then
			b = CreateFrame("Button", nil, m)
			b:SetSize(200, 18)
			b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
			b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			b.label:SetPoint("LEFT", b, "LEFT", 6, 0)
			m.buttons[i] = b
		end
		if c.divider then y = y - 6 end
		local selected = c.checked or c.radio
		b.label:SetText(ns.MenuMark(selected and selected()) .. c.text)
		b:SetScript("OnClick", function() m:Hide(); if c.fn then c.fn() end end)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", m, "TOPLEFT", 6, y)
		b:Show()
		y = y - 18
	end
	for i = #choices + 1, #m.buttons do m.buttons[i]:Hide() end
	m:SetSize(212, -y + 8)
	m:ClearAllPoints()
	m:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
	ns.ShowMenu(m)
end

-- Keuzelijstje voor sorteren (één lijstje, gedeeld door alle groepen).
local sortMenu
function ns.MenuMark(on) return on and (CHECK_ICON .. " ") or "" end

function ns.OpenSortMenu(anchor, sec)
	if not sec then return end
	if not sortMenu then
		sortMenu = ns.NewMenu("CarefreeBagSortMenu")
		sortMenu:SetSize(180, #SORTS * 22 + 8)
		sortMenu.buttons = {}
		for i, m in ipairs(SORTS) do
			local b = ns.MakeButton(sortMenu, "", 170)
			b:SetPoint("TOP", sortMenu, "TOP", 0, -4 - (i - 1) * 22)
			b.mode = m
			b:SetScript("OnClick", function(self)
				CS().sort = CS().sort or {}
				CS().sort[sortMenu.sec.key] = self.mode
				Log("sort " .. sortMenu.sec.key .. ": " .. self.mode)
				sortMenu:Hide()
				ns.ResetOrder(); ns.Refresh()
			end)
			b:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:AddLine(T(SORT_NAME[self.mode]))
				GameTooltip:AddLine(T(SORT_TIP[self.mode]), 1, 1, 1, true)
				GameTooltip:Show()
			end)
			b:SetScript("OnLeave", function() GameTooltip:Hide() end)
			sortMenu.buttons[i] = b
		end
		ns.main:HookScript("OnHide", function() sortMenu:Hide() end)
	end
	sortMenu.sec = sec
	local cur = SortMode(sec)
	for _, b in ipairs(sortMenu.buttons) do
		-- de huidige keuze met een vinkje
		b:SetText((b.mode == cur and (CHECK_ICON .. " ") or "") .. T(SORT_NAME[b.mode]))
	end
	sortMenu:ClearAllPoints()
	sortMenu:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
	ns.ShowMenu(sortMenu)
end

local function DragBags(frame)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function() ns.main:StartMoving() end)
	frame:SetScript("OnDragStop", function() ns.main:StopMovingOrSizing(); ns.SavePos() end)
end

-- De oude 'collapsed' is de balk onderaan. Inklappen in de tas staat daar los van.
local function SetFolded(key, folded)
	local ch = CS()
	ch.folded = ch.folded or {}
	ch.folded[key] = folded or nil
	ns.Log("category " .. key .. (folded and " folded" or " expanded"))
	ns.main.foldChanged = true
	ns.Refresh()
end

local function MarkMode(b)
	b.off = b:CreateTexture(nil, "OVERLAY")
	b.off:SetAllPoints()
	b.off:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-LeaveItem-Transparent")
	b.ask = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	b.ask:SetPoint("BOTTOMRIGHT", 3, -2)
	b.ask:SetText("|cffffd100?|r")
	b.auto = b:CreateTexture(nil, "OVERLAY")
	b.auto:SetSize(13, 13)
	b.auto:SetPoint("BOTTOMRIGHT", 4, -3)
	b.auto:SetTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
	b.auto:SetVertexColor(0.25, 1, 0.25)
end

local function Status(b, visible, mode)
	b:SetShown(visible and true or false)
	b.auto:SetShown(visible and (mode == "send" or mode == "auto"))
	b.ask:SetShown(visible and (mode == "attach" or mode == "ask"))
	b.off:SetShown(visible and (mode == "manual" or mode == "off"))
end

local function Arrow(parent, direction)
	local b = CreateFrame("Button", nil, parent)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	for i = 0, 4 do
		local t = b:CreateTexture(nil, "ARTWORK")
		t:SetColorTexture(1, 0.82, 0, 1)
		t:SetSize(2*i+1, 1.5)
		t:SetPoint("CENTER", 0, direction*(i-2))
	end
	b:SetScript("OnClick", function() ns.StepCategory(parent.key, direction) end)
	ns.Tooltip(b, direction < 0 and T("Move up") or T("Move down"))
	return b
end

local function EdgeFade(edge, active)
	edge.goal = active and 1 or 0
	edge:SetBackdropBorderColor(unpack(ns.palette[style.gold]))
	edge:Show()
	edge:SetScript("OnUpdate", function(self, dt)
		local step = dt * 1000 / math.max(1, style.edgeTime)
		self.level = math.min(1, math.max(0, self.level + (self.goal == 1 and step or -step)))
		self:SetAlpha(self.level * style.intensity / 100)
		if self.goal == self.level then
			self:SetScript("OnUpdate", nil)
			if self.level == 0 then self:Hide() end
		end
	end)
end

local hoveredHeader
local function HeaderButtons(h, hover)
	hover = hover and not ns.dragKey
	h.toggle:SetShown(hover and not showHidden and not h.dragging and not h.temporary)
	Status(h.mail, hover and h.mailMode, h.mailMode)
	Status(h.bank, hover and h.hasBank, h.bankMode)
	h.up:SetShown(hover and ns.DragSections() ~= nil)
	h.down:SetShown(hover and ns.DragSections() ~= nil)
	EdgeFade(h.edge, hover)
	h.sort:SetShown(hover and h.key ~= "hidden" and h.key ~= "keys" or false)
	if not hover then h.edit:Hide()
	elseif h.iconButton:IsMouseOver() then h.edit:Show() end
end

local function HoverHeader(h)
	if h and (h.dragging or GetCursorInfo()) then h = nil end
	if h == hoveredHeader then return end
	if hoveredHeader then HeaderButtons(hoveredHeader, false) end
	hoveredHeader = h
	if h then HeaderButtons(h, true) end
end

-- Eén controle voor de zichtbare tas. Het gebied vangt zelf geen klikken af.
local function CheckHeader(scroll)
	if not ns.dragKey and scroll:IsMouseOver() and not GetCursorInfo() then
		if hoveredHeader and hoveredHeader.area:IsMouseOver() then return end
		for i = 1, usedHeaders do
			local h = headerPool[i]
			if h.area:IsMouseOver() then HoverHeader(h); return end
		end
	end
	HoverHeader(nil)
end

local function GetHeader()
	usedHeaders = usedHeaders + 1
	local h = headerPool[usedHeaders]
	if not h then
		h = CreateFrame("Frame", nil, ns.main.content)
		h:SetSize(200, 16)
		h.area = CreateFrame("Frame", nil, h)
		h.area:EnableMouse(false)
		h.area:SetPoint("TOPLEFT", h, "TOPLEFT", 0, 3)
		h.area:SetPoint("TOPRIGHT", h, "TOPRIGHT", 0, 3)
		DragBags(h)
		h.edge = CreateFrame("Frame", nil, h, "BackdropTemplate")
		h.edge:EnableMouse(false)
		h.edge:SetFrameLevel(h:GetFrameLevel()+6)
		h.edge:SetBackdrop({edgeFile="Interface\\Tooltips\\UI-Tooltip-Border", edgeSize=11})
		h.edge:SetPoint("TOPLEFT", h, "TOPLEFT", -1, 4)
		h.edge:SetPoint("TOPRIGHT", h, "TOPRIGHT", 1, 4)
		h.edge.level = 0
		h.edge:SetAlpha(0)
		h.title = CreateFrame("Button", nil, h)
		h.title:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		ns.HoldCategory(h.title, function() return h.sec end)
		h.title:SetScript("OnClick", function(self, button)
			if self.held then return end
			if CursorHasItem() then
				if h.sec.plus then ns.DropOn(h.key) end
			elseif button == "RightButton" then ns.CategoryMenu(self, h.sec)
			elseif not showHidden and not h.temporary then SetFolded(h.key, not CS().folded[h.key]) end
		end)
		h.slots = CreateFrame("Frame", nil, h)
		h.slots:EnableMouse(true)
		h.num = h.slots:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		h.num:SetPoint("CENTER")
		h.slots:SetPoint("LEFT", h.title, "RIGHT", 4, 0)
		h.slots:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddLine(T("Bag slots used: %d"):format(h.sec.occupied))
			GameTooltip:AddLine(T("Each stack uses one slot, even when stacks share an icon."), 1, 1, 1, true)
			GameTooltip:Show()
		end)
		h.slots:SetScript("OnLeave", function() GameTooltip:Hide() end)
		h.iconButton = CreateFrame("Button", nil, h)
		h.iconButton:SetSize(15, 15)
		h.iconButton:SetPoint("LEFT", h, "LEFT", 15 + style.minusGap, 0)
		h.icon = h.iconButton:CreateTexture(nil, "ARTWORK")
		h.icon:SetAllPoints()
		h.edit = h.iconButton:CreateTexture(nil, "OVERLAY")
		h.edit:SetAllPoints()
		h.edit:SetTexture("Interface\\Icons\\INV_Feather_02")
		h.edit:Hide()
		h.iconButton:SetScript("OnEnter", function()
			if not h.dragging and not GetCursorInfo() then h.edit:Show() end
		end)
		h.iconButton:SetScript("OnLeave", function() h.edit:Hide() end)
		h.iconButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		h.iconButton:SetScript("OnClick", function(self, button)
			if CursorHasItem() then
				if h.sec.plus then ns.DropOn(h.key) end
			elseif button == "RightButton" then ns.CategoryMenu(self, h.sec)
			else ns.ShowIconPicker(self, h.key) end
		end)
		h.iconButton:SetScript("OnReceiveDrag", function() if h.sec.plus then ns.DropOn(h.key) end end)
		h:SetScript("OnReceiveDrag", function(self)
			if self.sec and self.sec.plus then ns.DropOn(self.key) end
		end)
		h:SetScript("OnMouseUp", function(self, button)
			if button == "RightButton" and self.sec then ns.CategoryMenu(self, self.sec) end
			if button == "LeftButton" and CursorHasItem() and self.sec.plus then ns.DropOn(self.key) end
		end)
		-- De kop blijft in de tas staan.
		h.toggle = RedButton(h, nil, 15, "128-redbutton-minus", "Interface\\Buttons\\UI-MinusButton-Up")
		h.toggle:SetPoint("LEFT", h, "LEFT", 0, 0)
		h.toggle:SetScript("OnClick", function()
			if h.key and not GetCursorInfo() then SetFolded(h.key, not CS().folded[h.key]) end
		end)
		h.fs = h.title:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		h.fs:SetPoint("LEFT", h.title, "LEFT")
		h.fs:SetJustifyH("LEFT")
		h.fs:SetWordWrap(false)
		h.SetText = function(self, t) self.fs:SetText(t) end
		h.mail = CreateFrame("Button", nil, h)
		h.mail:SetSize(16, 16)
		h.mail:SetPoint("LEFT", h.slots, "RIGHT", 6, 0)
		h.mail:SetNormalTexture("Interface\\Minimap\\Tracking\\Mailbox")
		h.mail:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		MarkMode(h.mail)
		h.bank = CreateFrame("Button", nil, h)
		h.bank:SetNormalTexture("Interface\\Minimap\\Tracking\\Banker")
		h.bank:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		MarkMode(h.bank)
		h.bank:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		h.bank:SetScript("OnClick", function(self) ns.BankMenu(self, h.key) end)
		h.bank:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddLine(T("Bank transfer") .. " - " .. ns.BankLabel(h.bankMode))
			GameTooltip:AddLine(T("Click for transfer options."), 1, 1, 1)
			GameTooltip:Show()
		end)
		h.bank:SetScript("OnLeave", function() GameTooltip:Hide() end)
		h.mail:SetScript("OnClick", function()
			if not CursorHasItem() then ns.EditGroupMail(h.key) end
		end)
		h.mail:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			local name = ns.MailRecipient(h.key)
			GameTooltip:AddLine(T("Set up automatic mailing"))
			if name ~= "" then GameTooltip:AddLine(ns.MailModeLabel(h.key) .. " > " .. name) end
			GameTooltip:AddLine(T("Click to choose a recipient and mailing options."), 1, 1, 1, true)
			GameTooltip:Show()
		end)
		h.mail:SetScript("OnLeave", function() GameTooltip:Hide() end)
		-- Sorteerknop rechts: klik = volgende manier van sorteren
		h.sort = CreateFrame("Button", nil, h)
		h.sort:SetSize(15, 15)
		h.sort:SetPoint("RIGHT", h, "RIGHT", 0, 0)
		h.sort:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		local function stroke(x, y, w, height)
			local t = h.sort:CreateTexture(nil, "ARTWORK")
			t:SetColorTexture(1, 0.82, 0, 1)
			t:SetPoint("TOPLEFT", x, -y)
			t:SetSize(w, height)
		end
		for i=0,2 do stroke(0, 3+i*4, 10-i*3, 2) end
		stroke(12, 3, 1.5, 9)
		for i=0,2 do stroke(10+i, 11+i, 6-2*i, 1) end
		h.up, h.down = Arrow(h, -1), Arrow(h, 1)
		h.down:SetPoint("RIGHT", h.sort, "LEFT", -3, 0)
		h.up:SetPoint("RIGHT", h.down, "LEFT", -2, 0)
		h.sort:SetScript("OnClick", function(self) ns.OpenSortMenu(self, h.sec) end)
		h.sort:SetScript("OnEnter", function(self)
			if not h.sec then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddLine(T("Sort items"))
			GameTooltip:AddLine(T("Click for sorting options."), 1, 1, 1)
			GameTooltip:Show()
		end)
		h.sort:SetScript("OnLeave", function() GameTooltip:Hide() end)
		local function Hover() HoverHeader(h) end
		h:SetScript("OnEnter", Hover)
		h.iconButton:HookScript("OnEnter", Hover)
		h.mail:HookScript("OnEnter", Hover)
		headerPool[usedHeaders] = h
	end
	h:Show()
	return h
end

-- Ook na het verwijderen van de eerste eigen groep de uitleg niet herhalen.
local function RememberGroup(id, sectionKey, rule)
	if sectionKey == "hidden" then
		Hidden()[id] = true
		return
	end
	local ch = CharEntry()
	local assign = Assign()
	local first = ch and not ch.groupHintSeen and not next(assign)
	Hidden()[id] = nil
	assign[rule or id] = sectionKey
	if ch then ch.groupHintSeen = true end
	if first then
		Print(T("Got it! I'll remember where you want this item."))
		Log("first group assignment confirmed")
	end
end

local function FinishDrop(id, sectionKey, source, items)
	local rule
	if source and source.maxStack == 1 and sectionKey ~= "hidden" then
		local key = source.copyKey
		if Assign()[key] then rule = key end
		for _, e in ipairs(items) do
			if e ~= source and e.itemID == id then
				if not key or key == e.copyKey then
					Log("drop skipped: indistinguishable copies of " .. id)
					return
				end
				rule = key
			end
		end
	end
	RememberGroup(id, sectionKey, rule)
	Log("dropped " .. id .. " -> " .. sectionKey .. (rule and " (one copy)" or ""))
	if ns.StatsCount then ns.StatsCount("dr") end -- gebruiksstatistieken (Stats.lua)
	-- Bij open bank naar To Bank gesleept: meteen wegzetten (#32)
	if sectionKey == "toBank" and ns.bankOpen and ns.BankMoveSoon then ns.BankMoveSoon("dropped") end
	-- Niet opnieuw sorteren (Johan, 2026-11-21): het item komt achteraan in de groep waar je
	-- het losliet, de rest blijft staan. Netjes sorteren gebeurt pas bij het weer openen.
	-- Stond het deze keer al eerder in die groep, dan ook achteraan (niet op zijn oude plek).
	local order = frozen[sectionKey]
	if order then
		for i = #order, 1, -1 do if order[i].id == id then table.remove(order, i) end end
	end
	ns.Refresh()
end

function ns.DropOn(sectionKey)
	local id = CursorItemID()
	if not id then return end
	local source = FromBags(id)
	if source and source.key and sectionKey ~= "hidden" then
		ClearCursor() -- de sleutelring blijft leidend
	elseif SplitOnCursor() or not source then
		-- Een uitgeruste tas wordt in stappen leeggemaakt. Pas bij succes indelen.
		if not StoreCursorItem(false, function(bag, slot)
			local items = Scan()
			for _, e in ipairs(items) do
				if e.bag == bag and e.slot == slot and e.itemID == id then
					return FinishDrop(id, sectionKey, e, items)
				end
			end
			Log("drop skipped: stored item not found " .. id)
		end) then ClearCursor() end
	else
		ClearCursor()
		FinishDrop(id, sectionKey, source, lastItems)
	end
	CheckSplit()
	ns.Refresh()
end

-- Dezelfde gouden rand bij uitklappen en bij een geldig sleepdoel.
local function GroupBorder(parent)
	local edge = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	edge:EnableMouse(false)
	edge:SetFrameLevel(parent:GetFrameLevel() + 6)
	edge:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 })
	edge:SetBackdropBorderColor(1, 0.77, 0.24, 1)
	edge:Hide()
	return edge
end

local pendingDrop
local function StopOpening(t)
	if pendingDrop and (not t or t == pendingDrop) then
		pendingDrop:SetScript("OnUpdate", nil)
		pendingDrop = nil
	end
end

local function NewDropArea(h)
	local t = CreateFrame("Button", nil, ns.main.content)
	t:RegisterForClicks("LeftButtonUp")
	t:SetPoint("TOPLEFT", h, "TOPLEFT", 0, 3)
	t:SetPoint("TOPRIGHT", h, "TOPRIGHT", 0, 3)
	t.text = t:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	t.text:SetPoint("LEFT", h, "LEFT", 2, 0)
	t.text:SetText("+")
	t.text:SetTextColor(0.8, 0.72, 0.48)
	t.edge = GroupBorder(t)
	t.edge:SetPoint("TOPLEFT", -1, 3)
	t.edge:SetPoint("BOTTOMRIGHT", 1, 1)
	local function drop(self)
		StopOpening()
		ns.DropOn(self.section)
	end
	t:SetScript("OnReceiveDrag", drop)
	t:SetScript("OnClick", drop)
	t:SetScript("OnEnter", function(self)
		if not CursorHasItem() then return end
		StopOpening()
		if h.folded then
			local key, id, age = self.section, CursorItemID(), 0
			pendingDrop = self
			self:SetScript("OnUpdate", function(target, elapsed)
				if not id or CursorItemID() ~= id or not h.folded or h.key ~= key then
					StopOpening(target)
					return
				end
				age = age + elapsed
				if age >= style.hover / 1000 then
					StopOpening(target)
					SetFolded(key, false)
				end
			end)
		end
		self.edge:Show()
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(self.tipTitle)
		GameTooltip:AddLine(h.sec.tip, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	local function leave(self)
		StopOpening(self)
		self.edge:Hide()
		if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
	end
	t:SetScript("OnLeave", leave)
	t:SetScript("OnHide", leave)
	t:Hide()
	return t
end

-- Vrije vakjes: liever een gewone tas dan een speciale (quiver, herb bag).
local function FirstFreeSlot()
	local id = CursorItemID()
	local itemFam = 0
	if id and C_Item.GetItemFamily then
		local okI, fam = pcall(C_Item.GetItemFamily, id)
		if okI and fam then itemFam = fam end
	end
	local isReagent = false
	if id and C_Item.GetItemInfo then
		local okR, r = pcall(function() return select(17, C_Item.GetItemInfo(id)) end)
		isReagent = okR and r and true or false
	end
	local best
	for _, f in ipairs(lastFree) do
		if f.reagent then
			-- reagent-tas: alleen crafting reagents passen erin, en dan alleen als laatste keus
			if isReagent then best = best or f end
		else
			local okF, _, family = pcall(C_Container.GetContainerNumFreeSlots, f.bag)
			family = okF and family or 0
			if family == 0 then return f end
			-- beroepstas: alleen als het item erin past
			if bit and bit.band and itemFam ~= 0 and bit.band(itemFam, family) ~= 0 then best = best or f end
		end
	end
	return best
end

-- Item op de cursor in een vrij vakje leggen. Geen plek: melding (behalve als quiet).
StoreCursorItem = function(quiet, onStored)
	if not CursorHasItem() then return false end
	-- een tas uit de tassenbalk: eerst leeghalen, dan uitdoen (BagSwap.lua)
	if ns.BagUnequip and ns.BagUnequip(onStored) then return true end
	local f = FirstFreeSlot()
	if not f then
		if not quiet and UIErrorsFrame and ERR_INV_FULL then pcall(UIErrorsFrame.AddMessage, UIErrorsFrame, ERR_INV_FULL, 1, 0.1, 0.1) end
		return false
	end
	local id = CursorItemID()
	C_Container.PickupContainerItem(f.bag, f.slot)
	if CursorHasItem() then
		Log("cursor item not stored: " .. tostring(id))
		-- Bij gewone itemklikken is de poging afgehandeld. Geen tweede ruil starten.
		return not onStored
	end
	Log("stored cursor item " .. tostring(id) .. " in " .. f.bag .. ":" .. f.slot)
	if onStored then onStored(f.bag, f.slot) end
	return true
end

-- Bank open en het item op de cursor komt uit de bank: welk bankvakje (dat staat op slot)?
local function BankSource(id)
	if not ns.bankOpen or not ns.BankBags then return nil end
	for _, bag in ipairs(ns.BankBags()) do
		for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.itemID == id and info.isLocked then return { bag = bag, slot = slot } end
		end
	end
end

-- Een stapel van dit item in je tassen met plek (vers uitgelezen).
local function BagStackWithRoom(id)
	for _, e in ipairs(ns.Scan()) do
		if e.itemID == id and not e.key and (e.maxStack or 1) > 1 and (e.count or 1) < (e.maxStack or 1)
			and not (e.info and e.info.isLocked) then return e end
	end
end

-- Paste niet alles bij de stapel (bijv. 3 op een stapel van 4 met max 5)? Dan de rest ook naar je
-- tassen: eerst bij een andere stapel met plek, anders één vrij vakje (zo hooguit één stapel erbij).
-- WoW laat de rest op de cursor of in het bankvakje; allebei afhandelen. Even wachten per stap.
local function PlaceRest(id, src, tries)
	if tries <= 0 then return end
	C_Timer.After(0.3, function()
		if CursorHasItem() then
			if CursorItemID() ~= id then return end
		else
			if not src or not ns.bankOpen then return end
			local info = C_Container.GetContainerItemInfo(src.bag, src.slot)
			if not (info and info.itemID == id) then return end -- alles is mee
			if info.isLocked then PlaceRest(id, src, tries - 1); return end
			C_Container.PickupContainerItem(src.bag, src.slot)
		end
		local e = BagStackWithRoom(id)
		if e then
			Log("rest of " .. id .. " -> stack " .. e.bag .. ":" .. e.slot)
			C_Container.PickupContainerItem(e.bag, e.slot)
			PlaceRest(id, src, tries - 1)
		elseif not StoreCursorItem() then
			ClearCursor() -- geen plek: terug waar het vandaan kwam
		end
	end)
end

-- Item op de cursor bij een stapel van hetzelfde item leggen (zoals WoW zelf doet als je het op
-- een stapel laat vallen). Eerst de stapel van het vakje (`prefer`), anders een andere met plek.
-- Past niet alles, dan gaat de rest daarna ook naar je tassen (PlaceRest). Geen stapel met plek: false.
function ns.MergeCursorInto(id, prefer)
	local function room(e)
		return e and e.itemID == id and (e.maxStack or 1) > 1 and (e.count or 1) < (e.maxStack or 1)
	end
	local target = room(prefer) and prefer or nil
	if not target then
		for _, e in ipairs(lastItems) do
			if room(e) and not e.key then target = e; break end
		end
	end
	if not target then return false end
	local src = BankSource(id)
	Log("merged cursor item " .. id .. " into " .. target.bag .. ":" .. target.slot)
	C_Container.PickupContainerItem(target.bag, target.slot)
	PlaceRest(id, src, 4)
	return true
end

-- Ergens op het venster (achtergrond, vulbalk) laten vallen.
local function DropAnywhere()
	local id = CursorItemID()
	if id and Loose(id) then StoreCursorItem() end
	CheckSplit()
end

-- Per tas een onzichtbaar ouder-frame met SetID(tas). WoW's knop leest de tas dan zelf via
-- GetParent():GetID(). Nooit b:SetBagID(): dat zet een Lua-veld vanuit onze code, en dan
-- blokkeert WoW het gebruiken van sommige items (bijv. een questitem op een voorwerp in de wereld:
-- ADDON_ACTION_FORBIDDEN UseContainerItem, Johan 2026-11-22). Zo doen andere tassen-addons het ook.
local function BagParent(bag, content)
	content = content or ns.main.content
	content.bagParents = content.bagParents or {}
	local bagParents = content.bagParents
	local p = bagParents[bag]
	if not p then
		p = CreateFrame("Frame", nil, content)
		p:SetAllPoints(content)
		p:SetID(bag)
		bagParents[bag] = p
	end
	return p
end

function ns.MatchesBagSearch(g)
	return ns.searchText == "" or (g.name or ""):lower():find(ns.searchText, 1, true) ~= nil
end

local function SetupItemButton(b, g, content)
	local e = g.rep
	local info = e.info
	b.group = g
	local parent = BagParent(e.bag, content)
	if b:GetParent() ~= parent then b:SetParent(parent) end
	b:SetID(e.slot)
	pcall(ClearItemButtonOverlay, b)
	pcall(b.SetHasItem, b, info.iconFileID)
	SetItemButtonTexture(b, info.iconFileID)
	pcall(SetItemButtonQuality, b, info.quality, info.hyperlink, false, info.isBound)
	SetItemButtonCount(b, g.count)
	ns.SetBadge(b, g)
	-- Het getal op het vakje is alles bij elkaar (bijv. 60), maar splitsen kan alleen binnen
	-- één stapel: WoW's splitsvenster leest b.count, dus dat is het echte aantal van de stapel.
	-- Hier zetten (bij het bijwerken), niet meer tijdens de klik (PreClick): minder kans op taint.
	b.count = e.count
	SetItemButtonDesaturated(b, info.isLocked)
	if ns.StockBadge then pcall(ns.StockBadge, b, g) end -- "Keep N" (Stock.lua)
	pcall(b.UpdateNewItem, b, info.quality) -- WoW's eigen "nieuw"-rand
	-- quest-items: "!" + blauwe gloed (start een quest), "?" (niet in je questlog). QuestItems.lua.
	if ns.QuestMark then pcall(ns.QuestMark, b, g) end
	pcall(b.UpdateJunkItem, b, info.quality, info.hasNoValue)
	pcall(b.UpdateCooldown, b, info.iconFileID)
	local match = ns.MatchesBagSearch(g)
	if b.SetMatchesSearch then pcall(b.SetMatchesSearch, b, match) end
	b:SetAlpha(match and 1 or 0.3)
	if #g.slots > 1 then
		b.multi:SetText(#g.slots .. "x")
		b.multi:Show()
	else
		b.multi:Hide()
	end
	if showHidden then
		local hidden = Hidden()[g.itemID]
		b.overlay.eye:SetShown(hidden and true or false)
		b.overlay.tex:SetColorTexture(0.6, 0, 0, hidden and 0.35 or 0)
		b.overlay:Show()
	else
		b.overlay:Hide()
	end
	ns.UpdateQuestClick(b)
	b:Show()
end

ns.BLUE = "|cff66ccff"

-- Volgorde van alle groepen (eigen categorieën + vaste groepen), aanpasbaar in de opties.
ns.FIXED = { quest = true, keys = true, toBank = true, boe = true, grey = true, other = true }

function ns.FixOrder()
	CS().order = CS().order or {}
	local seen, clean = {}, {}
	for _, k in ipairs(CS().order) do
		if not seen[k] and (ns.FIXED[k] or CatByKey(k)) then clean[#clean + 1] = k; seen[k] = true end
	end
	-- Ontbrekende eigen categorieën: na de laatste eigen categorie (of bovenaan).
	for _, c in ipairs(CS().cats) do
		if not seen[c.key] then
			local pos = 0
			for idx, k in ipairs(clean) do if not ns.FIXED[k] then pos = idx end end
			table.insert(clean, pos + 1, c.key)
			seen[c.key] = true
		end
	end
	for _, k in ipairs({ "quest", "keys", "toBank", "boe", "grey", "other" }) do
		if not seen[k] then
			-- nieuwe vaste groep (To Bank, #32): vóór Other, niet helemaal onderaan
			local pos = #clean + 1
			for idx, o in ipairs(clean) do if o == "other" then pos = idx end end
			table.insert(clean, pos, k)
			seen[k] = true
		end
	end
	local ch = CS()
	if not ch.keysLastDone then
		for i, k in ipairs(clean) do
			if k == "keys" then table.remove(clean, i); break end
		end
		clean[#clean + 1] = "keys"
		ch.keysLastDone = true
	end
	ch.order = clean
	return clean
end

local function FixedSection(key)
	if key ~= "other" and not On(key) then return nil end
	if key == "quest" then
		return { key = "quest", title = T("Quest"), plus = true, fixed = true,
			tip = T("Drop an item: it goes here from now on.") }
	elseif key == "keys" then
		return { key = "keys", title = T("Keys"), plus = false, fixed = true }
	elseif key == "toBank" then
		return { key = "toBank", dropName = T("To Bank"), title = T("To Bank") .. (ns.BankMode("toBank") ~= "off" and "" or ("  |cff888888(" .. T("moving is off") .. ")|r")), plus = true, fixed = true,
			tip = T("Drop an item: it goes here from now on.") }
	elseif key == "boe" then
		return { key = "boe", title = "BoE", mailTo = (ns.DB.boeMail ~= "" and ns.DB.boeMail or nil), plus = true, fixed = true,
			tip = T("Drop an item: it goes here from now on.") }
	elseif key == "grey" then
		return { key = "grey", dropName = "Auto Sell", title = "Auto Sell" .. ((ns.DB.autoSell or not ns.DB.autoSellAsked) and "" or ("  |cff888888(" .. T("selling is off") .. ")|r")), plus = true, byValue = true, fixed = true,
			tip = T("Drop an item: it goes here from now on.") }
	elseif key == "other" then
		return { key = "other", title = T("Other"), plus = true, fixed = true,
			tip = T("Drop an item: it goes here from now on.") }
	end
end

function ns.SectionList()
	local list = {}
	for _, key in ipairs(ns.FixOrder()) do
		if ns.FIXED[key] then
			local sec = FixedSection(key)
			if sec then list[#list + 1] = sec end
		else
			local c = CatByKey(key)
			local title = c.name
			list[#list + 1] = { key = c.key, title = title, plus = true, byValue = (c.mailTo and c.mailTo ~= "") and "ah" or nil,
				mailTo = (c.mailTo and c.mailTo ~= "") and c.mailTo or nil,
				tip = T("Drop an item: it goes here from now on.") }
		end
	end
	if showHidden then
		table.insert(list, 1, { key = "hidden", title = T("Hidden"), plus = true, fixed = true,
			tip = T("Drop an item to hide it.") })
	end
	return list
end


local function StripColors(t)
	return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- Stap 1: items groeperen per sectie (en per item als stapels samengevoegd worden).
-- Geeft { [sectie] = { groups = {...}, byKey = {...} } } en het aantal verborgen items.
local function GroupItems(items)
	local bySection, hiddenCount = {}, 0
	local together = ns.DB.merge and ns.StacksTogether() -- uit = elke stapel een eigen vakje (#34)
	for _, e in ipairs(items) do
		local sec = SectionOf(e)
		if sec == "hidden" then hiddenCount = hiddenCount + 1 end
		local s = bySection[sec]
		if not s then
			local c = CatByKey(sec)
			s = { occupied = 0, groups = {}, byKey = {}, mail = c and c.mailTo and c.mailTo ~= "" }
			bySection[sec] = s
		end
		-- zelf gesplitst: elke stapel een eigen vakje, zodat je er één kunt handelen, banken of veilen
		s.occupied = s.occupied + 1
		local apart = ns.splitKeep[e.itemID]
		local key = (together and e.maxStack > 1 and not apart) and ("i" .. e.itemID) or ("s" .. e.bag .. ":" .. e.slot)
		local g = s.byKey[key]
		if not g then
			g = { key = key, slots = {}, count = 0, quality = e.quality, name = e.name, link = e.link, itemID = e.itemID, price = e.price, value = 0, ahValue = 0 }
			s.byKey[key] = g
			s.groups[#s.groups + 1] = g
		end
		g.slots[#g.slots + 1] = e
		g.count = g.count + e.count
		g.value = g.value + (e.price or 0) * e.count
		if s.mail then
			-- AH-waarde van de hele stapel; niet te veilen of geen AH-prijs bekend = vendorprijs.
			g.ahValue = g.ahValue + ((not ns.NoAH(e) and AHPrice(e.link)) or e.price or 0) * e.count
		end
		-- Het vakje wijst naar de grootste stapel: dan werkt Shift-klik (splitsen) altijd zoals in
		-- WoW zelf, ook als WoW de Shift bij de eerste klik vanuit een ander venster niet doorgeeft.
		if not g.rep or e.count > g.rep.count then g.rep = e end
	end
	return bySection, hiddenCount
end

-- Stap 2: bijhouden wat nieuw is.
-- Nieuwste als laatst: onthoud wanneer een item voor het eerst in je tassen kwam.
-- Knipperen: erbij geloot terwijl het venster open is = meer dan de laagste stand sinds openen
-- (een drankje drinken en er daarna één looten telt ook als nieuw).
local function TrackNew(items)
	local ch, now, present = CharData(), (time and time()) or 0, {}
	for _, e in ipairs(items) do
		present[e.itemID] = true
		if not ch.seen[e.itemID] then ch.seen[e.itemID] = now end
	end
	for id in pairs(ch.seen) do if not present[id] then ch.seen[id] = nil end end
end

-- Stap 3a: de groepen van één sectie sorteren zoals gekozen (waarde, nieuwste, handmatig).
local function SortGroups(sec, groups)
	if #groups < 2 then return end
	local field = (sec.byValue == "ah") and "ahValue" or "value"
	local mode = SortMode(sec)
	local ch = CharData()
	local function newer(a, b)
		local ta, tb = ch.seen[a.itemID] or 0, ch.seen[b.itemID] or 0
		if ta ~= tb then return ta < tb end
		return a.name < b.name
	end
	if mode == "value" then
		table.sort(groups, function(a, b)
			if a[field] ~= b[field] then return a[field] > b[field] end
			return a.name < b.name
		end)
	elseif mode == "manual" then
		local pos = {}
		for i, id in ipairs(ch.manual[sec.key] or {}) do pos[id] = pos[id] or i end
		table.sort(groups, function(a, b)
			local pa, pb = pos[a.itemID], pos[b.itemID]
			if pa and pb then if pa ~= pb then return pa < pb end return a.key < b.key end
			if pa or pb then return pa ~= nil end
			return newer(a, b)
		end)
	else
		table.sort(groups, newer)
	end
end

-- Stap 3b: zolang het venster open is blijft de volgorde staan (niets verspringt).
-- Wat op is valt weg en de rest schuift op (issue #6); wat nieuw is komt achteraan.
local function FrozenCells(sec, s, groups)
	local cells = {}
	local order = frozen[sec.key]
	if not order then
		order = {}
		for _, g in ipairs(groups) do cells[#cells + 1] = g; order[#order + 1] = { key = g.key, id = g.itemID } end
		frozen[sec.key] = order
		return cells
	end
	local byKey = s and s.byKey or {}
	local known, used, kept = {}, {}, {}
	for _, o in ipairs(order) do known[o.key] = true end
	for _, o in ipairs(order) do
		local g = byKey[o.key]
		if not g then
			-- sleutel veranderd (stapel gesplitst of weer samen): zelfde item op dezelfde plek
			for _, n in ipairs(groups) do
				if n.itemID == o.id and not used[n.key] and not known[n.key] then g = n; break end
			end
		end
		if g and not used[g.key] then
			cells[#cells + 1] = g; used[g.key] = true
			kept[#kept + 1] = { key = g.key, id = g.itemID } -- vak kan een ander item hebben gekregen
		elseif not g then
			kept[#kept + 1] = o -- even weg: houdt zijn plek
		end
	end
	-- Nieuw: naast een ander vakje van hetzelfde item (de tweede stapel), anders achteraan.
	local function after(list, id)
		for i = #list, 1, -1 do
			if (list[i].id or list[i].itemID) == id then return i + 1 end
		end
		return #list + 1
	end
	for _, g in ipairs(groups) do
		if not used[g.key] then
			table.insert(cells, after(cells, g.itemID), g)
			table.insert(kept, after(kept, g.itemID), { key = g.key, id = g.itemID })
		end
	end
	frozen[sec.key] = kept
	return cells
end

-- Zoekresultaten openen tijdelijk. De opgeslagen volgorde en stand blijven intact.
-- SectionList blijft volledig voor de opties en voor het slepen.
local function BuildSections(bySection)
	local full, collapsed, targets = {}, {}, {}
	local ch = CS()
	ch.collapsed = ch.collapsed or {}
	ch.folded = ch.folded or {}
	local sections, byKey = ns.SectionList(), {}
	local searching = ns.searchText ~= "" and not showHidden
	if searching and bySection.hidden then
		table.insert(sections, 1, { key = "hidden", title = T("Hidden"), fixed = true })
	end
	for _, sec in ipairs(sections) do
		local s = bySection[sec.key]
		local groups = s and s.groups or {}
		SortGroups(sec, groups)
		local cells = FrozenCells(sec, s, groups)
		local hidden = (sec.key == "hidden" and not showHidden) or (ch.hiddenGroups and ch.hiddenGroups[sec.key])
		local onBar = not showHidden and not hidden and ns.OnQuickBar(sec.key)
		local matches = {}
		if searching then
			for _, cell in ipairs(cells) do
				if ns.MatchesBagSearch(cell) then matches[#matches + 1] = cell end
			end
		end
		sec.occupied = s and s.occupied or 0
		if onBar then byKey[sec.key] = { sec = sec, cells = cells, title = sec.title } end
		if #matches > 0 and (hidden or onBar or ch.folded[sec.key]) then
			full[#full + 1] = { sec = sec, cells = hidden and matches or cells, title = sec.title, temporary = true }
		elseif hidden then
			-- Ook een gevulde verborgen groep is uitsluitend een sleepdoel.
			if sec.plus then
				targets[#targets + 1] = { sec = sec, cells = cells, title = sec.title, dropOnly = true }
			end
		elseif showHidden and #cells == 0 then
			-- De oogmodus toont alleen items die je kunt verbergen of terughalen.
		elseif not onBar then
			local folded = not showHidden and ch.folded[sec.key] == true
			full[#full + 1] = { sec = sec, cells = folded and {} or cells, title = sec.title, folded = folded }
		end
	end
	for _, key in ipairs(ns.QuickOrder()) do
		if byKey[key] then collapsed[#collapsed + 1] = byKey[key] end
	end
	return full, collapsed, targets
end

-- Kop van een sectie: naam, in-/uitklappen, sorteerknop, post en (Quest) de restjes.
local function SetupHeader(h, f)
	if h.key ~= f.sec.key and h.drop then h.drop:Hide() end
	h.key, h.sec = f.sec.key, f.sec
	h.folded, h.temporary = f.folded, f.temporary
	SetRedKit(h.toggle, h.folded and "128-redbutton-plus" or "128-redbutton-minus",
		h.folded and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
	h.icon:SetTexture(ns.CategoryIcon(h.key))
	h.mailMode = (h.key == "boe" or CatByKey(h.key)) and ns.MailMode(h.key) or nil
	h.bankMode = ns.BankMode(h.key)
	h.hasBank = h.key == "toBank" or h.bankMode ~= "off"
	h.mail:SetAlpha(1)
	h.bank:ClearAllPoints()
	h.bank:SetPoint("LEFT", h.mailMode and h.mail or h.slots, "RIGHT", 6, 0)
	h.iconButton:SetSize(style.icon, style.icon)
	h.iconButton:SetPoint("LEFT", h, "LEFT", 15 + style.minusGap, 0)
	h.title:SetPoint("LEFT", h.iconButton, "RIGHT", style.titleGap, 0)
	for _, b in ipairs({h.mail,h.bank,h.sort,h.up,h.down}) do b:SetSize(style.action,style.action) end
	h:SetHeight(math.max(style.title, style.icon, style.action) + 1)
	local font = ({STANDARD_TEXT_FONT, UNIT_NAME_FONT, DAMAGE_TEXT_FONT})[style.font] or STANDARD_TEXT_FONT
	if font then
		h.fs:SetFont(font, style.title, "")
		h.num:SetFont(font, style.count, "")
	end
	local color = ns.palette[f.sec.fixed and style.fixed or style.custom]
	h.fs:SetTextColor(unpack(color))
	h.num:SetTextColor(unpack(color))
	h.num:SetAlpha(style.countAlpha/100)
	h.num:SetText("(" .. f.sec.occupied .. ")")
	h.slots:SetSize(h.num:GetStringWidth() or 22, h:GetHeight())
	h:SetText(f.sec.fixed and style.fixed == 2 and (ns.BLUE .. f.title .. "|r") or f.title)
	h.sort.mode = SortMode(f.sec)
end

local mainItems = 0
local lastPopup
function ns.ReleasePopupItems()
	for i = mainItems + 1, usedItems do
		itemPool[i]:Hide()
		itemPool[i].group = nil
	end
	usedItems = mainItems
end

local function UpdateLock(b, e)
	local info = C_Container.GetContainerItemInfo(e.bag, e.slot)
	if info and info.itemID == e.itemID then
		SetItemButtonDesaturated(b, b.questKind == "done" or info.isLocked)
	end
end

-- Alleen dezelfde groep binnen dezelfde tasindeling kan de vakjes hergebruiken.
-- Een nieuwe scan levert nieuwe cellen, ook als het aantal gelijk blijft.
function ns.PlacePopupItems(content, f, cols)
	if lastPopup == f and f.popupCols == cols and f.first == mainItems then
		for i, cell in ipairs(f.cells) do
			local b = itemPool[mainItems + i]
			b.group = cell
			b:Show()
			UpdateLock(b, cell.rep)
			pcall(b.UpdateCooldown, b, cell.rep.info.iconFileID)
		end
		usedItems = mainItems + #f.cells
		return
	end
	ns.PlaceCategoryItems(content, f, cols, 0)
	-- Gesloten groepen ontvangen geen slotupdates tussen de scan en het openen.
	for i, cell in ipairs(f.cells) do UpdateLock(itemPool[mainItems + i], cell.rep) end
	lastPopup, f.popupCols = f, cols
end

-- Beide vensters gebruiken dezelfde knoppen. De popup gebruikt de vrije vakjes achteraan.
function ns.PlaceCategoryItems(content, f, cols, y, moveOnly)
	local step = ns.TILE + ns.GAP
	if not moveOnly then
		f.first = usedItems
		lastOrder[f.sec.key] = {}
	end
	for i, cell in ipairs(f.cells) do
		local b = moveOnly and itemPool[f.first + i] or GetItemButton()
		b:ClearAllPoints()
		if not moveOnly then
			b:SetSize(ns.TILE, ns.TILE)
			SetupItemButton(b, cell, content)
			b.secKey, lastOrder[f.sec.key][i] = f.sec.key, cell.itemID
		end
		b:SetPoint("TOPLEFT", content, "TOPLEFT", (i-1)%cols * step, y - math.floor((i-1)/cols) * step)
	end
	return #f.cells % cols, y - math.floor(#f.cells / cols) * step
end

-- Eén WoW-rand voor de hele groep. Volgt de inhoud ook bij een nieuwe tasupdate.
local function HighlightGroup(h, height)
	local content = ns.main.content
	local edge = content.groupHighlight
	if not edge then
		edge = GroupBorder(content)
		content.groupHighlight = edge
		edge:SetScript("OnUpdate", function(self, elapsed)
			self.age = self.age + elapsed
			if self.age >= 1.15 then self:Hide(); return end
			self:SetAlpha(math.min(1, self.age / 0.12, (1.15 - self.age) / 0.75))
		end)
	end
	edge:ClearAllPoints()
	edge:SetPoint("TOPLEFT", h, "TOPLEFT", 0, 6)
	edge:SetPoint("TOPRIGHT", h, "TOPRIGHT", 0, 6)
	edge:SetHeight(height + 8)
	if ns.main.expanding == h.key then
		edge.key, edge.age = h.key, 0
		edge:SetAlpha(0)
		edge:Show()
	end
end

-- De bron houdt zijn eigen itemknoppen voor handmatig sorteren. Bij een
-- gesplitste stapel of extern item blijven samenvoegen en terugleggen werken.
local function SetDropAreas(full, id)
	if id or GetCursorInfo() then HoverHeader(nil) end
	local source = id and FromBags(id)
	local key = source and SectionOf(source)
	local move = source and not source.key and not SplitOnCursor()
	for _, f in ipairs(full) do
		local h = f.header
		h.dragging = id ~= nil
		HeaderButtons(h, h == hoveredHeader)
		if id and f.sec.plus then
			h.drop = h.drop or NewDropArea(h)
			local t = h.drop
			local whole = move and key ~= h.key
			t.section, t.tipTitle = h.key, StripColors(f.sec.title)
			t:SetFrameLevel(ns.main.content:GetFrameLevel() + 8)
			t:SetHeight((whole and h.groupHeight or h:GetHeight()+3) + 6)
			t.text:SetAlpha(ns.searchText == "" and 1 or 0.3)
			t:Show()
		elseif h.drop then h.drop:Hide() end
	end
	if not id then CheckHeader(ns.main.scroll) end
end

-- Stap 4: koppen en vakjes neerzetten. Geeft de hoogte van de inhoud terug.
local function PlaceSections(full, cols, width, moveOnly, gap)
	if not moveOnly then
		lastPopup = nil
		usedItems, usedHeaders = 0, 0
		wipe(lastOrder)
	end
	local edge = ns.main.content.groupHighlight
	local highlighted = ns.main.expanding or (edge and edge:IsShown() and edge.key)
	local y = #full == 0 and -1 or -8
	for index, f in ipairs(full) do
		if index == gap then y = y - 24 end
		if not moveOnly then
			f.header = GetHeader()
			SetupHeader(f.header, f)
		end
		local h, groupTop = f.header, y
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", ns.main.content, "TOPLEFT", 0, y)
		h:SetWidth(width)
		local actions = 3 + (h.mailMode and 1 or 0) + (h.hasBank and 1 or 0)
		local space = width - 15 - style.minusGap - style.icon - style.titleGap - h.slots:GetWidth() - 6 - actions*(style.action+5)
		local tw = math.max(12, math.min(h.fs:GetUnboundedStringWidth() or h.fs:GetStringWidth() or 80, space))
		h.fs:SetWidth(tw)
		h.title:SetSize(tw, h:GetHeight())
		h.up:SetEnabled(index > 1)
		h.up:SetAlpha(index > 1 and 1 or 0.3)
		h.down:SetEnabled(index < #full)
		h.down:SetAlpha(index < #full and 1 or 0.3)
		if ns.main.expanding == h.key then nextOffset = math.max(0, -y - 8) end
		if ns.main.findMatch then
			for i, cell in ipairs(f.cells) do
				if ns.MatchesBagSearch(cell) then
					nextOffset = -y - 8 + math.floor((i - 1) / cols) * (ns.TILE + ns.GAP)
					ns.main.findMatch = nil
					break
				end
			end
		end
		y = y - h:GetHeight() - 3
		local col
		col, y = ns.PlaceCategoryItems(ns.main.content, f, cols, y, moveOnly)
		if col > 0 then y = y - (ns.TILE + ns.GAP) end
		h.groupHeight = groupTop - y
		h.area:SetHeight(h.groupHeight + 6)
		h.edge:SetHeight(h.groupHeight + 6)
		if highlighted == h.key then
			HighlightGroup(h, groupTop - y)
			highlighted = nil
		end
		y = y - 6
	end
	if highlighted and edge then edge:Hide() end
	ns.main.findMatch = nil
	if moveOnly then SetDropAreas(full, CursorItemID()); return -y end
	mainItems = usedItems
	for i = usedItems + 1, #itemPool do itemPool[i]:Hide(); itemPool[i].group = nil end
	for i = usedHeaders + 1, #headerPool do
		local h = headerPool[i]
		if h == hoveredHeader then HoverHeader(nil) end
		if h.drop then h.drop:Hide() end
		h:Hide()
	end
	SetDropAreas(full, CursorItemID())
	return -y
end

-- Stap 5: scrollgebied. Geeft de zichtbare hoogte terug.
local function FitScroll(width, contentH, top, maxView)
	local viewH = math.min(contentH, maxView)
	ns.main.content:SetSize(width, contentH)
	ns.main.scroll:ClearAllPoints()
	ns.main.scroll:SetPoint("TOPLEFT", ns.main, "TOPLEFT", style.padding, -top)
	ns.main.scroll:SetSize(width, viewH)
	ns.main.scrollMax = math.max(0, contentH - viewH)
	local cur = ns.main.scroll.GetVerticalScroll and ns.main.scroll:GetVerticalScroll() or 0
	ns.SetBagOffset(ns.main, nextOffset or cur, true)
	nextOffset = nil
	return viewH
end

-- Kleur van een vulbalk: vloeiend van groen naar oranje naar rood (ook voor de rugzakknop, BlizzBagBar.lua).
function ns.FillColor(frac)
	if frac < 0.6 then return 0.30, 0.80, 0.40 end
	if frac < 0.85 then local t = (frac - 0.6) / 0.25; return 0.30 + 0.70 * t, 0.80 - 0.10 * t, 0.40 - 0.30 * t end
	local t = math.min(1, (frac - 0.85) / 0.15)
	return 1.00 - 0.10 * t, 0.70 - 0.50 * t, 0.10 + 0.05 * t
end

function ns.NewBar(parent, name, w, h)
	local b = CreateFrame("StatusBar", name, parent)
	b:SetSize(w, h)
	b:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	b:SetMinMaxValues(0, 1)
	b.bg = b:CreateTexture(nil, "BACKGROUND")
	b.bg:SetAllPoints(b)
	b.bg:SetColorTexture(0, 0, 0, 0.6)
	b.border = b:CreateTexture(nil, "OVERLAY")
	b.border:SetTexture("Interface\\Tooltips\\UI-StatusBar-Border")
	b.border:SetPoint("TOPLEFT", b, "TOPLEFT", -2, 2)
	b.border:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 2, -2)
	b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.text:SetPoint("LEFT", b, "RIGHT", 6, 0)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

function ns.FillBar(b, usedN, totalN)
	local frac = totalN > 0 and usedN / totalN or 0
	b:SetValue(frac)
	b:SetStatusBarColor(ns.FillColor(frac))
	b.text:SetText(usedN .. "/" .. totalN)
end

-- Stap 6: voetregel (vrije vakjes + goud) en de verbergknop.
-- De reagent-tas (retail/Forever) apart tellen: daar passen alleen crafting reagents in,
-- dus vrije vakjes daar betekenen niet dat gewone loot nog past.
local function UpdateFooter(free, total, hiddenCount)
	local rTotal, rFree = 0, 0
	local rBag = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
	if rBag and rBag <= (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) then
		rTotal = C_Container.GetContainerNumSlots(rBag) or 0
		for _, f in ipairs(free) do if f.reagent then rFree = rFree + 1 end end
	end
	total = total - rTotal
	local nFree = #free - rFree
	ns.FillBar(ns.main.freeBar, math.max(0, total - nFree), total)
	ns.main.freeBar.free, ns.main.freeBar.total = nFree, total
	ns.main.freeBar.rFree, ns.main.freeBar.rTotal = rFree, rTotal
	-- Reagent-tas: kleine balk, breedte in verhouding tot de grote (tussen 20 en 60 pixels).
	local rb = ns.main.reagentBar
	if rb then
		if rTotal > 0 then
			local w = 150 * rTotal / math.max(1, total)
			rb:SetWidth(math.max(20, math.min(60, math.floor(w + 0.5))))
			ns.FillBar(rb, rTotal - rFree, rTotal)
			rb:Show()
		else
			rb:Hide()
		end
	end
	ns.main.money:SetText(ns.FooterMoney(GetMoney()))
	ns.main.hiddenBtn.count:SetText(hiddenCount > 0 and hiddenCount or "")
	SetRedKit(ns.main.hiddenBtn, showHidden and "128-redbutton-visibilityon" or "128-redbutton-visibilityoff", "Interface\\Icons\\Spell_Shadow_EvilEye")
	ns.main.hint:SetShown(showHidden)
end

-- Tas groter of kleiner slepen met het hoekje rechtsonder (#33, Johans keuze 2026-12-16).
-- Breedte = `DB.maxCols` (zelfde getal als in de opties). Hoogte = `DB.maxViewH`: hooguit zo hoog, daarna
-- scrollen; nil = vanzelf (tot 80% van je scherm). Sleep je hem zo groot dat alles past, dan weer vanzelf.
local resize -- tijdens het slepen: { x, y, w, h, cols, done }

-- De hoek linksboven blijft op zijn plek: het anker schuift mee met wat er bij kwam.
local function KeepTopLeft(dw, dh)
	local p, rel, rp, x, y = ns.main:GetPoint(1)
	if not p or (dw == 0 and dh == 0) then return end
	local fx = p:find("RIGHT") and 1 or p:find("LEFT") and 0 or 0.5
	local fy = p:find("BOTTOM") and 1 or p:find("TOP") and 0 or 0.5
	ns.main:ClearAllPoints()
	ns.main:SetPoint(p, rel, rp, (x or 0) + dw * fx, (y or 0) - dh * fy)
end

local function ResizeEnd()
	local r = resize
	resize = nil
	if not r then return end
	ns.SavePos()
	if ns.DB.maxCols ~= r.cols or ns.DB.maxViewH ~= r.viewH then
		Log(("resize: %d -> %d columns, height %s -> %s"):format(r.cols, ns.DB.maxCols,
			tostring(r.viewH or "auto"), tostring(ns.DB.maxViewH or "auto")))
	end
	if ns.RefreshConfig then ns.RefreshConfig() end
end

-- Tijdens slepen alleen bestaande vakjes verplaatsen bij een ander aantal kolommen.
local layout = {}
-- Hergebruik de vakjes tijdens het slepen. Reserveer alleen één kopregel.
function ns.CategoryGap(index, force)
	if not force and layout.gap == index then return end
	layout.gap = index
	local m = ns.main
	local visible = {}
	for _, f in ipairs(layout.full) do
		local skip = ns.dragKey == f.sec.key
		f.header:SetShown(not skip)
		for i = 1, #f.cells do itemPool[f.first+i]:SetShown(not skip) end
		if not skip then visible[#visible+1] = f end
	end
	local height = PlaceSections(visible, layout.cols, m.content:GetWidth(), true, index)
	if index and index > #visible then height = height + 24 end
	m.content:SetHeight(height)
	m.scrollMax = math.max(0, height - m.scroll:GetHeight())
	ns.SetBagOffset(m, m.scroll:GetVerticalScroll() or 0, true)
end

function ns.DragSections()
	if not showHidden and ns.searchText == "" then return layout.full end
end
local function ApplyGeometry(requestedCols, requestedH, moveOnly, cursorOnly)
	-- Breedte = het aantal kolommen uit de opties, maar nooit breder dan je scherm.
	-- Hoogte: tot 80% van je scherm (of wat je zelf gesleept hebt), daarna scrollen.
	local top = 42
	local screenH = (UIParent and UIParent.GetHeight and UIParent:GetHeight()) or 768
	if screenH <= 0 then screenH = 768 end
	local fit = math.floor(((UIParent:GetWidth() or 1200) - 80) / (ns.TILE + ns.GAP))
	local minWidth = 15 + style.minusGap + style.icon + style.titleGap + 47 + 5*(style.action+5)
	local cols = math.max(5, math.ceil((minWidth + ns.GAP)/(ns.TILE+ns.GAP)), math.min(requestedCols, fit))
	local width = cols * (ns.TILE + ns.GAP) - ns.GAP
	ns.main.hint:SetShown(showHidden)
	if showHidden then
		ns.main.hint:SetWidth(width)
		top = top + (ns.main.hint:GetStringHeight() or 16) + 4
	end

	local reflow = not moveOnly or layout.cols ~= cols
	if reflow then
		layout.cols = cols
		local entries = layout.collapsed
		if layout.dragging and #layout.targets > 0 then
			entries = { unpack(entries) }
			for _, target in ipairs(layout.targets) do entries[#entries + 1] = target end
		end
		layout.footer = ns.LayoutCategoryBar(entries, width)
		layout.contentH = PlaceSections(layout.full, cols, width, moveOnly)
	end
	local footer, contentH = layout.footer, layout.contentH
	local maxView = math.max(ns.TILE, math.floor(screenH * 0.8) - top - footer - ns.PAD)
	-- Zo groot gesleept dat alles past: hoogte weer vanzelf (anders zit je later vast aan een oude grens).
	if resize and resize.done and resize.want and resize.want >= contentH - ns.TILE / 2 then ns.DB.maxViewH, requestedH = nil, nil end
	if requestedH then maxView = math.min(maxView, math.max(2 * (ns.TILE + ns.GAP), requestedH)) end
	local viewH = FitScroll(width, contentH, top, maxView)
	local extra = ns.main.scrollMax > 0 and math.max(12, ns.main.scrollBar:GetWidth()) + 6 or 0
	ns.main.scrollExtra = extra
	local newW, newH = width + 2 * style.padding + extra, top + viewH + footer + ns.PAD
	if resize or cursorOnly or ns.main.foldChanged then
		KeepTopLeft(newW - ns.main:GetWidth(), newH - ns.main:GetHeight())
		if not cursorOnly then ns.main.foldChanged = nil end
	elseif ns.main.expanding or ns.main.toQuickBar then
		local p, rel, rp, x, y = ns.main:GetPoint(1)
		if p and not p:find("BOTTOM") then
			local dy = (newH - ns.main:GetHeight()) * (p:find("TOP") and 1 or 0.5)
			ns.main:ClearAllPoints()
			ns.main:SetPoint(p, rel, rp, x, y + dy)
		end
		ns.main.expanding, ns.main.toQuickBar = nil, nil
	end
	ns.main:SetSize(newW, newH)
	local size = 22 * style.logo / 100
	ns.main.logo:SetSize(size, size)
	local shade = style.background == 1 and {0.05,0.05,0.05} or ns.palette[style.background]
	ns.main.skin.tint:SetColorTexture(shade[1]*0.5, shade[2]*0.5, shade[3]*0.5, 0.95)
	ns.main.search:SetWidth(math.max(38, math.min(style.search, newW - size - 182)))
	if not moveOnly then ns.RefreshCategory() end
end

local function ResizeMove()
	local r = resize
	if not r or r.done then return end
	local scale = ns.main:GetEffectiveScale() or 1
	local cx, cy = GetCursorPosition()
	if not r.want and cx == r.x and cy == r.y then return end -- alleen geklikt: niets veranderen
	local w, h = r.w + (cx - r.x) / scale, r.h + (r.y - cy) / scale
	local step = ns.TILE + ns.GAP
	local cols = math.max(5, math.min(30, math.floor((w - 2 * style.padding + ns.GAP) / step + 0.5)))
	local viewH = math.max(2 * step, math.floor(h - (r.h - r.view)))
	if cols == r.previewCols and viewH == r.want then return end
	r.previewCols, r.want = cols, viewH
	if layout.full and not inLayout then ApplyGeometry(cols, viewH, true) end
end

function ns.ResizeStart()
	if resize or not ns.main:IsShown() then return end
	local x, y = GetCursorPosition()
	resize = { x = x, y = y, w = ns.main:GetWidth() - (ns.main.scrollExtra or 0), h = ns.main:GetHeight(), view = ns.main.scroll:GetHeight(),
		cols = ns.DB.maxCols, viewH = ns.DB.maxViewH }
	ns.CloseCategory()
	ns.main.grip:SetScript("OnUpdate", ResizeMove)
end

function ns.ResizeStop()
	if not resize or resize.done then return end
	ResizeMove()
	ns.main.grip:SetScript("OnUpdate", nil)
	if resize.want and ns.main:IsShown() then
		ns.DB.maxCols, ns.DB.maxViewH = resize.previewCols, resize.want
		resize.done = true
		ns.Refresh() -- Layout maakt het af
	else ResizeEnd() end
end

-- Het tassenvenster opbouwen. Tassenknoppen zijn geen beschermde frames: mag ook in een gevecht.
local function Layout()
	if not ns.main or not ns.main:IsShown() then return end
	if not ns.DB.enabled then ns.main:Hide(); return end
	if inLayout then return end
	ns.EndCategoryDrag(false)
	inLayout = true

	local items, free, total = Scan()
	layout.itemIDs = {}
	for _, e in ipairs(items) do layout.itemIDs[e.itemID] = true end
	lastFree, lastItems = free, items
	local bySection, hiddenCount = GroupItems(items)
	TrackNew(items)
	layout.cursor = CursorItemID()
	layout.dragging = layout.cursor ~= nil
	layout.full, layout.collapsed, layout.targets = BuildSections(bySection)
	UpdateFooter(free, total, hiddenCount)
	ApplyGeometry(resize and resize.previewCols or (style.columns > 0 and style.columns or ns.DB.maxCols), resize and resize.want or ns.DB.maxViewH, false)
	if resize and resize.done then ResizeEnd() end
	inLayout = false

	if ns.needInfo and not ns.main.infoRetry then
		ns.main.infoRetry = true
		C_Timer.After(1, function() ns.main.infoRetry = nil; ns.Refresh() end)
	end
end

local refreshQueued = false
ns.Refresh = function()
	if refreshQueued then return end
	refreshQueued = true
	C_Timer.After(0.05, function()
		refreshQueued = false
		local ok, err = pcall(Layout)
		inLayout = false
		if not ok then ns.SetError("window: " .. tostring(err)); Print(T("error: %s"):format(tostring(err))) end
	end)
end

function ns.ShowMain()
	if InCombatLockdown() then Log("opened during combat") end
	ns.main:Show()
	ns.Refresh()
end

ns.SavePos = function()
	local point, _, rel, x, y = ns.main:GetPoint(1)
	ns.DB.pos = { point = point, rel = rel, x = x, y = y }
end


-- Alle vakjes vooraf maken, buiten gevecht. Vakjes die pas in een gevecht ontstaan (tas voor het
-- eerst geopend tijdens combat) gaven daarna "UseContainerItem geblokkeerd" bij quest-items, tot
-- /reload (Johans log 2026-12-05, 20:01 en 20:20). Opnieuw kijken als je tassen veranderen.
local function WarmButtons()
	if not ns.main or InCombatLockdown() then return end
	local slots = 10 -- wat speling
	-- sleutelring: het nummer verschilt per versie (Forever: 6), dus vragen aan het spel
	local keys = KEYRING_CONTAINER or (Enum and Enum.BagIndex and Enum.BagIndex.Keyring)
	local bags = { keys }
	for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do bags[#bags + 1] = bag end
	for _, bag in ipairs(bags) do
		local ok, n = pcall(C_Container.GetContainerNumSlots, bag)
		if ok and n and n > 0 then
			slots = slots + n
			BagParent(bag)
			BagParent(bag, ns.CategoryPopupContent())
		end
	end
	for i = #itemPool + 1, slots do
		local b = NewItemButton(i)
		b:Hide()
		itemPool[i] = b
	end
end
for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }) do
	ns.OnEvent(ev, "item buttons", WarmButtons)
end

function ns.EnableBagScroll(scroll, owner)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		-- Shift + muiswiel op een item: hoeveel je altijd bij je houdt (Stock.lua). Staat in de tooltip.
		if IsShiftKeyDown and IsShiftKeyDown() and ns.StockWheel then
			local f
			if GetMouseFoci then local t = GetMouseFoci(); f = t and t[1]
			elseif GetMouseFocus then f = GetMouseFocus() end
			while f and not f.isCarefreeItem do f = f.GetParent and f:GetParent() or nil end
			if f and f.group then ns.StockWheel(f, delta); return end
		end
		local v = (self:GetVerticalScroll() or 0) - delta * (ns.TILE + ns.GAP)
		ns.SetBagOffset(owner, v)
	end)
end

local function FadeBag(m, dt)
	local dev = ns.devPanel and ns.devPanel:IsShown()
	local menu = Menu and Menu.GetManager and Menu.GetManager()
	local active = dev or m:IsMouseOver() or m.search:HasFocus() or ns.searchText ~= "" or
		GetCursorInfo() or ns.dragKey or resize or ns.CategoryPinned() or
		(menuCatcher and menuCatcher:IsShown()) or (menu and menu.IsAnyMenuOpen and menu:IsAnyMenuOpen()) or
		(CarefreeBagCategoryPopup and CarefreeBagCategoryPopup:IsShown()) or
		(CarefreeBagMaterials and CarefreeBagMaterials:IsShown()) or
		(CarefreeBagConfig and CarefreeBagConfig:IsShown()) or (IsMouseButtonDown and IsMouseButtonDown("LeftButton"))
	if dev and ns.previewFade then active = false end
	m.idle = active and 0 or (m.idle or 0) + dt
	local dim = style.fade == 1 and not active and m.idle*1000 >= style.delay
	local d = dt * 1000 / math.max(1, style.duration)
	local level = math.max(0, math.min(1, (m.dim or 0) + (dim and d or -d)))
	local a = 1 - level*(1-style.contents/100)
	local bg = 1 - level*(1-style.backdrop/100)
	if m.alpha ~= a or m.bgAlpha ~= bg then
		m:SetAlpha(a)
		m.skin:SetAlpha(m.skin.SetIgnoreParentAlpha and bg or math.min(1, bg / a))
		m.alpha, m.bgAlpha = a, bg
	end
	m.dim = level
end

function ns.BuildMain()
	if ns.devBuild and ns.DB then ns.ApplyDesign(ns.DesignSnapshot(ns.DB.devStyle)) end
	ns.main = ns.NewWindow("CarefreeBagFrame", nil, 438, 300, 0.95)
	local logo = CreateFrame("Frame", nil, ns.main)
	ns.main.logo = logo
	logo:SetSize(22, 22)
	logo:SetPoint("TOPLEFT", ns.PAD, -15)
	local art = logo:CreateTexture(nil, "ARTWORK")
	art:SetAllPoints()
	art:SetTexture("Interface\\AddOns\\CarefreeBag\\media\\CFB.tga")
	DragBags(logo)
	ns.Tooltip(logo, "CarefreeBag")
	ns.main:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); ns.SavePos() end)
	if ns.DB.pos then
		ns.main:SetPoint(ns.DB.pos.point or "BOTTOMRIGHT", UIParent, ns.DB.pos.rel or ns.DB.pos.point or "BOTTOMRIGHT", ns.DB.pos.x or -80, ns.DB.pos.y or 120)
	else
		ns.main:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -80, 120)
	end
	ns.main:SetScript("OnShow", function()
		ns.CheckMaterials()
		if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.IG_BACKPACK_OPEN) end
		-- Gesplitst en de tas ging dicht bij een open mailbox (enz.): pas bij het weer openen
		-- zonder zo'n venster mag het samen (Johan, 2026-12-08). Staat er nog een open: apart laten.
		if ns.splitPending then
			local why = ns.MergeBlockedBy and ns.MergeBlockedBy()
			if why then
				if ns.splitPendingBy ~= why then Log("split: bags opened, " .. why .. " open: stacks stay apart") end
				ns.splitPendingBy = why
			else
				Log("split: bags opened, nothing open: stacks may merge again")
				ns.splitKeep, ns.splitPending = {}, nil
				if ns.ScheduleRestack then ns.ScheduleRestack() end
			end
		end
	end)
	ns.main:SetScript("OnHide", function()
		ns.EndCategoryDrag(false)
		ns.CloseMaterials()
		showHidden = false
		StopOpening()
		ns.main.expanding, ns.main.foldChanged, ns.main.toQuickBar = nil, nil, nil
		if ns.main.content.groupHighlight then ns.main.content.groupHighlight:Hide() end
		nextOffset, savedOffset = savedOffset, nil
		ns.main.searchOffset, ns.main.findMatch = nil, nil
		ns.ResetOrder() -- volgende keer openen: netjes opnieuw gesorteerd
		-- Tas dicht: zelf gesplitste stapels mogen weer samen. Staat de mailbox, bank, trade of
		-- AH nog open, dan blijven ze apart (ook in je tassen) tot je de tas weer opent zonder
		-- zo'n venster (OnShow hierboven), anders lijkt het één stapel terwijl er nog losse liggen.
		if next(ns.splitKeep) then
			local why = ns.MergeBlockedBy and ns.MergeBlockedBy()
			if why then
				if not (ns.splitPending and ns.splitPendingBy == why) then
					Log("split: bags closed, " .. why .. " open: stacks stay apart until bags open without it")
				end
				ns.splitPending, ns.splitPendingBy = true, why
			else
				Log("split: bags closed, stacks may merge again")
				ns.splitKeep, ns.splitPending = {}, nil
			end
			if ns.ScheduleRestack then ns.ScheduleRestack() end
		end
		-- Tas dicht tijdens het slepen aan de hoek: slepen stopt.
		ns.ResizeStop()
		if resize then ResizeEnd() end
		-- Tas dicht: nieuwe items zijn gezien, markering weghalen.
		ClearNew()
		-- Tas dicht: zoeken stopt (volgende keer openen = alles weer zichtbaar).
		if ns.main.search then ns.main.search:SetText(""); ns.main.search:ClearFocus() end
		if ns.searchText ~= "" then
			ns.searchText = ""
			if ns.OnSearch then pcall(ns.OnSearch) end
		end
		if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.IG_BACKPACK_CLOSE) end
	end)

	-- Twee rode Blizzard-knoppen rechtsboven: verbergen en opties.
	ns.main.optBtn = RedButton(ns.main, "CarefreeBagOptionsButton", 24, "128-RedButton", "Interface\\Icons\\Trade_Engineering",
		{ "GM-icon-settings", "questlog-icon-setting", "OptionsIcon-Brown" })
	ns.main.optBtn:SetPoint("TOPRIGHT", ns.main, "TOPRIGHT", -36, -14)
	ns.main.optBtn:SetScript("OnClick", function() ns.ToggleConfig() end)
	ns.Tooltip(ns.main.optBtn, T("Options"))
	ns.main.hiddenBtn = RedButton(ns.main, "CarefreeBagHideButton", 24, "128-redbutton-visibilityoff", "Interface\\Icons\\Spell_Shadow_EvilEye")
	ns.main.hiddenBtn:SetPoint("RIGHT", ns.main.optBtn, "LEFT", -4, 0)
	ns.main.hiddenBtn.count = ns.main.hiddenBtn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	ns.main.hiddenBtn.count:SetPoint("BOTTOMRIGHT", ns.main.hiddenBtn, "BOTTOMRIGHT", 2, -2)
	ns.main.hiddenBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	ns.main.hiddenBtn:SetScript("OnClick", function(self, button)
		if button == "RightButton" then
			local hidden, choices = CS().hiddenGroups, {}
			for _, sec in ipairs(ns.SectionList()) do
				local key = sec.key
				if hidden and hidden[key] then
					choices[#choices + 1] = { text = sec.dropName or sec.title, fn = function()
						hidden[key] = nil
						ns.Log("category restored: " .. key)
						ns.Refresh()
					end }
				end
			end
			if #choices == 0 then choices[1] = { text = T("Empty") } end
			ns.ChoiceMenu(self, T("Hidden"), choices)
			return
		end
		showHidden = not showHidden
		if showHidden then
			savedOffset, nextOffset = ns.main.scroll:GetVerticalScroll() or 0, 0
			ns.CloseCategory()
		else
			nextOffset, savedOffset = savedOffset, nil
		end
		ns.Refresh()
	end)
	ns.Tooltip(ns.main.hiddenBtn, T("Hide items"), T("Right-click to restore hidden groups"))
	-- Bank en je andere karakters bekijken (paneel ernaast).
	ns.main.bankBtn = RedButton(ns.main, "CarefreeBagBankButton", 24, "128-RedButton", "Interface\\Icons\\INV_Misc_Bag_10_Blue")
	ns.main.bankBtn:SetPoint("RIGHT", ns.main.hiddenBtn, "LEFT", -4, 0)
	ns.main.bankBtn.icon = ns.main.bankBtn:CreateTexture(nil, "OVERLAY")
	ns.main.bankBtn.icon:SetTexture("Interface\\Minimap\\Tracking\\Banker")
	ns.main.bankBtn.icon:SetSize(16, 16)
	ns.main.bankBtn.icon:SetPoint("CENTER", 0, 1)
	ns.main.bankBtn:SetScript("OnClick", function() ns.ToggleViewer() end)
	ns.Tooltip(ns.main.bankBtn, T("Bank & alts"), T("See your bank, and the bags and bank of your other characters."))
	-- Kleine tas met je laatste items aan/uit (MiniBag.lua). Oplichten = staat open.
	local mb = RedButton(ns.main, "CarefreeBagMiniButton", 24, "128-RedButton", "Interface\\Icons\\INV_Misc_Bag_08")
	mb:SetPoint("RIGHT", ns.main.bankBtn, "LEFT", -4, 0)
	mb.icon = mb:CreateTexture(nil, "OVERLAY")
	mb.icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_08")
	mb.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	mb.icon:SetSize(15, 15)
	mb.icon:SetPoint("CENTER", 0, 1)
	mb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	mb:SetScript("OnClick", function(self) ns.RecentMenu(self) end)
	ns.Tooltip(mb, T("Recent loot"), T("Bag bar"), T("Separate Recent loot window"))
	ns.main.miniBtn = mb
	ns.MiniButtonState = function()
		if ns.MiniIsOpen and ns.MiniIsOpen() then mb:LockHighlight() else mb:UnlockHighlight() end
	end

	-- Zoekbalk: typ een naam, alles wat niet past wordt grijs.
	local okS, sb = pcall(CreateFrame, "EditBox", "CarefreeBagSearch", ns.main, "SearchBoxTemplate")
	if not okS then sb = CreateFrame("EditBox", "CarefreeBagSearch", ns.main, "InputBoxTemplate") end
	sb:SetSize(200, 20)
	sb:SetAutoFocus(false)
	sb:SetPoint("TOPLEFT", logo, "TOPRIGHT", 10, -1)

	sb:HookScript("OnTextChanged", function(self)
		local t = (self:GetText() or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
		if #t < 2 then t = "" end -- pas zoeken vanaf 2 tekens
		if t ~= ns.searchText then
			-- Begin met zoeken: nieuwe items zijn gezien, knipperen stopt.
			if ns.searchText == "" then
				ClearNew()
				ns.main.searchOffset = ns.main.scroll:GetVerticalScroll() or 0
			end
			ns.main.findMatch = t ~= ""
			if t == "" then nextOffset, ns.main.searchOffset = ns.main.searchOffset, nil end
			ns.searchText = t; ns.Refresh()
			if ns.OnSearch then ns.OnSearch() elseif ns.ViewRefresh then ns.ViewRefresh() end
		end
	end)
	sb:SetScript("OnEscapePressed", function(self)
		-- Escape: zoektekst weg; was hij al leeg, dan meteen de tassen dicht.
		local empty = (self:GetText() or "") == ""
		self:SetText(""); self:ClearFocus()
		if empty then ns.main:Hide() end
	end)
	sb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	if type(sb.Instructions) == "table" and sb.Instructions.SetText then pcall(sb.Instructions.SetText, sb.Instructions, T("Search...")) end
	ns.main.search = sb
	ns.main:HookScript("OnUpdate", FadeBag)

	ns.main.hint = ns.main:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	ns.main.hint:SetPoint("TOPLEFT", ns.main, "TOPLEFT", ns.PAD, -42)
	ns.main.hint:SetText(T("Hidden items are marked with a red eye. Click an item to hide or show it."))
	ns.main.hint:Hide()

	-- Scrollgebied: alleen nodig als het venster op zijn breedst nog te hoog is.
	ns.main.scroll = CreateFrame("ScrollFrame", nil, ns.main)
	ns.main.scroll:SetScript("OnUpdate", CheckHeader)
	ns.main.scroll:SetScript("OnHide", function() HoverHeader(nil) end)
	ns.main.scroll:SetPoint("TOPLEFT", ns.main, "TOPLEFT", ns.PAD, -62)
	ns.main.scroll:SetSize(100, 100)
	ns.main.content = CreateFrame("Frame", nil, ns.main.scroll)
	ns.main.content:SetSize(100, 100)
	ns.main.scroll:SetScrollChild(ns.main.content)
	ns.main.scrollMax = 0
	ns.EnableBagScroll(ns.main.scroll, ns.main)
	ns.BuildCategoryFooter(ns.main)

	-- Balk die laat zien hoe vol je tassen zitten (groen, oranje, rood).
	-- Balk in Blizzard-stijl, zoals de levensbalk in een tooltip.
	local bar = ns.NewBar(ns.main.footer, "CarefreeBagFreeBar", 150, 10)
	bar:SetPoint("LEFT", ns.main, "BOTTOMLEFT", ns.PAD + 4, ns.PAD - 2 + ns.TILE / 2)
	bar:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(T("Free slots: %s of %s"):format(tostring(self.free or "?"), tostring(self.total or "?")))
		if (self.rTotal or 0) > 0 then
			GameTooltip:AddLine(T("Reagent bag: %d of %d free (only crafting reagents fit there)"):format(self.rFree, self.rTotal), 0.8, 0.8, 0.8, true)
		end
		GameTooltip:Show()
	end)
	ns.main.freeBar = bar
	-- Kleinere balk voor de reagent-tas (retail/Forever), rechts naast de grote; breedte in verhouding.
	local rbar = ns.NewBar(ns.main.footer, "CarefreeBagReagentBar", 40, 6)
	rbar:SetPoint("LEFT", bar.text, "RIGHT", 12, 0)
	rbar.text:SetFontObject("GameFontDisableSmall")
	rbar:EnableMouse(true) -- voor de tooltip
	rbar:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(T("Reagents"))
		GameTooltip:AddLine(T("Reagent bag: %d of %d free (only crafting reagents fit there)"):format(bar.rFree or 0, bar.rTotal or 0), 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	rbar:Hide()
	ns.main.reagentBar = rbar
	-- Item van buiten je tassen op het venster of de vulbalk laten vallen = in een vrij vakje.
	for _, fr in ipairs({ ns.main, bar }) do
		fr:EnableMouse(true)
		fr:SetScript("OnReceiveDrag", DropAnywhere)
		fr:HookScript("OnMouseUp", function(_, btn) if btn == "LeftButton" then DropAnywhere() end end)
	end
	local amount = CreateFrame("Frame", nil, ns.main.footer)
	amount:SetScale(0.95 * 0.90)
	amount:SetSize(1, 1)
	ns.main.moneyAnchor = amount
	ns.main.money = amount:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	ns.main.money:SetJustifyH("RIGHT")
	ns.main.money:SetPoint("RIGHT", amount, "RIGHT")
	-- Hoekje rechtsonder: tas breder/smaller en hoger/lager slepen (#33).
	local grip = CreateFrame("Button", "CarefreeBagResizeGrip", ns.main)
	grip:SetFrameLevel(ns.main.footer:GetFrameLevel() + 3)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", ns.main, "BOTTOMRIGHT", -7, 7)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	grip:SetScript("OnMouseDown", function(_, btn) if btn == "LeftButton" then GameTooltip:Hide(); ns.ResizeStart() end end)
	grip:SetScript("OnMouseUp", function() ns.ResizeStop() end)
	ns.Tooltip(grip, T("Resize"), T("Drag to make your bags wider or narrower, and higher or lower. Not everything fits? Scroll with the mouse wheel."))
	ns.main.grip = grip
	ns.Try("item buttons", WarmButtons)
end

---------------------------------------------------------------------------
-- Events: venster opnieuw opbouwen (Refresh wacht zelf even en doet niets als het venster dicht is)
---------------------------------------------------------------------------

-- Ook bij annuleren buiten de tas, zonder wijziging van de inventaris.
ns.OnEvent("CURSOR_CHANGED", "category targets", function()
	if not ns.CategoryPinned() then ns.CloseCategory() end
	if not ns.main or not ns.main:IsShown() or not layout.full or inLayout then return end
	local id = CursorItemID()
	if layout.cursor == id then return end
	StopOpening()
	layout.cursor, layout.dragging = id, id ~= nil
	if not id then ns.ClearCategoryTargets() end
	if #layout.targets > 0 then
		layout.cols = nil
		ApplyGeometry(ns.DB.maxCols, ns.DB.maxViewH, true, true)
	else
		SetDropAreas(layout.full, id)
	end
end)

-- Een slot of cooldown verandert geen groepsindeling. Werk de zichtbare
-- knoppen bij zonder alle items, questdetails en prijzen opnieuw op te vragen.
ns.OnEvent("ITEM_LOCK_CHANGED", "item lock", function(_, bag, slot)
	if not ns.main or not ns.main:IsShown() then return end
	if bag == nil or slot == nil then ns.Refresh(); return end
	for i = 1, usedItems do
		local b = itemPool[i]
		local e = b.group and b.group.rep
		if e and e.bag == bag and e.slot == slot then
			UpdateLock(b, e)
			break
		end
	end
	if layout.cursor and layout.cursor == CursorItemID() then SetDropAreas(layout.full, layout.cursor) end
end)

ns.OnEvent("BAG_UPDATE_COOLDOWN", "item cooldown", function()
	if not ns.main or not ns.main:IsShown() or refreshQueued then return end
	for i = 1, usedItems do
		local b = itemPool[i]
		if b.group then pcall(b.UpdateCooldown, b, b.group.rep.info.iconFileID) end
	end
end)

ns.OnEvent("GET_ITEM_INFO_RECEIVED", "bag info", function(_, id)
	if not id or not layout.itemIDs or layout.itemIDs[id] then ns.Refresh() end
end)

for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_MONEY",
	"MERCHANT_SHOW", "MERCHANT_CLOSED", "MAIL_SHOW", "MAIL_CLOSED", "MAIL_SEND_SUCCESS" }) do
	ns.OnEvent(ev, "window", function() ns.Refresh() end)
end
-- in een gevecht uitgesteld: nu alsnog
ns.OnEvent("PLAYER_REGEN_ENABLED", "window", function()
	if ns.layoutPending then ns.layoutPending = false; ns.Refresh() end
end)
