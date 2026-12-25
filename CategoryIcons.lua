-- WoW-iconen voor vaste groepen en een keuzelijst per karakter.
local _, ns = ...
local icons = {
	quest = "INV_Misc_Book_09", keys = "INV_Misc_Key_03",
	boe = "INV_Chest_Chain_05", other = "INV_Misc_Bag_08", hidden = "Spell_Shadow_EvilEye",
	food = "INV_Misc_Food_14", potions = "INV_Potion_54", scrolls = "INV_Scroll_03",
	consum = "INV_Potion_51", prof = "Trade_BlackSmithing", gear = "INV_Helmet_03",
}
local path = "Interface\\Icons\\"
local function Override(key)
	local c = ns.CatByKey(key)
	if c then return c.icon end
	return ns.CS().categoryIcons and ns.CS().categoryIcons[key]
end

local function Save(key, value)
	local c = ns.CatByKey(key)
	if c then c.icon = value
	else
		local ch = ns.CS()
		ch.categoryIcons = ch.categoryIcons or {}
		ch.categoryIcons[key] = value
	end
	ns.Refresh()
end

function ns.InitCategoryIcon(c)
	if not c.icon then
		c.icon = (c.preset and icons[c.preset]) or ns.SuggestIcon(c.name) or icons.other
	end
	return c
end

function ns.CategoryIcon(key)
	local icon = Override(key)
	if icon then
		if type(icon) == "number" or icon:find("\\", 1, true) then return icon end
		return path .. icon -- eerder opgeslagen korte naam
	end
	if key == "toBank" then return "Interface\\Minimap\\Tracking\\Banker" end
	if key == "grey" then return "Interface\\Minimap\\Tracking\\Repair" end
	return path .. (icons[key] or icons.other)
end

-- Alleen de zichtbare pagina ophalen. De rest komt uit dezelfde bron als WoW-macro's.
local picker
local function LoadProvider(p)
	if not (CreateAndInitFromMixin and IconDataProviderMixin and IconDataProviderExtraType) then return end
	local ok, provider = pcall(CreateAndInitFromMixin, IconDataProviderMixin, IconDataProviderExtraType.Spellbook)
	if not ok or not provider then return end
	p.provider = provider
	local valid, count = pcall(provider.GetNumIcons or provider.GetNumIconsByIndex, provider)
	if valid and type(count) == "number" and count > 0 and provider.GetIconByIndex then
		p.total = p.total + count
		return true
	end
end

local function LoadIcons(p)
	p.total = #ns.IconSuggestions
	if LoadProvider(p) then return end
	-- Oudere clients vullen een tabel die de addon zelf aanlevert.
	p.extra = {}
	for _, name in ipairs({ "GetLooseMacroIcons", "GetLooseMacroItemIcons", "GetMacroIcons", "GetMacroItemIcons" }) do
		if type(_G[name]) == "function" then pcall(_G[name], p.extra) end
	end
	p.total = p.total + #p.extra
end

local function Page(p, n)
	local pages = math.ceil(p.total / #p.buttons)
	p.page = math.max(1, math.min(n, pages))
	p.label:SetText(p.page .. " / " .. pages)
	p.prev:SetEnabled(p.page > 1)
	p.next:SetEnabled(p.page < pages)
	for i, b in ipairs(p.buttons) do
		local index = (p.page-1) * #p.buttons + i
		local tex = ns.IconSuggestions[index]
		if not tex and index <= p.total then
			local pos = index - #ns.IconSuggestions
			tex = p.extra and p.extra[pos] or p.provider:GetIconByIndex(pos)
			if type(tex) == "string" and not tex:find("\\", 1, true) then tex = path .. tex end
		end
		b.texture = tex
		if tex then b:SetNormalTexture(tex) end
		b:SetShown(tex ~= nil)
	end
end

local function Build()
	local p = ns.NewMenu("CarefreeBagIcons", ns.main)
	p:SetSize(272, 234)
	p.buttons = {}
	for i = 1, 48 do
		local b = CreateFrame("Button", nil, p)
		b:SetSize(30, 30)
		b:SetPoint("TOPLEFT", 9 + (i-1)%8 * 32, -8 - math.floor((i-1)/8)*32)
		b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		b:SetScript("OnClick", function(self) Save(p.key, self.texture); p:Hide() end)
		p.buttons[i] = b
	end
	p.label = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	p.label:SetPoint("BOTTOM", 0, 12)
	p.prev, p.next = ns.MakeButton(p, "<", 44), ns.MakeButton(p, ">", 44)
	p.prev:SetPoint("BOTTOMLEFT", 8, 7)
	p.next:SetPoint("BOTTOMRIGHT", -8, 7)
	p.prev:SetScript("OnClick", function() Page(p, p.page-1) end)
	p.next:SetScript("OnClick", function() Page(p, p.page+1) end)
	p:EnableMouseWheel(true)
	p:SetScript("OnMouseWheel", function(_, d) Page(p, p.page-d) end)
	p:HookScript("OnHide", function()
		if p.provider and p.provider.Release then p.provider:Release() end
		p.provider, p.extra = nil, nil
	end)
	ns.main:HookScript("OnHide", function() p:Hide() end)
	return p
end

function ns.ShowIconPicker(anchor, key)
	picker = picker or Build()
	picker.key = key
	picker:ClearAllPoints()
	picker:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT")
	LoadIcons(picker)
	Page(picker, 1)
	ns.ShowMenu(picker)
end
