-- Ingeklapte groepen in de bestaande voetregel, in dezelfde volgorde als in de tas.
local _, ns = ...
local buttons = {}
local T = ns.T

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
	local line = edge:CreateTexture(nil, "BACKGROUND")
	line:SetAllPoints()
	line:SetColorTexture(0.86, 0.69, 0.43, 0.26)
	local fade = edge:CreateTexture(nil, "BACKGROUND")
	fade:SetPoint("BOTTOMLEFT", edge, "TOPLEFT")
	fade:SetPoint("BOTTOMRIGHT", edge, "TOPRIGHT")
	fade:SetHeight(7)
	fade:SetColorTexture(1, 1, 1, 1)
	local ok = CreateColor and fade.SetGradient and pcall(fade.SetGradient, fade, "VERTICAL",
		CreateColor(0.073, 0.065, 0.058, 0.78), CreateColor(0.073, 0.065, 0.058, 0))
	if not ok then fade:Hide() end
	edge:Hide()
	footer.edge = edge
	main.footer = footer
end

local function LeaveTarget(b)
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
	if not b.entry then return end
	if not CursorHasItem() then
		if b.entry.dropOnly then return end
		if #b.entry.cells > 0 then ns.ShowCategory(b); return end
		b.targetName = b.entry.title
		GameTooltip:SetOwner(b, "ANCHOR_TOP")
		GameTooltip:AddLine(b.targetName)
		GameTooltip:AddLine(T("Empty"))
		GameTooltip:Show()
		return
	end
	if not b.entry.sec.plus then return end
	ns.CloseCategory()
	b:SetAlpha(1)
	b.match:Show()
	b.targetName = b.entry.sec.dropName or b.entry.title
	GameTooltip:SetOwner(b, "ANCHOR_TOP")
	GameTooltip:AddLine(b.targetName, 1, 0.82, 0)
	GameTooltip:Show()
end

local function NewButton(i)
	local b = CreateFrame("Button", "CarefreeBagCategory" .. i, ns.main.footer)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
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
		if CursorHasItem() then drop(self); return end
		if not self.entry or self.entry.dropOnly then return end
		ns.CloseCategory()
		local sec = self.entry.sec
		if button == "RightButton" then
			ns.CategoryMenu(self, sec)
		else
			LeaveTarget(self)
			ns.main.expanding = sec.key
			ns.CS().collapsed[sec.key] = nil
			if sec.key == "keys" then ns.CS().keysExpanded = true end
			ns.Refresh()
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
		LeaveTarget(b)
		buttons[i], b.entry = b, f
		local w, h = size, size
		if f.sec.key == "keys" then w, h = kw, kh end
		if x + w > width then x, y = 0, y + row + ns.GAP end
		b:SetSize(w, h)
		b:ClearAllPoints()
		b:SetPoint("BOTTOMLEFT", ns.main, "BOTTOMLEFT", ns.PAD + x, ns.PAD + y + (row-h)/2)
		x = x + w + ns.GAP
		SetIcon(b, f.sec.key, w, h)
		b.count:SetText(not f.dropOnly and #f.cells > 0 and #f.cells or "")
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
		if CursorHasItem() and b:IsMouseOver() and f.sec.plus then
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
