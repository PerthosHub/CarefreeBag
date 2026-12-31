-- Snelbalk in de bestaande voetregel. Bewaar de volgorde apart van de tas.
local _, ns = ...
local buttons = {}
local T = ns.T
local drag

function ns.OnQuickBar(key)
	local ch = ns.CS()
	return (ch.collapsed and ch.collapsed[key]) or (key == "keys" and not ch.keysExpanded)
end

-- Zonder eigen volgorde blijft de oude indeling intact, inclusief de sleutelring.
function ns.QuickOrder()
	local ch, order, seen = ns.CS(), {}, {}
	local function add(key)
		if not seen[key] and ns.OnQuickBar(key) and (ns.FIXED[key] or ns.CatByKey(key)) then
			order[#order + 1], seen[key] = key, true
		end
	end
	for _, key in ipairs(ch.quickOrder or {}) do add(key) end
	if ch.order[#ch.order] == "keys" then add("keys") end
	for _, key in ipairs(ch.order) do add(key) end
	return order
end

local function InsertAt(list, key, before)
	if key == before then return end
	for i, k in ipairs(list) do
		if k == key then table.remove(list, i); break end
	end
	for i, k in ipairs(list) do
		if k == before then table.insert(list, i, key); return end
	end
	list[#list + 1] = key
end

function ns.MoveCategory(key, toBar, before, placed)
	local ch = ns.CS()
	ns.CloseCategory()
	ns.Log("category " .. key .. (toBar and " to quick bar" or " to bag") .. (before and " before " .. before or ""))
	ch.quickOrder = ns.QuickOrder()
	if toBar then
		InsertAt(ch.quickOrder, key, before)
		ch.collapsed[key] = true
		ns.main.toQuickBar = true
	else
		ch.collapsed[key] = nil
		if key == "keys" then ch.keysExpanded = true end
		ch.quickOrder = ns.QuickOrder()
		if placed then InsertAt(ch.order, key, before) end
		ns.main.expanding = key
	end
	ns.Refresh()
	ns.RefreshConfig()
end

-- Een eigen laag boven de scrollinhoud. De ankers volgen de venstergrootte
-- vanzelf, ook als het geld of de vulbalk een rij opschuift.
function ns.BuildCategoryFooter(main)
	local footer = CreateFrame("Frame", nil, main)
	footer:SetFrameLevel(main.scroll:GetFrameLevel() + 9)
	footer:SetPoint("TOPLEFT", main.scroll, "BOTTOMLEFT", -4, 0)
	footer:SetPoint("BOTTOMRIGHT", main, "BOTTOMRIGHT", -12, 11)
	local bg = footer:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.073, 0.065, 0.058, 1)

	local edge = CreateFrame("Frame", nil, footer)
	edge:SetPoint("TOPLEFT", footer, "TOPLEFT", 4, 0)
	edge:SetPoint("TOPRIGHT", footer, "TOPRIGHT", -4, 0)
	edge:SetHeight(1)
	-- Zachte schaduw boven de voetregel, ook op clients zonder SetGradient.
	for i, alpha in ipairs({0.52, 0.37, 0.24, 0.14, 0.07, 0.03}) do
		local shade = edge:CreateTexture(nil, "BACKGROUND")
		shade:SetPoint("BOTTOMLEFT", edge, "TOPLEFT", 0, i - 1)
		shade:SetPoint("BOTTOMRIGHT", edge, "TOPRIGHT", 0, i - 1)
		shade:SetHeight(1)
		shade:SetColorTexture(0, 0, 0, alpha)
	end
	footer.edge = edge
	main.footer = footer
end

local function LeaveTarget(b)
	b:SetScript("OnUpdate", nil)
	if not b.targetName then return end
	b.targetName = nil
	if GameTooltip:IsOwned(b) then GameTooltip:Hide() end
	b.match:SetShown(b.searchMatch)
	b:SetAlpha(b.normalAlpha)
end

function ns.ClearCategoryTargets()
	for _, b in ipairs(buttons) do LeaveTarget(b) end
end

local function EnterButton(b)
	if not b.entry or drag then return end
	if not CursorHasItem() then
		if b.entry.dropOnly or ns.CategoryPinned() then return end
		if #b.entry.cells > 0 then ns.ShowCategory(b); return end
		b.targetName = b.entry.title
		GameTooltip:SetOwner(b, "ANCHOR_TOP")
		GameTooltip:AddLine(b.targetName)
		GameTooltip:AddLine(T("Empty"))
		GameTooltip:Show()
		return
	end
	if not b.entry.sec.plus then return end
	if not ns.CategoryPinned() then ns.CloseCategory() end
	b:SetAlpha(1)
	b.match:Show()
	b.targetName = b.entry.sec.dropName or b.entry.title
	GameTooltip:SetOwner(b, "ANCHOR_TOP")
	GameTooltip:AddLine(b.targetName, 1, 0.82, 0)
	GameTooltip:Show()
	if not b.entry.dropOnly and #b.entry.cells > 0 and not ns.CategoryPinned() then
		local age, key = 0, b.entry.sec.key
		b:SetScript("OnUpdate", function(self, elapsed)
			age = age + elapsed
			if not CursorHasItem() or not self.entry or self.entry.sec.key ~= key then LeaveTarget(self)
			elseif age >= ns.style.hover / 1000 then
				self:SetScript("OnUpdate", nil)
				if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
				ns.ShowCategory(self, true)
			end
		end)
	end
end

-- Kies de rij die het dichtst bij de muis ligt. De balk groeit naar boven.
local function BarPosition(x, y)
	local nearest, distance
	for _, b in ipairs(buttons) do
		if b ~= drag.source and b.entry and not b.entry.dropOnly then
			local _, cy = b:GetCenter()
			local d = math.abs(y - cy)
			if not distance or d < distance then nearest, distance = cy, d end
		end
	end
	local last
	for i, b in ipairs(buttons) do
		if b ~= drag.source and b.entry and not b.entry.dropOnly then
			local cx, cy = b:GetCenter()
			if cy == nearest then
				if x < cx then return b.entry.sec.key, b, "LEFT" end
				last = i
			end
		end
	end
	if last then
		local nextButton = buttons[last + 1]
		if nextButton == drag.source then nextButton = buttons[last + 2] end
		return nextButton and nextButton.entry and nextButton.entry.sec.key, buttons[last], "RIGHT"
	end
end

local function DragGuide(main)
	local guide = CreateFrame("Frame", nil, main)
	guide:SetFrameStrata("DIALOG")
	guide:EnableMouse(false)
	guide.line = guide:CreateTexture(nil, "OVERLAY")
	guide.line:SetColorTexture(1, 0.78, 0.14, 1)
	guide.label = guide:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	guide.label:SetPoint("LEFT", 5, 0)
	guide.label:SetPoint("RIGHT", -5, 0)
	guide.label:SetWordWrap(false)
	guide.bg = guide:CreateTexture(nil, "BACKGROUND")
	guide.bg:SetAllPoints()
	guide.bg:SetColorTexture(0.15, 0.10, 0.02, 0.96)
	guide:Hide()
	return guide
end

function ns.StepCategory(key, direction)
	local sections = ns.DragSections()
	if not sections then return end
	for i, f in ipairs(sections) do
		if f.sec.key == key and sections[i + direction] then
			local before = sections[direction == 1 and i + 2 or i - 1]
			ns.MoveCategory(key, false, before and before.sec.key, true)
			return
		end
	end
end

-- Gebruik een onafhankelijke timer. De muis kan al buiten de titel staan.
function ns.HoldCategory(button, getSection)
	local timer = CreateFrame("Frame", nil, ns.main)
	timer:Hide()
	button:SetScript("OnMouseDown", function(self, mouse)
		self.held = nil
		if mouse ~= "LeftButton" or GetCursorInfo() or not ns.DragSections() then return end
		timer.sec, timer.age = getSection(), 0
		timer.x, timer.y = GetCursorPosition()
		if timer.sec then timer:Show() end
	end)
	local function release()
		timer:Hide()
		if drag and drag.source == button then
			local x, y = GetCursorPosition()
			ns.EndCategoryDrag(math.abs(x-timer.x) + math.abs(y-timer.y) > 3)
		end
	end
	button:SetScript("OnMouseUp", function(_, mouse) if mouse == "LeftButton" then release() end end)
	timer:SetScript("OnUpdate", function(self, dt)
		if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then release(); return end
		if button.held then return end
		if self.sec ~= getSection() or GetCursorInfo() then self:Hide(); return end
		self.age = self.age + dt
		if self.age * 1000 >= ns.style.hold then
			button.held = true
			ns.StartCategoryDrag(button, self.sec)
		end
	end)
	button.holdTimer = timer
end

local function UpdateDrag(guide, elapsed)
	local m, sections = ns.main, drag.sections
	if not sections or GetCursorInfo() then ns.EndCategoryDrag(false); return end
	local x, y = GetCursorPosition()
	local scale = m:GetEffectiveScale()
	x, y = x / scale, y / scale
	local scroll = m.scroll
	local overBar = m.footer:IsMouseOver()
	local overBag = scroll:IsMouseOver() or (#sections == 0 and m:IsMouseOver() and not overBar)
	drag.valid, drag.toBar, drag.before = overBar or overBag, overBar, nil
	guide:ClearAllPoints()
	guide.line:ClearAllPoints()
	guide:SetAlpha(drag.valid and 1 or 0)
	guide.label:SetShown(not overBar)
	guide.bg:SetShown(not overBar)
	if not overBag or overBar then ns.CategoryGap(nil) end
	if overBar then
		local before, b, side = BarPosition(x, y)
		drag.before = before
		guide:SetSize(3, b and b:GetHeight() or ns.TILE)
		guide:SetPoint("CENTER", b or m.footer, side or "LEFT", side == "RIGHT" and 2 or -2, 0)
		guide.line:SetAllPoints()
	elseif overBag then
		local top = scroll:GetTop()
		local delta = top - y
		local offset = scroll:GetVerticalScroll() or 0
		if elapsed and scroll:GetHeight() > 48 then
			local speed = delta < 12 and -180 or delta > scroll:GetHeight() - 12 and 180 or 0
			if speed ~= 0 then
				ns.SetBagOffset(m, offset + speed * elapsed)
				offset = scroll:GetVerticalScroll() or 0
			end
		end
		-- Reken met de oorspronkelijke hoogtes, zodat het gat zelf geen nieuwe plek kiest.
		local pos, index = 5, 1
		for i, f in ipairs(sections) do
			local height = f.header.groupHeight + 6
			if delta + offset < pos + height / 2 then break end
			pos, index = pos + height, i + 1
		end
		drag.before = sections[index] and sections[index].sec.key
		ns.CategoryGap(index)
		local view = scroll:GetHeight()
		local location = math.min(pos - (scroll:GetVerticalScroll() or 0), view - 24)
		guide:SetSize(scroll:GetWidth(), 23)
		guide:SetPoint("TOPLEFT", scroll, "TOPLEFT", 0, -math.max(#sections == 0 and -24 or 0, location))
		guide.line:SetPoint("TOPLEFT")
		guide.line:SetPoint("TOPRIGHT")
		guide.line:SetHeight(2)
	end
end

function ns.StartCategoryDrag(source, sec)
	if drag or GetCursorInfo() or not ns.DragSections() then return end
	local m = ns.main
	ns.CloseCategory()
	ns.ClearCategoryTargets()
	m.dragGuide = m.dragGuide or DragGuide(m)
	drag = { key = sec.key, source = source, sections = {} }
	for _, f in ipairs(ns.DragSections()) do
		if f.sec.key ~= sec.key then table.insert(drag.sections, f) end
	end
	ns.dragKey = sec.key
	ns.CategoryGap(nil, true)
	source:SetAlpha(0)
	local guide = m.dragGuide
	guide.label:SetText(sec.title)
	guide:SetScript("OnUpdate", UpdateDrag)
	guide:Show()
	if not buttons[1] or not buttons[1].entry then
		m.footer.placeholder = m.footer.placeholder or m.footer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		local label = m.footer.placeholder
		label:SetPoint("CENTER")
		label:SetText(T("Move to quick bar"))
		label:Show()
		m.freeBar:Hide()
		m.moneyAnchor:Hide()
		m.reagentBar:Hide()
	end
end

function ns.EndCategoryDrag(commit)
	if not drag then return end
	local m, d = ns.main, drag
	if commit then UpdateDrag(m.dragGuide) end
	if not drag then return end
	drag, ns.dragKey = nil, nil
	m.dragGuide:SetScript("OnUpdate", nil)
	m.dragGuide:Hide()
	d.source:SetAlpha(d.source.normalAlpha or 1)
	ns.CategoryGap(nil, true)
	if m.footer.placeholder and m.footer.placeholder:IsShown() then
		m.footer.placeholder:Hide()
		m.freeBar:Show()
		m.moneyAnchor:Show()
		ns.Refresh()
	end
	if commit and d.valid and d.before ~= d.key then
		ns.MoveCategory(d.key, d.toBar, d.before, true)
	end
end

local function NewButton(i)
	local b = CreateFrame("Button", "CarefreeBagCategory" .. i, ns.main.footer)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	ns.HoldCategory(b, function() return b.entry and not b.entry.dropOnly and b.entry.sec end)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.border = b:CreateTexture(nil, "OVERLAY")
	b.border:SetPoint("CENTER")
	b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	b.count:SetPoint("BOTTOMRIGHT", -1, 2)
	b.match = b:CreateTexture(nil, "OVERLAY")
	b.match:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	b.match:SetBlendMode("ADD")
	b.match:SetVertexColor(1, 0.82, 0)
	b.match:SetPoint("CENTER")
	b:SetScript("OnEnter", EnterButton)
	b:SetScript("OnLeave", function(self)
		LeaveTarget(self)
		ns.CheckCategoryHover()
	end)
	b:SetScript("OnHide", LeaveTarget)
	local function drop(self)
		LeaveTarget(self)
		ns.CloseCategory()
		if self.entry and self.entry.sec.plus then ns.DropOn(self.entry.sec.key) end
	end
	b:SetScript("OnReceiveDrag", drop)
	b:SetScript("OnClick", function(self, button)
		if self.held then return end
		if CursorHasItem() then drop(self); return end
		if not self.entry or self.entry.dropOnly then return end
		local sec = self.entry.sec
		if button == "RightButton" then
			ns.CloseCategory()
			ns.CategoryMenu(self, sec)
		else
			LeaveTarget(self)
			ns.ToggleCategory(self)
		end
	end)
	return b
end

function ns.CategoryScale()
	return math.max(50, math.min(120, tonumber(ns.DB.categoryScale) or 80))
end

local function BackpackSize()
	local b = MainMenuBarBackpackButton
	if b and b:GetWidth() > 0 then
		return b:GetWidth() * b:GetEffectiveScale() / ns.main:GetEffectiveScale() * ns.CategoryScale()/100
	end
	return ns.TILE * ns.CategoryScale()/100
end

-- Gebruik de echte beeldverhouding, schaal en uitsnede van WoW's sleutelknop.
local function KeySize(size)
	local key = KeyRingButton
	if key and key:GetWidth() > 0 and key:GetHeight() > 0 then
		local k = key:GetEffectiveScale() / ns.main:GetEffectiveScale() * ns.CategoryScale()/100
		return key:GetWidth() * k, key:GetHeight() * k
	end
	return math.floor(size * 0.6 + 0.5), size
end

-- Neem de huidige Blizzard-textuur (ook atlases en uitsnedes) over, zonder
-- de echte knoppen te verplaatsen of hun klikgedrag aan te passen.
local function CopyArt(target, source)
	if not source or type(source) == "function" or not source.GetTexture then return false end
	local atlas = source.GetAtlas and source:GetAtlas()
	if atlas then
		target:SetAtlas(atlas)
	elseif source:GetTexture() then
		target:SetTexture(source:GetTexture())
		if source.GetTexCoord and source:GetTexCoord() then target:SetTexCoord(source:GetTexCoord()) end
	else
		return false
	end
	return true
end

local function SetIcon(b, key, w, h)
	local ring = key == "keys" and KeyRingButton
	local slot = ring or CharacterBag0Slot or MainMenuBarBackpackButton
	local normal = slot and slot:GetNormalTexture()
	local icon = ring and (ring.icon or KeyRingButtonIconTexture)
	local custom = key == "keys" and ns.CS().categoryIcons and ns.CS().categoryIcons.keys
	b.icon:SetTexCoord(0, 1, 0, 1)
	b.icon:SetSize(w, h)
	b.icon:SetPoint("CENTER")
	if key == "keys" and not custom and not icon then
		-- Bij de klassieke sleutelring zijn rand en sleutel één afbeelding.
		if not CopyArt(b.icon, normal) then b.icon:SetTexture("Interface\\Buttons\\UI-Button-KeyRing") end
		b.border:Hide()
		return
	end
	if custom or not CopyArt(b.icon, icon) then b.icon:SetTexture(ns.CategoryIcon(key)) end
	if custom and not icon then
		slot = CharacterBag0Slot or MainMenuBarBackpackButton
		normal = slot and slot:GetNormalTexture()
	end
	b.border:SetTexCoord(0, 1, 0, 1)
	local art = normal
	if not CopyArt(b.border, art) then
		art = slot and slot.IconBorder
		if not CopyArt(b.border, art) then
			art = nil
			b.border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
		end
	end
	local bw, bh = w * 1.65, h * 1.65
	if art and art.GetWidth and art:GetWidth() > 0 and slot:GetWidth() > 0 and slot:GetHeight() > 0 then
		bw, bh = w * art:GetWidth()/slot:GetWidth(), h * art:GetHeight()/slot:GetHeight()
	end
	b.border:SetSize(bw, bh)
	b.border:Show()
end

local function PlaceButtons(entries, width, size)
	local x, y = 0, 0
	local kw, kh = KeySize(size)
	local row = size
	for _, f in ipairs(entries) do
		if f.sec.key == "keys" then row = math.max(size, kh) end
	end
	for i, f in ipairs(entries) do
		local b = buttons[i] or NewButton(i)
		local hovering = b.targetName and b.entry and b.entry.sec.key == f.sec.key and CursorHasItem() and b:IsMouseOver()
		if not hovering then LeaveTarget(b) end
		buttons[i], b.entry = b, f
		local w, h = size, size
		if f.sec.key == "keys" then w, h = kw, kh end
		if x + w > width then x, y = 0, y + row + ns.GAP end
		b:SetSize(w, h)
		b:ClearAllPoints()
		b:SetPoint("BOTTOMLEFT", ns.main, "BOTTOMLEFT", ns.PAD + x, ns.PAD + y + (row-h)/2)
		x = x + w + ns.GAP
		SetIcon(b, f.sec.key, w, h)
		b.count:SetText(not f.dropOnly and #f.cells > 0 and (f.sec.occupied or #f.cells) or "")
		local match = false
		if not f.dropOnly and ns.searchText ~= "" then
			for _, g in ipairs(f.cells) do
				if ns.MatchesBagSearch(g) then match = true; break end
			end
		end
		b.match:SetSize(w * 1.8, w * 1.8)
		b.searchMatch = match
		b.normalAlpha = f.dropOnly and 0.75 or (ns.searchText ~= "" and not match) and 0.3 or #f.cells == 0 and 0.5 or 1
		b.match:SetShown(match)
		b:SetAlpha(b.normalAlpha)
		b:Show()
		if hovering then
			b.match:Show()
			b:SetAlpha(1)
		elseif CursorHasItem() and b:IsMouseOver() and f.sec.plus then
			EnterButton(b)
		else
			LeaveTarget(b)
		end
	end
	for i = #entries + 1, #buttons do
		buttons[i].entry = nil
		buttons[i]:Hide()
	end
	return x, y + row/2, y + row + ns.GAP
end

-- Eerst geld omhoog, daarna zo nodig ook de vulbalken. Houd het sleephoekje vrij.
function ns.LayoutCategoryBar(entries, width)
	local main = ns.main
	local bar, rb, money = main.freeBar, main.reagentBar, main.money
	local size = #entries > 0 and BackpackSize() or ns.TILE
	local x, y, height = PlaceButtons(entries, width - 8, size)
	local scale = main.moneyAnchor:GetScale() or 1
	local moneyW = (money:GetStringWidth() or 90) * scale + 10
	local labels = (bar.text:GetStringWidth() or 40) + 6
	if rb:IsShown() then
		rb:SetWidth(math.max(18, math.min(32, rb:GetWidth())))
		labels = labels + 18 + rb:GetWidth() + (rb.text:GetStringWidth() or 32)
	end
	local available = width - 12
	local room = available - x
	local barMin = labels + 36
	local barY, moneyY = y, y
	local barFits = room >= barMin
	local moneyFits = room >= moneyW + (barFits and barMin or 0)
	if not barFits then
		x, barY = 0, height + 9
		height = height + 20
	end
	if not moneyFits then
		if not barFits and available >= barMin + moneyW then
			moneyY = barY
		else
			moneyY = height + 9
			height = height + 20
		end
	end
	local barRoom = available - x - labels - (barY == moneyY and moneyW or 0)
	local barW = math.min(76, math.max(20, barRoom))
	bar:SetWidth(barW)
	bar:ClearAllPoints()
	bar:SetPoint("LEFT", main, "BOTTOMLEFT", ns.PAD + x + 2, ns.PAD + barY)
	main.moneyAnchor:ClearAllPoints()
	main.moneyAnchor:SetPoint("RIGHT", main, "BOTTOMRIGHT", (-ns.PAD - 10) / scale, (ns.PAD + moneyY) / scale)
	return height + 2
end

for _, event in ipairs({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
	ns.OnEvent(event, "category scale", function()
		if ns.main and ns.main:IsShown() then ns.Refresh() end
	end)
end
