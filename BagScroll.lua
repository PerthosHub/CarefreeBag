-- De standaard WoW-scrollbalk van het questlog, gekoppeld aan onze ScrollFrame.
local _, ns = ...

local function Build(owner)
	local function Move(_, fraction)
		if not owner.syncing then owner.scroll:SetVerticalScroll(fraction * owner.scrollMax) end
	end
	local ok, bar = pcall(CreateFrame, "EventFrame", nil, owner, "MinimalScrollBar")
	if ok and bar and bar.Init and bar.RegisterCallback and bar.SetScrollPercentage then
		bar:RegisterCallback("OnScroll", Move, owner)
		owner.nativeScroll = true
	else
		-- Oudere clients hebben alleen de klassieke Blizzard-slider.
		if ok and bar then bar:Hide() end
		bar = CreateFrame("Slider", nil, owner, "UIPanelScrollBarTemplate")
		bar:SetMinMaxValues(0, 1)
		bar:SetScript("OnValueChanged", Move)
	end
	local inset = owner.nativeScroll and 0 or 16
	bar:SetPoint("TOPLEFT", owner.scroll, "TOPRIGHT", 1, -inset)
	bar:SetPoint("BOTTOMLEFT", owner.scroll, "BOTTOMRIGHT", 1, inset)
	-- De uitsparingen van de Blizzard-balk mogen geen itemranden doorlaten.
	bar:SetFrameLevel(owner.scroll:GetFrameLevel() + 10)
	bar.backing = bar:CreateTexture(nil, "BACKGROUND", nil, -8)
	bar.backing:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, inset)
	bar.backing:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -inset)
	bar.backing:SetColorTexture(0.085, 0.075, 0.065, 1)
	bar:EnableMouseWheel(true)
	bar:SetScript("OnMouseWheel", function(_, delta)
		ns.SetBagOffset(owner, (owner.scroll:GetVerticalScroll() or 0) - delta * (ns.TILE + ns.GAP))
	end)
	owner.scrollBar = bar
end

function ns.SetBagOffset(owner, offset, resized)
	local limit = owner.scrollMax or 0
	offset = math.max(0, math.min(limit, offset))
	owner.scroll:SetVerticalScroll(offset)
	if not owner.scrollBar then Build(owner) end
	local bar = owner.scrollBar
	if owner == ns.main and limit > 0 then
		local inset = owner.nativeScroll and 0 or 16
		bar:ClearAllPoints()
		bar:SetPoint("TOPLEFT", owner.scroll, "TOPRIGHT", ns.style.padding, -inset)
		bar:SetPoint("BOTTOMLEFT", owner.scroll, "BOTTOMRIGHT", ns.style.padding, inset)
	end
	bar:SetShown(limit > 0)
	if limit <= 0 then return end
	owner.syncing = true
	if owner.nativeScroll then
		local view = owner.scroll:GetHeight()
		if resized then bar:Init(view / (view + limit), math.min(1, (ns.TILE + ns.GAP) / limit)) end
		bar:SetScrollPercentage(offset / limit, true)
	else
		bar:SetValueStep(math.min(1, (ns.TILE + ns.GAP) / limit))
		bar:SetValue(offset / limit)
	end
	owner.syncing = nil
end
