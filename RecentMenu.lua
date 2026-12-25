-- Voorbeelden van de gesloten tassenbalk. De rugzak blijft aan WoW's eigen kant.
local _, ns = ...
local T, menu = ns.T
local modes = { "blizzard", "backpack", "recent" }

local function BagTexture(frame)
	local icon = frame and (frame.icon or _G[(frame:GetName() or "") .. "IconTexture"])
	if icon and icon.GetTexture and icon:GetTexture() then return icon:GetTexture() end
	if frame == KeyRingButton and frame then return ns.CategoryIcon("keys") end
	if frame == MainMenuBarBackpackButton then return "Interface\\Icons\\INV_Misc_Bag_08" end
	local id = frame and frame:GetID()
	return (id and GetInventoryItemTexture and GetInventoryItemTexture("player", id)) or ns.SLOT_TEX
end

-- Icoon 0 is de rugzak. Het losse venster heeft alleen buit, van links naar rechts.
local function Draw(row, side, textures, count)
	local floating = row.preview ~= nil
	local size = math.min(floating and 19 or 23, math.floor(180 / (count + (floating and 0 or 1))) - 2)
	if floating then row.preview:SetWidth(math.max(120, count * (size + 2) + 10)) end
	for i = floating and 1 or 0, math.max(row.used or 0, count) do
		local icon = row.icons[i]
		if not icon then
			icon = (row.preview or row):CreateTexture(nil, "ARTWORK")
			row.icons[i] = icon
		end
		if i <= count then
			icon:ClearAllPoints()
			if floating then
				icon:SetPoint("BOTTOMLEFT", row.preview, "BOTTOMLEFT", 6 + (i-1)*(size+2), 5)
			else
				local distance = i == 0 and 0 or count + 1 - i
				local x = side < 0 and -6 - size - distance * (size+2) or -186 + distance * (size+2)
				icon:SetPoint("LEFT", row, "RIGHT", x, 0)
			end
			icon:SetSize(size, size)
			icon:SetTexture(i == 0 and BagTexture(MainMenuBarBackpackButton) or textures[i])
			icon:Show()
		else
			icon:Hide()
		end
	end
	row.used = count
end

local function Refresh()
	if not menu or not menu:IsShown() then return end
	local slots, side = ns.PreviewBagSlots()
	local n, fit = ns.MiniSlots(), ns.LootPreviewCount(slots)
	local bags, loot = {}, {}
	for i, slot in ipairs(slots) do bags[i] = BagTexture(slot) end
	local ch = ns.CharEntry()
	local recent = ch and ch.miniRecent or {}
	for i = 1, math.max(n, fit) do
		local id = recent[i]
		loot[i] = id and ((C_Item.GetItemIconByID and C_Item.GetItemIconByID(id))
			or (GetItemIcon and GetItemIcon(id)) or select(10, C_Item.GetItemInfo(id))) or ns.SLOT_TEX
	end
	Draw(menu.blizzard, side, bags, #bags)
	Draw(menu.backpack, side, {}, 0)
	Draw(menu.recent, side, loot, fit)
	Draw(menu.window, side, loot, n)
	for _, mode in ipairs(modes) do menu[mode].tick:SetShown(ns.BagBarMode() == mode) end
	menu.window.tick:SetShown(ns.MiniIsOpen())
	menu.value:SetText(n)
	menu.minus:SetEnabled(n > 3)
	menu.plus:SetEnabled(n < 10)
	for mode, check in pairs(menu.onOpen) do
		check:SetChecked(ns.ShowBagsOnOpen(mode))
	end
end

local function WindowPreview(row)
	local f = CreateFrame("Frame", nil, row, "BackdropTemplate")
	row.preview = f
	f:EnableMouse(false)
	f:SetSize(180, 43)
	f:SetPoint("RIGHT", -5, 0)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10,
			insets = { left = 2, right = 2, top = 2, bottom = 2 } })
	end
	local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	title:SetPoint("TOPLEFT", 6, -5)
	title:SetPoint("TOPRIGHT", f, "TOPRIGHT", -18, -5)
	title:SetJustifyH("LEFT")
	title:SetWordWrap(false)
	title:SetText(T("Recent loot"))
	local close = f:CreateTexture(nil, "ARTWORK")
	close:SetTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
	close:SetPoint("TOPRIGHT", -1, -1)
	close:SetSize(16, 16)
end

