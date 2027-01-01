-- CarefreeBag: BankPanel.lua
-- Paneel naast je tassen: bank en de tassen/bank van je andere karakters (alleen bekijken).
-- Gedeelde namen staan in de addon-tabel `ns` (zie CLAUDE.md).
local ADDON, ns = ...
-- uit eerdere bestanden:
local GAP, Log, MakeButton, MyFullName, NewWindow = ns.GAP, ns.Log, ns.MakeButton, ns.MyFullName, ns.NewWindow
local SectionList, SectionOf, SLOT_TEX, T = ns.SectionList, ns.SectionOf, ns.SLOT_TEX, ns.T

---------------------------------------------------------------------------
-- Paneel naast je tassen: je bank, en de tassen en bank van je andere karakters
-- (alleen bekijken; verplaatsen doe je bij de bankier zoals altijd)
---------------------------------------------------------------------------

local viewer
local viewTiles, viewHeads = {}, {}
local Hits, ViewLayout

-- Goud als tekst met munt-icoontjes.
local function Money(m)
	m = math.floor(m or 0)
	if GetMoneyString then
		local ok, s = pcall(GetMoneyString, m, true)
		if ok and s then return s end
	end
	if GetCoinTextureString then
		local ok, s = pcall(GetCoinTextureString, m)
		if ok and s then return s end
	end
	return tostring(m)
end

-- Goud van een karakter: van jezelf wat je nu hebt, van de rest wat er onthouden is.
local function CharMoney(key)
	if key == ns.charKey then
		local ok, m = pcall(GetMoney)
		if ok and type(m) == "number" then return m end
	end
	local ch = ns.DB.chars[key]
	return ch and ch.snap and ch.snap.money
end

