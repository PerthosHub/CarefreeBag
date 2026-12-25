-- Het zwevende venster gebruikt dezelfde echte tasvakjes als de grote tas.
local _, ns = ...
local popup

function ns.CloseCategory()
	if popup and popup.anchor then
		popup.anchor = nil
		popup:Hide()
		ns.ReleasePopupItems()
	end
end

local function NewPopup()
	local p = ns.NewMenu("CarefreeBagCategoryPopup", ns.main)
	p:SetFrameStrata("HIGH")
	p:EnableMouse(true)
	p.title = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	p.title:SetPoint("TOPLEFT", 9, -8)
	p.title:SetPoint("TOPRIGHT", -9, -8)
	p.title:SetWordWrap(false)
	p.scroll = CreateFrame("ScrollFrame", nil, p)
	p.scroll:SetPoint("TOPLEFT", 8, -26)
	p.scroll:SetPoint("BOTTOMRIGHT", -8, 8)
	p.content = CreateFrame("Frame", nil, p.scroll)
	p.scroll:SetScrollChild(p.content)
	p.plus = ns.NewCategoryPlus(p.content)
	p.plus:SetPoint("CENTER")
	ns.EnableBagScroll(p.scroll, p)
	-- Ook boven de kinderen openhouden. Geen timer of sluitvertraging.
	p:SetScript("OnUpdate", function(self)
		if not self.anchor or not (self.anchor:IsMouseOver() or self:IsMouseOver()) then
			ns.CloseCategory()
		end
	end)
	ns.main:HookScript("OnHide", ns.CloseCategory)
	return p
end

function ns.CategoryPopupContent()
	popup = popup or NewPopup()
	return popup.content
end

local function Render(anchor)
	local p, f = popup, anchor.entry
	local same = p.anchor == anchor and p.key == f.sec.key
	local offset = same and p.scroll:GetVerticalScroll() or 0
	if same then ns.ReleasePopupItems() else ns.CloseCategory() end
	p.anchor, p.key = anchor, f.sec.key
	p.title:SetText(f.title)
	local step = ns.TILE + ns.GAP
	local screen = (UIParent:GetHeight() or 768) * UIParent:GetEffectiveScale() / p:GetEffectiveScale()
	local above = screen - (anchor:GetTop() or 0)
	local below = anchor:GetBottom() or 0
	local titleWidth = p.title.GetUnboundedStringWidth and p.title:GetUnboundedStringWidth()
	local titleCols = math.ceil(((titleWidth or 0) + ns.GAP) / step)
	local cols = math.min(8, math.max(3, titleCols, #f.cells), math.max(3, math.floor((UIParent:GetWidth() - 16) / step)))
	local width = cols * step - ns.GAP
	local empty = #f.cells == 0 and f.sec.plus
	p.plus:SetShown(empty and true or false)
	if empty then
		p.plus.section, p.plus.tipTitle, p.plus.tipText = f.sec.key, f.title, f.sec.tip
	end
	local height = math.max(ns.TILE, math.ceil(#f.cells / cols) * step - ns.GAP)
	local down = above < 34 + height and below > above
	local space = down and below or above
	local view = math.min(height, math.max(ns.TILE, math.floor((space - 34 + ns.GAP) / step) * step - ns.GAP))
	local extra = height > view and 14 or 0
	p:SetSize(width + 16 + extra, view + 34)
	p.scroll:ClearAllPoints()
	p.scroll:SetPoint("TOPLEFT", 8, -26)
	p.scroll:SetSize(width, view)
	p:ClearAllPoints()
	p:SetPoint(down and "TOP" or "BOTTOM", anchor, down and "BOTTOM" or "TOP", 0, 0)
	p.content:SetSize(width, height)
	p.scrollMax = height - view
	ns.PlaceCategoryItems(p.content, f, cols, 0)
	ns.SetBagOffset(p, offset, true)
	p:Show()
end

function ns.ShowCategory(anchor)
	if CursorHasItem() or not anchor.entry then return end
	ns.CategoryPopupContent()
	Render(anchor)
end

function ns.RefreshCategory()
	if not popup or not popup.anchor then return end
	local b = popup.anchor
	if b.entry and b.entry.sec.key == popup.key then
		Render(b)
	else
		ns.CloseCategory()
	end
end