-- Ook de voorbeelden horen bij het klikvlak. Blijf boven de klikvanger en de tas.
local function Control(p, b, label, tip, action)
	b:SetFrameStrata("FULLSCREEN_DIALOG")
	b:SetFrameLevel(p:GetFrameLevel() + 2)
	b:EnableMouse(true)
	b:RegisterForClicks("LeftButtonUp")
	b:SetScript("OnClick", function() action(); Refresh() end)
	b:HookScript("OnEnter", function(self)
		local x = self:GetCenter()
		GameTooltip:SetOwner(self, x and x > UIParent:GetWidth()/2 and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
		GameTooltip:AddLine(label)
		GameTooltip:AddLine(tip, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	b:HookScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

local function Build()
	local p = ns.NewMenu("CarefreeBagRecentMenu", UIParent)
	p:SetSize(444, 323)
	p:EnableMouse(true)
	p:SetToplevel(true)
	local bg = p:CreateTexture(nil, "BACKGROUND", nil, -8)
	bg:SetPoint("TOPLEFT", 4, -4)
	bg:SetPoint("BOTTOMRIGHT", -4, 4)
	bg:SetColorTexture(0.055, 0.045, 0.035, 1)
	local title = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOPLEFT", 14, -11)
	title:SetText(T("Bag bar") .. "  |cffc0b9a7" .. T("When bags are closed") .. "|r")
	local function Row(label, caption, tip, y, action)
		local row = CreateFrame("Button", nil, p)
		row:SetSize(428, 52)
		row:SetPoint("TOPLEFT", 8, -y)
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		row.tick = row:CreateTexture(nil, "OVERLAY")
		row.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
		row.tick:SetSize(20, 20)
		row.tick:SetPoint("LEFT", 1, 0)
		row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		row.label:SetPoint("TOPLEFT", 23, -5)
		row.label:SetWidth(207)
		row.label:SetJustifyH("LEFT")
		row.label:SetText(label)
		row.caption = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.caption:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -3)
		row.caption:SetWidth(207)
		row.caption:SetJustifyH("LEFT")
		row.caption:SetTextColor(0.79, 0.76, 0.68)
		row.caption:SetText(caption)
		row.icons = {}
		return Control(p, row, label, tip, action)
	end
	local labels = { "Blizzard", T("Backpack only"), T("Recent loot") }
	local captions = { T("Show your equipped bags."), T("Hide bags when closed."), T("Show the newest items instead of bags.") }
	local tips = { T("Your bag buttons stay visible."), T("Hide bags when closed."), T("The bar only shows as many as fit.") }
	local offsets = { 29, 81, 155 }
	p.onOpen = {}
	for i, mode in ipairs(modes) do
		p[mode] = Row(labels[i], captions[i], tips[i], offsets[i], function()
			ns.SetBagBarMode(mode)
			ns.RefreshConfig()
		end)
		if mode ~= "blizzard" then
			local check = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
			check:SetSize(22, 22)
			check:SetPoint("TOPLEFT", 29, -offsets[i] - 49)
			local caption = T("Show Blizzard bags on open")
			local text = check:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			text:SetPoint("LEFT", check, "RIGHT", 3, 0)
			text:SetText(caption)
			check:SetHitRectInsets(0, -math.min(375, (text:GetStringWidth() or 190) + 4), 0, 0)
			p.onOpen[mode] = Control(p, check, labels[i] .. " - " .. caption,
				T("Off keeps this bar when you open CarefreeBag."), function()
					ns.SetShowBagsOnOpen(mode, check:GetChecked() and true or false)
				end)
		end
	end
	local line = p:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(0.9, 0.75, 0.45, 0.4)
	line:SetSize(416, 1)
	line:SetPoint("TOP", 0, -231)
	p.window = Row(T("Separate Recent loot window"), T("Show loot in a movable window."),
		T("Works with any bag bar."), 236, function() ns.ToggleMini("bag button") end)
	WindowPreview(p.window)
	local label = p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	label:SetPoint("LEFT", p, "BOTTOMLEFT", 31, 23)
	label:SetText(T("Slots"))
	p.value = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	p.value:SetPoint("LEFT", label, "RIGHT", 44, 0)
	p.value:SetWidth(28)
	local function Step(text, delta, point, relative, x)
		local b = ns.MakeButton(p, text, 32)
		b:SetPoint(point, p.value, relative, x, 0)
		return Control(p, b, T("Slots"), T("How many of your newest items the small Recent loot bag shows (3 to 10)."),
			function() ns.SetMiniSlots(ns.MiniSlots() + delta) end)
	end
	p.minus = Step("-", -1, "RIGHT", "LEFT", -2)
	p.plus = Step("+", 1, "LEFT", "RIGHT", 2)
	ns.main:HookScript("OnHide", function() p:Hide() end)
	return p
end

function ns.RecentMenu(anchor)
	menu = menu or Build()
	menu:ClearAllPoints()
	menu:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
	ns.ShowMenu(menu)
	Refresh()
end

for _, event in ipairs({ "BAG_UPDATE_DELAYED", "UI_SCALE_CHANGED", "PLAYER_EQUIPMENT_CHANGED" }) do
	ns.OnEvent(event, "recent menu", function()
		if menu and menu:IsShown() then C_Timer.After(0, Refresh) end
	end)
end
