-- Het zwevende venster gebruikt dezelfde echte tasvakjes als de grote tas.
local _, ns = ...
local popup

-- Alleen de eerste meting en duidelijke vertragingen in het lokale log.
-- Dit meet het werk in Lua, niet de tijd tot WoW het beeld tekent.
local measured = {}
local function Timing(action, start, count)
	if not start then return end
	local ms = debugprofilestop() - start
	if measured[action] and (ms < 16 or GetTime() - measured[action] < 10) then return end
	measured[action] = GetTime()
	ns.Log(("category popup %s: %d slots, %.1f ms"):format(action, count, ms))
end

function ns.CloseCategory()
	if popup and popup.anchor then
		local start = debugprofilestop and debugprofilestop()
		popup.anchor = nil
		popup:Hide()
		ns.ReleasePopupItems()
		Timing("close", start, popup.slotCount)
	end
end

-- Meteen sluiten bij het verlaten, ook als het laatste vakje de muis had.
-- OnUpdate vangt overgangen tussen kinderen op waarvoor geen OnLeave komt.
function ns.CheckCategoryHover()
	if popup and popup.anchor and not popup.anchor:IsMouseOver() and not popup:IsMouseOver() then
		ns.CloseCategory()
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
	p.hint = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	p.hint:SetPoint("BOTTOM", 0, 7)
	p.hint:SetTextColor(0.7, 0.85, 1)
	p.hint:SetText(ns.T("Right-click the icon for options."))
	p.scroll = CreateFrame("ScrollFrame", nil, p)
	p.scroll:SetPoint("TOPLEFT", 8, -26)
	p.scroll:SetPoint("BOTTOMRIGHT", -8, 8)
	p.content = CreateFrame("Frame", nil, p.scroll)
	p.scroll:SetScrollChild(p.content)
	ns.EnableBagScroll(p.scroll, p)
	p:SetScript("OnLeave", ns.CheckCategoryHover)
	p:SetScript("OnUpdate", ns.CheckCategoryHover)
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
	p.slotCount = #f.cells
	p.title:SetText(f.title)
	local step = ns.TILE + ns.GAP
	local screen = (UIParent:GetHeight() or 768) * UIParent:GetEffectiveScale() / p:GetEffectiveScale()
	local above = screen - (anchor:GetTop() or 0)
	local below = anchor:GetBottom() or 0
	local titleWidth = p.title.GetUnboundedStringWidth and p.title:GetUnboundedStringWidth()
	local titleCols = math.ceil((math.max(titleWidth or 0, p.hint:GetStringWidth() or 0) + ns.GAP) / step)
	local cols = math.min(8, math.max(3, titleCols, #f.cells), math.max(3, math.floor((UIParent:GetWidth() - 16) / step)))
	local width = cols * step - ns.GAP
	local height = math.max(ns.TILE, math.ceil(#f.cells / cols) * step - ns.GAP)
	p.hint:SetWidth(width)
	local padding = 34 + p.hint:GetStringHeight() + 4
	-- Houd de open groepen vrij. Onder het icoon is één rij met scrollen genoeg.
	local down = below >= padding + ns.TILE or below > above
	local space = down and below or above
	local view = math.min(height, math.max(ns.TILE, math.floor((space - padding + ns.GAP) / step) * step - ns.GAP))
	local extra = height > view and 14 or 0
	p:SetSize(width + 16 + extra, view + padding)
	p.scroll:ClearAllPoints()
	p.scroll:SetPoint("TOPLEFT", 8, -26)
	p.scroll:SetSize(width, view)
	p:ClearAllPoints()
	p:SetPoint(down and "TOP" or "BOTTOM", anchor, down and "BOTTOM" or "TOP", 0, 0)
	p.content:SetSize(width, height)
	p.scrollMax = height - view
	ns.PlacePopupItems(p.content, f, cols)
	ns.SetBagOffset(p, offset, true)
	p:Show()
end

function ns.ShowCategory(anchor)
	if CursorHasItem() or not anchor.entry or anchor.entry.dropOnly then return end
	if popup and popup.anchor == anchor and popup.key == anchor.entry.sec.key then return end
	local start = debugprofilestop and debugprofilestop()
	ns.CategoryPopupContent()
	Render(anchor)
	Timing("open", start, popup.slotCount)
end

function ns.RefreshCategory()
	if not popup or not popup.anchor then return end
	local b = popup.anchor
	if not CursorHasItem() and b.entry and #b.entry.cells > 0 and not b.entry.dropOnly and b.entry.sec.key == popup.key then
		Render(b)
	else
		ns.CloseCategory()
	end
end