-- Karakters om uit te kiezen: jijzelf eerst, daarna de rest op naam.
local function ViewChars()
	local list, counts = {}, {}
	for key, ch in pairs(ns.DB.chars or {}) do
		if not ch.legacy and (key == ns.charKey or ch.snap) and not ns.StaleKey(key) then
			local name = (ch.snap and ch.snap.name) or (key == ns.charKey and MyFullName()) or key
			counts[name] = (counts[name] or 0) + 1
			list[#list + 1] = { key = key, name = name }
		end
	end
	for _, c in ipairs(list) do
		if counts[c.name] > 1 and c.key:sub(-1) ~= "-" then c.name = c.key end
	end
	table.sort(list, function(a, b)
		if (a.key == ns.charKey) ~= (b.key == ns.charKey) then return a.key == ns.charKey end
		return a.name < b.name
	end)
	return list
end

-- Staat CarefreeBag uit voor dit karakter (AddOns-lijst van WoW)? Dan wordt zijn snapshot nooit
-- bijgewerkt (issue #17/#7). WoW zelf weet dat per karakter: GetAddOnEnableState
-- (retail: C_AddOns.GetAddOnEnableState(addon, karakter); ouder: GetAddOnEnableState(karakter, addon)).
-- 0 = uit. Forever wil de volledige naam ("Voornaam Achternaam"); de voornaam alleen geeft
-- altijd 2 (in het spel getest, 2026-11-20). Naam-Realm: ook zonder realm proberen.
local function EnableState(who)
	if C_AddOns and C_AddOns.GetAddOnEnableState then
		local ok, v = pcall(C_AddOns.GetAddOnEnableState, ADDON, who)
		if ok and type(v) == "number" then return v end
	end
	if GetAddOnEnableState then
		local ok, v = pcall(GetAddOnEnableState, who, ADDON)
		if ok and type(v) == "number" then return v end
	end
	return nil
end

function ns.AddonOffFor(key)
	if key == ns.charKey then return false end
	local ch = ns.DB.chars[key]
	local name = ch and ch.snap and ch.snap.name
	if not name then return false end
	if EnableState(name) == 0 then return true end
	local short = name:match("^([^-]+)-")
	return short ~= nil and EnableState(short) == 0
end

local function ViewTile(i)
	local t = viewTiles[i]
	if not t then
		t = CreateFrame("Button", nil, viewer.content)
		t:SetSize(ns.TILE, ns.TILE)
		t.bg = t:CreateTexture(nil, "BACKGROUND")
		t.bg:SetAllPoints(t)
		t.bg:SetTexture(SLOT_TEX)
		t.icon = t:CreateTexture(nil, "ARTWORK")
		t.icon:SetPoint("TOPLEFT", t, "TOPLEFT", 1, -1)
		t.icon:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", -1, 1)
		t.border = t:CreateTexture(nil, "OVERLAY")
		t.border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
		t.border:SetBlendMode("ADD")
		t.border:SetPoint("CENTER", t, "CENTER", 0, 0)
		t.border:SetSize(ns.TILE * 1.8, ns.TILE * 1.8)
		t.count = t:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
		t.count:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", -2, 2)
		t:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		t:SetScript("OnEnter", function(self)
			if not self.link then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			pcall(GameTooltip.SetHyperlink, GameTooltip, self.link)
			GameTooltip:Show()
		end)
		t:SetScript("OnLeave", function() GameTooltip:Hide() end)
		t:SetScript("OnClick", function(self)
			if self.link and HandleModifiedItemClick then pcall(HandleModifiedItemClick, self.link) end
		end)
		viewTiles[i] = t
	end
	t:Show()
	return t
end

local function ViewHead(i)
	local h = viewHeads[i]
	if not h then
		h = viewer.content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		h:SetJustifyH("LEFT")
		h.toggle = CreateFrame("Button", nil, viewer.content)
		h.toggle:SetSize(15, 15)
		h.toggle:SetScript("OnClick", function(self)
			self.state[self.key] = not self.state[self.key]
			ViewLayout()
		end)
		viewHeads[i] = h
	end
	h:ClearAllPoints()
	h:Show()
	return h
end

---------------------------------------------------------------------------
-- Zoek-hits op de bank en bij je andere karakters
---------------------------------------------------------------------------

local function Matches(r)
	if ns.searchText == "" then return false end
	local name = ((r.l or ""):lower():match("%[(.-)%]") or "")
	return name:find(ns.searchText, 1, true) ~= nil
end

-- Aantal vakjes met een hit in de tassen ("bags") of bank ("bank") van een karakter.
function Hits(key, part)
	if ns.searchText == "" then return 0 end
	local ch = ns.DB.chars[key]
	local rows = ch and ch.snap and ch.snap[part]
	local n = 0
	for _, r in ipairs(rows or {}) do if Matches(r) then n = n + 1 end end
	return n
end

-- Waar het eerst gevonden wordt: eigen bank, dan andere karakters (tassen, dan bank).
local function FirstHit()
	if Hits(ns.charKey, "bank") > 0 then return ns.charKey, "bank" end
	for _, c in ipairs(ViewChars()) do
		if c.key ~= ns.charKey then
			if Hits(c.key, "bags") > 0 then return c.key, "bags" end
			if Hits(c.key, "bank") > 0 then return c.key, "bank" end
		end
	end
end

-- Alle hits buiten je eigen tassen (voor het getal op de knop Bank & alts).
local function OtherHits()
	local n = 0
	for _, c in ipairs(ViewChars()) do
		n = n + Hits(c.key, "bank")
		if c.key ~= ns.charKey then n = n + Hits(c.key, "bags") end
	end
	return n
end

-- Karakter met hits: kies het deel (tassen of bank) waar het zit.
local function PartWithHits(key, current)
	if key == ns.charKey then return "bank" end
	if Hits(key, current or "bags") > 0 then return current or "bags" end
	if Hits(key, "bags") > 0 then return "bags" end
	if Hits(key, "bank") > 0 then return "bank" end
	return current
end

---------------------------------------------------------------------------
local function ClassInfo(key)
	local ch = ns.DB.chars[key]
	local snap = ch and ch.snap
	local class = snap and snap.class or (key == ns.charKey and UnitClass and select(2, UnitClass("player")))
	return class, class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
end

local function CharacterLabel(key, name)
	local class, color = ClassInfo(key)
	local icon = ""
	local atlas = class and "classicon-" .. class:lower()
	if atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
		icon = "|A:" .. atlas .. ":16:16|a "
	elseif class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class] then
		local t = CLASS_ICON_TCOORDS[class]
		icon = ("|TInterface\\TargetingFrame\\UI-Classes-Circles:16:16:0:0:256:256:%d:%d:%d:%d|t "):format(
			t[1]*256, t[2]*256, t[3]*256, t[4]*256)
	end
	if color then
		local function byte(v) return math.floor(v * 255 + 0.5) end
		name = ("|cff%02x%02x%02x%s|r"):format(byte(color.r), byte(color.g), byte(color.b), name)
	end
	return icon .. name
end

local function CharacterChoices()
	local choices = {}
	for _, c in ipairs(ViewChars()) do
		local key = c.key
		local n = Hits(key, "bank") + (key ~= ns.charKey and Hits(key, "bags") or 0)
		local label = CharacterLabel(key, c.name)
		if key == ns.charKey then label = label .. " " .. T("(you)") end
		if n > 0 then label = label .. " |cffffd100" .. n .. "|r" end
		choices[#choices + 1] = {
			text = ns.MenuMark(key == viewer.key) .. label,
			fn = function()
				viewer.key = key
				viewer.part = PartWithHits(key, viewer.part)
				viewer.scroll:SetVerticalScroll(0)
				ViewLayout()
			end,
		}
	end
	return choices
end

local function GoldTooltip(self)
	local list = ViewChars()
	for _, c in ipairs(list) do c.money = CharMoney(c.key) or 0 end
	table.sort(list, function(a, b)
		if a.money == b.money then return a.name < b.name end
		return a.money > b.money
	end)
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:AddLine(T("All characters: %s"):format(viewer.goldText))
	for _, c in ipairs(list) do
		GameTooltip:AddDoubleLine(CharacterLabel(c.key, c.name), Money(c.money), 1, 1, 1, 1, 1, 1)
	end
	GameTooltip:Show()
end

-- Alleen de bank gebruikt deze indeling. Post- en verkoopregels blijven in de tassen.
local function BankSection(e, titles)
	if ns.Hidden()[e.itemID] then return "hidden" end
	local key = ns.AssignedGroup(e)
	if key and titles[key] then return key end
	if e.quest and ns.DB.questAuto and titles.quest then return "quest" end
	local best
	for _, c in ipairs(ns.CS().cats) do
		local preset = titles[c.key] and ns.PRESET[c.preset]
		if preset and (not best or preset.rank < best.rank) and preset.match(e) then
			best, key = preset, c.key
		end
	end
	if best then return key end
	if ns.PRESET.prof.match(e) then return "bankMaterials" end
	return "other"
end

local function BankTitle(sec)
	if sec.fixed then
		if sec.key == "quest" or sec.key == "other" or sec.key == "keys" then return sec.title end
		return
	end
	local cat = ns.CatByKey(sec.key)
	if cat.materialRole or cat.greenRole or sec.title:lower() == "to ah" then return end
	if sec.mailTo and not cat.preset and not cat.professions then return end
	if cat.preset == "prof" then return T("Materials") end
	return sec.title
end

function ViewLayout()
	if not viewer or not viewer:IsShown() then return end
	for _, t in ipairs(viewTiles) do t:Hide() end
	for _, h in ipairs(viewHeads) do h:Hide(); h.toggle:Hide() end
	-- Standaard: de bank van het karakter waarmee je speelt.
	-- De tijdelijke sleutel zonder realm kan zijn vervangen terwijl het paneel open stond.
	if not ns.DB.chars[viewer.key] then viewer.key, viewer.part = ns.charKey, "bank" end
	viewer.part = viewer.part or "bank"
	-- Je eigen tassen staan al rechts open: bij jezelf alleen de bank.
	if viewer.key == ns.charKey then viewer.part = "bank" end
	viewer.tabs.bags:SetShown(viewer.key ~= ns.charKey)
	viewer.tabs.bank:Show()
	local choice = { key = viewer.key, part = viewer.part }
	local ch = ns.DB.chars[choice.key]
	local me = choice.key == ns.charKey
	local chars = ViewChars()
	local who = choice.key
	for _, c in ipairs(chars) do if c.key == choice.key then who = c.name; break end end
	viewer.character:SetDefaultText(CharacterLabel(choice.key, who))
	if viewer.character.GenerateMenu then viewer.character:GenerateMenu() end
	local stateKey = choice.key .. ":" .. choice.part
	viewer.collapsed[stateKey] = viewer.collapsed[stateKey] or {}
	local collapsed = viewer.collapsed[stateKey]
	-- Tassen/Bank: gekozen = gouden tekst met gouden streep eronder, de andere grijs.
	for _, part in ipairs({ "bags", "bank" }) do
		local b = viewer.tabs[part]
		local n = Hits(choice.key, part)
		local icon = part == "bank" and "|TInterface\\Minimap\\Tracking\\Banker:16:16:0:0|t " or "|TInterface\\Icons\\INV_Misc_Bag_08:16:16:0:0:64:64:5:59:5:59|t "
		b:SetText(icon .. (part == "bank" and T("Bank") or T("Bags")) .. (n > 0 and (" |cffffd100" .. n .. "|r") or ""))
		b:SetWidth(math.max(60, (b.label:GetStringWidth() or 40) + 20))
		local on = part == choice.part
		b.sel:SetShown(on)
		if on then b.label:SetTextColor(1, 0.82, 0) else b.label:SetTextColor(0.6, 0.6, 0.6) end
	end
	local s = ch and ch.snap
	local rows = s and s[choice.part]
	local stamp = s and s[choice.part .. "Time"]
	local note = ""
	if not (choice.key == ns.charKey and choice.part == "bank" and ns.bankOpen) and stamp and date then
		note = T("Updated %s"):format(date("%d-%m %H:%M", stamp))
	end
	-- vrije vakjes van wat je bekijkt
	local free, slots = s and s[choice.part .. "Free"], s and s[choice.part .. "Slots"]
	local bar = viewer.bar
	bar.note, bar.free, bar.slots = note, free, slots
	if free and slots and slots > 0 then
		ns.FillBar(bar, slots - free, slots)
	else
		bar:SetValue(0)
		bar.text:SetText("?")
	end
	local cols = 10
	local width = cols * (ns.TILE + GAP) - GAP
	local room = width - 90 - viewer.tabs.bank:GetWidth()
	if not me then room = room - viewer.tabs.bags:GetWidth() - 8 end
	viewer.character:SetWidth(math.max(100, room))
	local y = 0
	-- CFB staat uit voor dat karakter: zeg dat erbij, anders lijkt het alsof het klopt.
	viewer.offWarn = not me and ns.AddonOffFor(choice.key) or nil
	if viewer.offWarn then
		viewer.offNote:ClearAllPoints()
		viewer.offNote:SetPoint("TOPLEFT", viewer.content, "TOPLEFT", 0, 0)
		viewer.offNote:SetWidth(width)
		viewer.offNote:SetText("|cffff9900" .. T("CarefreeBag is off for this character, so this is not up to date. Turn it on under AddOns on the character select screen.") .. "|r")
		viewer.offNote:Show()
		y = math.ceil((viewer.offNote:GetStringHeight() or 30) + 10)
	else
		viewer.offNote:Hide()
	end
	if not rows then
		local h = ViewHead(1)
		h:SetPoint("TOPLEFT", viewer.content, "TOPLEFT", 0, -y)
		h:SetWidth(width)
		h:SetText("|cffaaaaaa" .. (choice.part == "bank" and T("Visit a banker once to see this bank here.")
			or T("Log in with this character once to see its bags here.")) .. "|r")
		y = y + 40
	else
		-- Indelen met de groepen van dat karakter.
		local bySec, order, titles = {}, {}, {}
		local ok, err = pcall(function()
			ns.viewKey = choice.key
			local bank = choice.part == "bank"
			for _, sec in ipairs(SectionList()) do
				local title = sec.title
				if bank then title = BankTitle(sec) end
				if bank and sec.key == "other" then
					order[#order + 1] = "bankMaterials"
					titles.bankMaterials = T("Materials")
				end
				if title then order[#order + 1] = sec.key; titles[sec.key] = title end
			end
			for _, r in ipairs(rows) do
				local e = { itemID = r.id, quality = r.q or 1, bound = r.b, quest = r.qu, bindType = r.bt or 0,
					classID = r.c, subclassID = r.s, equipLoc = r.e, key = r.k, copyKey = r.copy }
				local sec = bank and BankSection(e, titles) or SectionOf(e)
				if sec ~= "hidden" and not titles[sec] then sec = "other" end
				if sec ~= "hidden" then
					bySec[sec] = bySec[sec] or {}
					table.insert(bySec[sec], r)
				end
			end
		end)
		ns.viewKey = nil
		if not ok then Log("viewer: " .. tostring(err)) end
		if not titles.other then order[#order + 1] = "other"; titles.other = T("Other") end
		local nt, nh = 0, 0
		for _, key in ipairs(order) do
			local list = bySec[key]
			if list and #list > 0 then
				table.sort(list, function(a, b)
					if (a.q or 1) ~= (b.q or 1) then return (a.q or 1) > (b.q or 1) end
					return (a.l or "") < (b.l or "")
				end)
				nh = nh + 1
				local h = ViewHead(nh)
				h:SetPoint("TOPLEFT", viewer.content, "TOPLEFT", 18, -y)
				h:SetWidth(width - 18)
				h:SetText(titles[key])
				local toggle = h.toggle
				toggle.key, toggle.state = key, collapsed
				toggle:ClearAllPoints()
				toggle:SetPoint("TOPLEFT", viewer.content, "TOPLEFT", 0, -y)
				local folded = collapsed[key]
				if folded then
					for _, row in ipairs(list) do if Matches(row) then folded = false; break end end
				end
				ns.SetRedKit(toggle, folded and "128-redbutton-plus" or "128-redbutton-minus",
					folded and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
				toggle:Show()
				if folded then list = {} end
				y = y + 18
				-- "Show stacks together" uit (#34): elke onthouden stapel een eigen vakje.
				-- Oude snapshots zonder r.st: één vakje tot de tas/bank opnieuw onthouden is.
				if not ns.StacksTogether() then
					local split = {}
					for _, r in ipairs(list) do
						if r.st and #r.st > 1 then
							for _, n in ipairs(r.st) do
								local c = {}
								for k, v in pairs(r) do c[k] = v end
								c.n, c.st = n, nil
								split[#split + 1] = c
							end
						else
							split[#split + 1] = r
						end
					end
					list = split
				end
				for idx, r in ipairs(list) do
					nt = nt + 1
					local t = ViewTile(nt)
					local col = (idx - 1) % cols
					if idx > 1 and col == 0 then y = y + ns.TILE + GAP end
					t:SetPoint("TOPLEFT", viewer.content, "TOPLEFT", col * (ns.TILE + GAP), -y)
					t.link = r.l
					t.icon:SetTexture(r.i or (C_Item.GetItemIconByID and C_Item.GetItemIconByID(r.id)) or 134400)
					t.count:SetText((r.n or 1) > 1 and r.n or "")
					local q = r.q or 1
					if q >= 2 and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q] then
						local c = ITEM_QUALITY_COLORS[q]
						t.border:SetVertexColor(c.r, c.g, c.b, 0.9); t.border:Show()
					else
						t.border:Hide()
					end
					-- zoekbalk van je tassen telt hier ook
					local match = ns.searchText == "" or Matches(r)
					t.icon:SetDesaturated(not match)
					t:SetAlpha(match and 1 or 0.3)
				end
				y = y + (folded and 0 or ns.TILE + GAP) + 6
			end
		end
		if nh == 0 then
			local h = ViewHead(nh + 1)
			h:SetPoint("TOPLEFT", viewer.content, "TOPLEFT", 0, -y)
			h:SetText("|cffaaaaaa" .. T("Empty") .. "|r")
			y = y + 20
		end
	end
	local total = 0
	for _, c in ipairs(chars) do total = total + (CharMoney(c.key) or 0) end
	viewer.goldText = Money(total)
	viewer.gold.label:SetText(viewer.goldText)
	viewer.gold:SetWidth((viewer.gold.label:GetStringWidth() or 120) + 8)
	local h = math.max(40, math.min(y, math.max(200, (UIParent:GetHeight() or 800) - 234)))
	viewer.content:SetSize(width, math.max(y, 1))
	viewer.scroll:SetSize(width, h)
	viewer.scrollMax = math.max(0, y - h)
	viewer.scroll:SetVerticalScroll(math.min(viewer.scroll:GetVerticalScroll() or 0, viewer.scrollMax))
	viewer:SetSize(width + ns.PAD * 2, h + 54 + ns.TILE + ns.PAD)
end

local function BuildViewer()
	viewer = NewWindow("CarefreeBagViewer", nil, 300, 200, 0.95)
	viewer:SetMovable(false)
	viewer:SetScript("OnDragStart", nil)
	viewer.collapsed = {}
	viewer.character = ns.ActionDropdown(viewer, 180, CharacterChoices)
	viewer.character:SetPoint("TOPLEFT", viewer, "TOPLEFT", 34, -13)
	viewer.tabs = {}
	local prev = viewer.character
	for _, part in ipairs({ "bank", "bags" }) do
		local b = CreateFrame("Button", nil, viewer)
		b:SetSize(60, 22)
		b:SetPoint("LEFT", prev, "RIGHT", 6, 0)
		prev = b
		b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		b.label:SetPoint("CENTER", b, "CENTER", 0, 1)
		-- gekozen: zachte gloed zoals een gekozen regel in het questlog
		b.sel = b:CreateTexture(nil, "BACKGROUND")
		b.sel:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
		b.sel:SetBlendMode("ADD")
		b.sel:SetVertexColor(1, 0.82, 0.3, 0.8)
		b.sel:SetAllPoints(b)
		b.sel:Hide()
		b:SetScript("OnEnter", function(self) if not self.sel:IsShown() then self.label:SetTextColor(1, 1, 1) end end)
		b:SetScript("OnLeave", function(self) if not self.sel:IsShown() then self.label:SetTextColor(0.6, 0.6, 0.6) end end)
		b.SetText = function(self, s) self.text = s; self.label:SetText(s) end
		b:SetText(part == "bank" and T("Bank") or T("Bags"))
		b:SetScript("OnClick", function()
			if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB) end
			viewer.part = part; viewer.scroll:SetVerticalScroll(0); ViewLayout()
		end)
		viewer.tabs[part] = b
	end
	viewer.scroll = CreateFrame("ScrollFrame", nil, viewer)
	viewer.scroll:SetPoint("TOPLEFT", viewer, "TOPLEFT", ns.PAD, -54)
	ns.BuildCategoryFooter(viewer)
	viewer.footer.edge:Show()
	local bar = ns.NewBar(viewer.footer, nil, 85, 10)
	viewer.bar = bar
	bar:SetPoint("LEFT", viewer.footer, "LEFT", 10, 0)
	bar:EnableMouse(true)
	bar:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		if self.free then GameTooltip:AddLine(T("Free slots: %s of %s"):format(self.free, self.slots)) end
		if self.note ~= "" then GameTooltip:AddLine(self.note, 0.8, 0.8, 0.8) end
		GameTooltip:Show()
	end)
	local gold = CreateFrame("Button", nil, viewer.footer)
	viewer.gold = gold
	gold:SetPoint("RIGHT", viewer.footer, "RIGHT", -8, 0)
	gold:SetHeight(26)
	gold.label = gold:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	gold.label:SetPoint("RIGHT")
	gold:SetScript("OnEnter", GoldTooltip)
	gold:SetScript("OnLeave", function() GameTooltip:Hide() end)
	viewer.content = CreateFrame("Frame", nil, viewer.scroll)
	viewer.scroll:SetScrollChild(viewer.content)
	viewer.offNote = viewer.content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	viewer.offNote:SetJustifyH("LEFT")
	viewer.offNote:Hide()
	viewer.scroll:EnableMouseWheel(true)
	viewer.scroll:SetScript("OnMouseWheel", function(self, delta)
		local v = (self:GetVerticalScroll() or 0) - delta * (ns.TILE + GAP)
		self:SetVerticalScroll(math.max(0, math.min(viewer.scrollMax or 0, v)))
	end)
	viewer:SetScript("OnShow", ViewLayout)
	viewer:SetScript("OnHide", function()
		viewer.autoOpened = nil
		-- zelf dichtgedaan tijdens het zoeken: niet meteen weer openen
		if ns.searchText ~= "" then viewer.noAuto = true end
	end)
	-- Vast naast je tassen (links of rechts, pijltje wisselt), en dicht als je tassen dichtgaan.
	ns.AddSideArrow(viewer)
	ns.DockPanel(viewer)
	ns.main:HookScript("OnHide", function() viewer:Hide(); viewer.noAuto = nil end)
end

ns.ViewRefresh = function() if viewer and viewer:IsShown() then ViewLayout() end end

local function OpenViewer(key, part)
	if not viewer then BuildViewer() end
	-- Opties en bankpaneel zitten op dezelfde plek: één tegelijk.
	ns.CloseMaterials()
	if ns.HideConfig then ns.HideConfig() end
	if viewer.key ~= key or viewer.part ~= part then viewer.scroll:SetVerticalScroll(0) end
	viewer.key, viewer.part = key, part
	ns.DockPanel(viewer) -- kant kan per karakter verschillen
	if viewer:IsShown() then ViewLayout() else viewer:Show() end
end

ns.ToggleViewer = function()
	if viewer and viewer:IsShown() then viewer:Hide(); return end
	-- Knop Bank & alts: altijd eerst je eigen bank (issue #18), ook als er zoek-hits bij een alt zijn
	-- (die zie je in de karakterkeuze). Alleen tijdens het typen springt het paneel naar hits.
	if ns.StatsCount then ns.StatsCount("bk") end -- gebruiksstatistieken (Stats.lua)
	OpenViewer(nil, nil)
end

ns.HideViewer = function() if viewer then viewer:Hide() end end

-- Getal en gloed op de knop Bank & alts: hits buiten je eigen tassen.
local function UpdateBadge()
	local btn = ns.main and ns.main.bankBtn
	if not btn then return end
	if not btn.hits then
		btn.hits = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
		btn.hits:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 4, -3)
		btn.hits:SetTextColor(1, 0.82, 0)
		btn.glow = btn:CreateTexture(nil, "OVERLAY", nil, 6)
		btn.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
		btn.glow:SetBlendMode("ADD")
		btn.glow:SetVertexColor(1, 0.82, 0)
		btn.glow:SetSize(btn:GetWidth() * 1.9, btn:GetHeight() * 1.9)
		btn.glow:SetPoint("CENTER")
		btn.glow:Hide()
	end
	local n = OtherHits()
	btn.hits:SetText(n > 0 and n or "")
	btn.glow:SetShown(n > 0)
end

-- Zoektekst veranderd (vanuit de zoekbalk van je tassen).
local searchCounted = false
ns.OnSearch = function()
	UpdateBadge()
	-- gebruiksstatistieken (Stats.lua): één keer per zoekopdracht, vanaf 2 tekens
	if #(ns.searchText or "") < 2 then searchCounted = false
	elseif not searchCounted then searchCounted = true; if ns.StatsCount then ns.StatsCount("sr") end end
	if ns.searchText == "" then
		if viewer then
			viewer.noAuto = nil
			if viewer.autoOpened then viewer:Hide() end
		end
		ns.ViewRefresh()
		return
	end
	local key, part = FirstHit()
	if not key then ns.ViewRefresh(); return end
	if not viewer or not viewer:IsShown() then
		if viewer and viewer.noAuto then return end
		OpenViewer(key, part)
		viewer.autoOpened = true
	elseif Hits(viewer.key, viewer.part) == 0 then
		-- hier niets gevonden: spring naar waar het wel zit
		viewer.key, viewer.part = key, part
		viewer.scroll:SetVerticalScroll(0)
		ViewLayout()
	else
		ViewLayout()
	end
end

---------------------------------------------------------------------------
-- Events: bank open/dicht
---------------------------------------------------------------------------

ns.OnEvent("BANKFRAME_OPENED", "bank", function()
	ns.bankOpen = true
	ns.SnapBank()
	if ns.ViewRefresh then ns.ViewRefresh() end
end)
-- Een vakje uit CFB naar de bank slepen (Johans wens, 1.10.1): WoW verplaatst één stapel (de
-- grootste, `g.rep`); landt die in de bank, dan zetten wij de andere stapels van dat vakje erachteraan,
-- zodat alles (bijv. 5+3 = 8) in de bank komt. Rechtsklik en Shift-klik (splitsen) blijven gewoon WoW.
-- Eerst bij een bankstapel met plek, anders een leeg bankvakje. Eén stapel per stap (WoW moet bijwerken).
local function BankSpot(id)
	local empty
	for _, bag in ipairs(ns.BankBags()) do
		for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if not info then
				if not empty then
					local okF, _, family = pcall(C_Container.GetContainerNumFreeSlots, bag)
					if not okF or (family or 0) == 0 then empty = { bag = bag, slot = slot } end
				end
			elseif info.itemID == id and not info.isLocked then
				local okS, max = pcall(function() return select(8, C_Item.GetItemInfo(id)) end)
				if okS and max and (info.stackCount or 1) < max then return { bag = bag, slot = slot } end
			end
		end
	end
	return empty
end

ns.BankSpot = BankSpot -- ook voor "Keep N" (Stock.lua)

local function BankCount(id)
	local n = 0
	for _, bag in ipairs(ns.BankBags()) do
		for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.itemID == id then n = n + (info.stackCount or 1) end
		end
	end
	return n
end

local function MoveRestToBank(g, rest)
	local moved, steps = 0, 0
	local function step()
		steps = steps + 1
		if not ns.bankOpen or CursorHasItem() or steps > 30 then return end -- noodrem
		local it = table.remove(rest, 1)
		if not it then
			if moved > 0 then Log("bank: moved the rest of " .. tostring(g.itemID) .. " (" .. moved .. " move(s))") end
			return
		end
		local info = C_Container.GetContainerItemInfo(it.bag, it.slot)
		if info and info.itemID == it.itemID and not ns.SetProtected(it, "AutoBank") then
			if info.isLocked then
				table.insert(rest, 1, it) -- WoW is nog bezig: straks opnieuw
			else
				local spot = BankSpot(it.itemID)
				if not spot then Log("bank: no room for the rest of " .. tostring(it.itemID)); return end
				C_Container.PickupContainerItem(it.bag, it.slot)
				C_Container.PickupContainerItem(spot.bag, spot.slot)
				-- bankstapel vol geraakt: wat over is terug in hetzelfde tasvakje (WoW doet dat soms zelf)
				if CursorHasItem() then C_Container.PickupContainerItem(it.bag, it.slot) end
				moved = moved + 1
				table.insert(rest, 1, it) -- nog iets over in dit vakje? dan de volgende stap opnieuw
			end
		end
		C_Timer.After(0.3, step)
	end
	step()
end

-- Vakje opgepakt (klik of slepen). Zodra het van de muis af is: kijken of het in de bank landde
-- (bankvoorraad van dit item gegroeid en het opgepakte tasvakje leeg). Ergens anders heen of
-- teruggelegd = niets doen. Shift (splitsen) en andere toetsen: niets doen.
local pickup
function ns.BankPickup(g, bag, slot)
	if not ns.bankOpen or not ns.BankBags then return end
	if (IsShiftKeyDown and IsShiftKeyDown()) or (IsControlKeyDown and IsControlKeyDown()) or (IsAltKeyDown and IsAltKeyDown()) then return end
	if not g or not g.slots or #g.slots < 2 then return end
	if pickup and pickup.bag == bag and pickup.slot == slot then return end -- klik én slepen: één keer
	local rest = {}
	for _, e in ipairs(g.slots) do
		if not (e.bag == bag and e.slot == slot) then rest[#rest + 1] = { bag = e.bag, slot = e.slot, itemID = e.itemID } end
	end
	local me = { bag = bag, slot = slot, id = g.itemID, before = BankCount(g.itemID) }
	pickup = me
	local waits = 0
	local function check()
		if pickup ~= me then return end
		waits = waits + 1
		if not ns.bankOpen or waits > 100 then pickup = nil; return end -- ~30 s: laat maar
		if CursorHasItem() then C_Timer.After(0.3, check); return end
		local info = C_Container.GetContainerItemInfo(bag, slot)
		if info and info.isLocked then C_Timer.After(0.3, check); return end -- WoW is nog bezig
		pickup = nil
		if info and info.itemID == me.id then return end -- teruggelegd of maar een deel
		if BankCount(me.id) <= me.before then return end -- niet in de bank
		MoveRestToBank(g, rest)
	end
	C_Timer.After(0.3, check)
end

-- Bij het sluiten niet meer uitlezen: dan is de bank al (deels) leeg.
ns.OnEvent("BANKFRAME_CLOSED", "bank", function() ns.bankOpen = false end)
local function BankChanged()
	if not ns.bankOpen then return end
	ns.SnapBank()
	if ns.ViewRefresh then ns.ViewRefresh() end
end
ns.OnEvent("PLAYERBANKSLOTS_CHANGED", "bank", BankChanged)
ns.OnEvent("PLAYERBANKBAGSLOTS_CHANGED", "bank", BankChanged)
