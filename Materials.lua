-- Beroepskeuzes horen bij het huidige karakter. De groepen bewaren de koppeling,
-- zodat verwijderen en opnieuw aanmaken nooit een oude regel activeert.
local _, ns = ...
local T = ns.T
local known, lastStatus, dialog
-- De eerste twee uur gelden voor de hele installatie, ook zonder statistieken.
local started
ns.OnEvent("PLAYER_LOGIN", "material wait", function() started = GetTime() end)
local function Waiting()
	if not ns.DB.materialWait then return false end
	if not started then return true end
	local now = GetTime()
	local left = ns.DB.materialWait - (now - started)
	started = now
	ns.DB.materialWait = left > 0 and left or nil
	return left > 0
end
ns.OnEvent("PLAYER_LOGOUT", "material wait", Waiting)

local function Clock() return GetServerTime and GetServerTime() or time() end
-- true betekent definitief gesloten, ook bij oude keuzes zonder tijdstip.
local function Quiet(ch, key)
	local value = ch.materialLater and ch.materialLater[key]
	return value == true or (type(value) == "number" and value > Clock())
end
local function Remember(value)
	local ch, key = dialog.character, dialog.question
	if not key then return end
	ch.materialLater = ch.materialLater or {}
	ch.materialLater[key] = value
	ns.Log("material prompt: " .. key .. (value == true and " dismissed" or " deferred for 3 days"))
	dialog.question = nil
end

local function OwnLayout(ch)
	if next(ns.Assign()) or next(ch.manual) or next(ch.hiddenGroups or {}) then return true end
	for _, c in ipairs(ch.cats) do
		if not c.preset or (c.mailTo or "") ~= "" or c.professions then return true end
	end
end

-- Leg alleen de bestaande beroepen vast. Een later geleerd beroep blijft welkom.
local function InitQuestions(ch)
	if ch.materialIntroDone then return end
	if OwnLayout(ch) then
		local saved = ch.materialLater or {}
		ch.materialLater = saved
		saved.materialRole = saved.materialRole or true
		saved.greenRole = saved.greenRole or true
		for id in pairs(known or {}) do saved[id] = saved[id] or true end
	end
	if known then ch.materialIntroDone = true end
end
local primary = { [164]=true, [165]=true, [171]=true, [182]=true, [186]=true,
	[197]=true, [202]=true, [333]=true, [393]=true, [755]=true, [773]=true }

local function ReadProfessions(...)
	-- Een ontbrekende functie of lege stub is geen bevestiging van twee lege vakken.
	if select("#", ...) < 2 then return end
	local result = {}
	for i = 1, 2 do
		local index = select(i, ...)
		if index ~= nil then
			local name, icon, rank, _, _, _, id = GetProfessionInfo(index)
			if not primary[id] or not name or name == "" or not rank or rank < 1 then return end
			result[id] = { name = name, icon = icon }
		end
	end
	return result
end

local function Update()
	if type(GetProfessions) ~= "function" or type(GetProfessionInfo) ~= "function" then
		known = nil
		if lastStatus ~= "unknown" then ns.Log("professions: API unavailable"); lastStatus = "unknown" end
		return
	end
	local ok, result = pcall(function() return ReadProfessions(GetProfessions()) end)
	known = ok and result or nil
	local status = "unknown"
	if known then
		local names = {}
		for _, job in pairs(known) do names[#names + 1] = job.name end
		table.sort(names)
		status = next(known) and table.concat(names, ", ") or "none"
	end
	if status ~= lastStatus then ns.Log("professions: " .. status); lastStatus = status end
end

-- Eerst de grondstof, daarna het verwerkte materiaal. Geen algemene regel voor
-- 'Trade Goods': daar zitten ook eten, gereedschap en onduidelijke onderdelen in.
local uses = {}
local function Materials(ids, ...)
	local jobs = { ... }
	for _, id in ipairs(ids) do uses[id] = jobs end
end
Materials({2770,2771,2772,2775,2776,3858,7911,10620,11370}, 186,755)
Materials({2840,2841,2842,3575,3576,3577,3859,3860,6037,12359,11371}, 164,202,755,186)
Materials({2318,2319,4234,4304,8170,2934,783,4232,4235,8169,8171}, 393,165,197,164,202)
Materials({2589,2592,4306,4338,14047,14256}, 197,202,164,165)
Materials({2447,765,2449,785,2450,2452,2453,3355,3356,3357,3358,3818,3819,3820,3821,
	4625,8831,8836,8838,8839,8845,8846,13463,13464,13465,13466,13467,13468}, 182,171,773)
Materials({10940,10938,10939,10978,11083,11082,11084,11137,11134,11135,11138,11139,
	11176,11174,11175,11177,11178,16204,16202,16203,14343,14344}, 333)

local function Eligible(e, original)
	if ns.viewKey or not known or not uses[e.itemID] or e.quality ~= 1 or e.classID ~= 7 or e.bound or
		e.bindType ~= 0 or not e.bindKnown or e.quest or e.key or (e.equipLoc or "") ~= "" or
		not e.info or e.info.quality ~= 1 or ns.Assign()[e.itemID] or original == "hidden" or
		ns.QuestMaterial(e) then return false end
	local cat = ns.CatByKey(original)
	return original == "other" or (cat and cat.preset == "prof" and (cat.mailTo or "") == "")
end

local function Owner(e)
	for _, id in ipairs(uses[e.itemID]) do if known[id] then return id end end
end

-- Alleen uitrusting die ook na doorlevelen onbruikbaar blijft. Mantels,
-- sieraden en wapens met onzekere vaardigheid houden hun bestaande groep.
local armorLimit = { MAGE=1, PRIEST=1, WARLOCK=1, ROGUE=2, DRUID=2, MONK=2,
	DEMONHUNTER=2, HUNTER=3, SHAMAN=3, EVOKER=3 }
local armorSlot = { INVTYPE_HEAD=true, INVTYPE_SHOULDER=true, INVTYPE_CHEST=true,
	INVTYPE_ROBE=true, INVTYPE_WRIST=true, INVTYPE_HAND=true, INVTYPE_WAIST=true,
	INVTYPE_LEGS=true, INVTYPE_FEET=true }
local wandExcluded = { WARRIOR=true, PALADIN=true, ROGUE=true, HUNTER=true, SHAMAN=true,
	DRUID=true, MONK=true, DEATHKNIGHT=true, DEMONHUNTER=true, EVOKER=true }

local function Green(e, original)
	if original ~= "boe" or e.quality ~= 2 or e.bindType ~= 2 or not e.bindKnown
		or not e.info or e.info.quality ~= 2 or not e.subclassID
		or e.quest or e.bound or ns.Assign()[e.itemID] or (ns.DB.boeMail or "") ~= ""
		or not UnitClass or ns.QuestMaterial(e) then return false end
	local _, class = UnitClass("player")
	if e.classID == 2 and e.subclassID == 19 then return wandExcluded[class] end
	return e.classID == 4 and armorSlot[e.equipLoc] and armorLimit[class]
		and e.subclassID > armorLimit[class] and e.subclassID <= 4
end

local function Destination(ch, role)
	for _, c in ipairs(ch.cats) do
		-- Een AH-groep begint altijd zonder adres. Later ingestelde post is bewust gekozen.
		if c[role] then return c.key, c[role] == "bank" or (c.mailTo or "") ~= "" end
	end
	if ch.uncategorized and ch.uncategorized[role] then return "other" end
end

function ns.MaterialSection(e, original)
	if ns.viewKey or (ns.charKeyUnsure and not ns.UniqueCharacter()) then return end
	if Green(e, original) then return Destination(ns.CS(), "greenRole") end
	if not Eligible(e, original) then return end
	local owner, ch = Owner(e), ns.CS()
	if not owner then return Destination(ch, "materialRole") end
	for _, c in ipairs(ch.cats) do
		if c.professions and c.professions[owner] then return c.key, c.professions[owner] == "mail" end
	end
	if ch.uncategorized and ch.uncategorized[owner] then return "other" end
end

local function NewGroup(name)
	local cats = ns.CS().cats
	if #cats >= 12 then ns.Print(T("at most 12 categories.")); return end
	local c = ns.InitCategoryIcon({ key = ns.NewCatKey(name), name = name })
	cats[#cats + 1] = c
	return c
end

local function Done()
	dialog.question = nil
	dialog:Hide()
	ns.ResetOrder()
	ns.Refresh()
	ns.RefreshConfig()
	ns.CheckMaterials()
end

local function HideTip(button)
	if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
end

-- Zelfde kwaliteitsrand als bij de alleen-lezen tasvakjes in het bankpaneel.
local function TitleIcon(f, label, icon, green)
	if not f.titleIcon then
		local art = f:CreateTexture(nil, "ARTWORK")
		art:SetSize(32, 32)
		art:SetPoint("RIGHT", label, "LEFT", -10, 0)
		f.titleIcon = art
		local border = f:CreateTexture(nil, "OVERLAY")
		border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
		border:SetBlendMode("ADD")
		border:SetPoint("CENTER", art, "CENTER")
		border:SetSize(58, 58)
		local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[2]
		if color then border:SetVertexColor(color.r, color.g, color.b, 0.9)
		else border:SetVertexColor(0.12, 1, 0, 0.9) end
		f.titleBorder = border
	end
	f.titleIcon:SetTexture(icon)
	f.titleIcon:Show()
	f.titleBorder:SetShown(green)
end

local iconLeft, iconSize, iconGap = 12, 16, 8
local textLeft = iconLeft + iconSize + iconGap

-- Losse textuur: de tekstbasislijn en de lengte van de vertaling
-- hebben geen invloed op de plaats of de grootte van het icoon.
local function ButtonContent(b, text, icon)
	b:SetText(text)
	b:SetHeight(icon and 26 or 22)
	if icon then
		if not b.choiceIcon then
			local art = b:CreateTexture(nil, "ARTWORK", nil, 2)
			art:SetSize(iconSize, iconSize)
			art:SetPoint("LEFT", b, "LEFT", iconLeft, 0)
			art:SetTexCoord(5/64, 59/64, 5/64, 59/64)
			b.choiceIcon = art
			local edge = b:CreateTexture(nil, "ARTWORK", nil, 1)
			edge:SetPoint("CENTER", art, "CENTER", 0, 0)
			edge:SetSize(iconSize + 2, iconSize + 2)
			edge:SetColorTexture(0.06, 0.04, 0.03, 1)
			b.choiceEdge = edge
		end
		b.choiceIcon:SetTexture(icon)
	end
	if b.choiceIcon then
		b.choiceIcon:SetShown(icon ~= nil)
		b.choiceEdge:SetShown(icon ~= nil)
	end
	local label = b:GetFontString()
	if label then
		label:ClearAllPoints()
		label:SetPoint("LEFT", b, "LEFT", icon and textLeft or 12, 0)
		label:SetPoint("RIGHT", b, "RIGHT", -12, 0)
		label:SetJustifyH(icon and "LEFT" or "CENTER")
	end
end

local function Texture(path)
	return "|T" .. path .. ":16:16:0:0:64:64:5:59:5:59|t "
end

-- Eén herbruikbaar venster. Teksthoogte volgt de vertaling.
local function Begin(title, body, question, mail, titleIcon)
	if not dialog then
		dialog = ns.NewWindow("CarefreeBagMaterials", nil, 440, 300, 0.96)
		dialog:SetMovable(false)
		dialog:SetScript("OnDragStart", nil)
		ns.AddSideArrow(dialog, true)
		dialog:SetFrameStrata("DIALOG")
		dialog.rows = {}
		dialog.measure = dialog:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		dialog.measure:Hide()
		dialog:SetScript("OnHide", function(f)
			-- Tijdelijk verbergen van de hele interface is geen afwijzing.
			if not f:IsShown() then Remember(true) end
			f.temporarySide = nil
			if f.input then f.input:ClearFocus(); f.suggestions:Hide() end
			for _, b in ipairs(f.buttons) do HideTip(b) end
		end)
	end
	for _, b in ipairs(dialog.buttons or {}) do HideTip(b) end
	if dialog.titleIcon then dialog.titleIcon:Hide(); dialog.titleBorder:Hide() end
	for key, row in pairs(dialog.rows) do
		row:Hide()
		if key:match("^check") then row.label:Hide() end
	end
	if dialog.input then
		dialog.input:ClearFocus()
		dialog.input:Hide()
		dialog.pick:Hide()
		dialog.suggestions:Hide()
	end
	dialog.question, dialog.character = question, ns.CharEntry()
	local width = mail and 302 or 280
	dialog:SetWidth(width + 56)
	dialog.buttons = {}
	local buttonWidth = mail and 92 or 150
	dialog.y, dialog.n = 34, 0
	ns.DockPanel(dialog)
	dialog:Show()
	local function Row(kind, text, click, tip, icon)
		local f = dialog
		f.n = f.n + 1
		local key = kind .. f.n
		local r = f.rows[key]
		if not r then
			if kind == "button" then r = ns.MakeButton(f, "", buttonWidth)
			elseif kind == "check" then
				r = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
				r:SetSize(24, 24)
				r.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
				r.label:SetPoint("LEFT", r, "RIGHT", 3, 0)
			else
				local font = kind == "title" and "GameFontNormalLarge" or kind == "hint" and "GameFontHighlightSmall" or "GameFontHighlight"
				r = f:CreateFontString(nil, "OVERLAY", font)
			end
			f.rows[key] = r
		end
		r:ClearAllPoints()
		if kind == "check" then
			r:SetPoint("TOPLEFT", 28, -f.y)
		else
			r:SetPoint("TOP", 0, -f.y)
			if kind == "button" then
				f.measure:SetText(text)
				buttonWidth = math.max(buttonWidth, math.ceil(f.measure:GetStringWidth() or 160) + (icon and textLeft + 16 or 32))
				f.buttons[#f.buttons + 1] = r
				for _, b in ipairs(f.buttons) do b:SetWidth(buttonWidth) end
				f:SetWidth(math.max(width, buttonWidth) + 56)
				r:SetScript("OnEnter", tip and function(b)
					GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
					GameTooltip:AddLine((icon and Texture(icon) or "") .. text)
					if type(tip) == "function" then tip()
					else GameTooltip:AddLine(tip, 1, 1, 1, true) end
					GameTooltip:Show()
				end or nil)
				r:SetScript("OnLeave", HideTip)
			else
				r:SetWidth(width)
				if kind == "hint" then r:SetTextColor(0.76, 0.85, 0.94) end
			end
		end
		r:Show()
		if kind == "check" then
			r.label:SetText(text)
			r.label:Show()
			r:SetHitRectInsets(0, -math.min(width - 24, (r.label:GetStringWidth() or 240) + 6), 0, 0)
			r:SetScript("OnEnter", tip and function(b)
				GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
				GameTooltip:AddLine(tip, 1, 1, 1, true)
				GameTooltip:Show()
			end or nil)
			r:SetScript("OnLeave", HideTip)
			r:SetScript("OnHide", HideTip)
		elseif kind == "button" then
			ButtonContent(r, text, icon)
		else
			r:SetText(text)
		end
		if click then r:SetScript("OnClick", function(b) HideTip(b); click(b) end) end
		if kind == "title" and titleIcon then
			-- Centreer icoon en tekst samen. Lange vertalingen mogen omlopen.
			r:SetWidth(0)
			r:SetWidth(math.min(width - 42, math.ceil(r:GetStringWidth() or width) + 2))
			local h = math.max(32, r:GetStringHeight())
			r:ClearAllPoints()
			r:SetPoint("CENTER", f, "TOP", 21, -f.y - h / 2)
			TitleIcon(f, r, titleIcon, question == "greenRole")
			f.y = f.y + h + 12
		else
			f.y = f.y + (click and r:GetHeight() or math.max(16, r:GetStringHeight())) + (kind == "button" and 5 or 10)
		end
		f:SetHeight(f.y + 12)
		return r
	end
	Row("title", title)
	if body then Row("body", body) end
	return Row
end

function ns.CloseMaterials()
	-- De tas sluiten of een ander paneel openen is geen antwoord.
	if dialog then dialog.question = nil; dialog:Hide() end
end

-- Eigen karakters eerst, dan WoW-vrienden. Een suggestie is nooit een keuze
-- totdat de speler erop klikt. Geen Battle.net-accountnamen als postadres.
local function RecipientOptions()
	local names, seen = {}, {}
	local function Add(name)
		if (issecretvalue and issecretvalue(name)) or type(name) ~= "string" or name == "" or ns.SameName(name, ns.MyFullName()) then return end
		local key = name:lower()
		if not seen[key] then names[#names + 1], seen[key] = name, true end
	end
	for _, name in ipairs(ns.RecipientNames()) do Add(name) end
	local friends = C_FriendList
	if friends and friends.GetNumFriends and friends.GetFriendInfoByIndex then
		local ok, count = pcall(friends.GetNumFriends)
		if ok and not (issecretvalue and issecretvalue(count)) and type(count) == "number" then
			for i = 1, count do
				local found, info = pcall(friends.GetFriendInfoByIndex, i)
				if found and not (issecretvalue and issecretvalue(info)) and type(info) == "table" then Add(info.name) end
			end
		end
	end
	return names
end

local function AddressField(f, y, value, change)
	if not f.input then
		f.input = ns.NewEdit(f, 248)
		f.pick = ns.MakeButton(f, "|TInterface\\Buttons\\Arrow-Down-Up:14|t", 30)
		f.pick:SetPoint("LEFT", f.input, "RIGHT", 8, 0)
		f.suggestions = CreateFrame("Frame", nil, f)
		f.suggestions:SetFrameLevel(f:GetFrameLevel() + 20)
		f.suggestions:SetPoint("TOPLEFT", f.input, "BOTTOMLEFT", -3, -2)
		f.suggestions:SetSize(258, 104)
		f.suggestions.rows = {}
		for i = 1, 4 do
			local b = ns.MakeButton(f.suggestions, "", 258)
			b:SetPoint("TOPLEFT", 0, -(i - 1) * 23)
			f.suggestions.rows[i] = b
		end
	end
	local box, popup = f.input, f.suggestions
	local names = RecipientOptions()
	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", f, "TOPLEFT", 34, -y)
	box:SetScript("OnTextChanged", nil)
	box:SetText(value)
	box:Show()
	f.pick:Show()
	local function Select(name)
		box:SetText(name)
		change(name)
		box:ClearFocus()
		popup:Hide()
	end
	local function Update(self, user)
		local text = self:GetText():match("^%s*(.-)%s*$")
		change(text)
		local shown = 0
		if user and text ~= "" then
			for _, candidate in ipairs(names) do
				local name = candidate
				if name:lower():find(text:lower(), 1, true) then
					shown = shown + 1
					local b = popup.rows[shown]
					b:SetText(name)
					b:SetScript("OnClick", function() Select(name) end)
					b:Show()
					if shown == #popup.rows then break end
				end
			end
		end
		for i = shown + 1, #popup.rows do popup.rows[i]:Hide() end
		popup:SetShown(shown > 0)
	end
	box:SetScript("OnTextChanged", Update)
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus(); popup:Hide() end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus(); popup:Hide() end)
	box:SetScript("OnEditFocusLost", function() popup:Hide() end)
	f.pick:SetScript("OnClick", function(b)
		popup:Hide()
		local list = {}
		for _, candidate in ipairs(names) do
			local name = candidate
			list[#list + 1] = { text = name, fn = function() Select(name) end }
		end
		if #list == 0 then box:SetFocus() else ns.ChoiceMenu(b, T("Select character"), list) end
	end)
end

-- De mailbox in een bestaande groep wijzigt alleen de postinstellingen.
-- De beroepsvragen mogen daarnaast een nieuwe bestemming aanmaken.
local function EditAddress(cat, role, groupKey)
	role = role or (cat and cat.greenRole and "greenRole" or "materialRole")
	local key = groupKey or (cat and cat.key)
	local title = groupKey and (cat and cat.name or "BoE") or T("Choose your alt")
	local row = Begin(title, T("Which character should receive these items?"), not key and role or nil, true)
	local to = key and ns.MailRecipient(key) or ""
	local mode = key and ns.MailMode(key) or "manual"
	local function CanClear()
		return groupKey and to == "" and ns.MailRecipient(groupKey) ~= ""
	end
	local attach, send, preview, save
	local function Refresh()
		mode = send:GetChecked() and "send" or attach:GetChecked() and "attach" or "manual"
		local valid = to ~= "" and not ns.SameName(to, ns.MyFullName())
		save:SetEnabled(valid or CanClear() or false)
		preview:SetText(valid and (ns.MailModeLabel(nil, mode) .. "  " .. ns.MailIndicator(mode)) or T("no mail"))
	end
	local y = dialog.y
	dialog.y = y + 34
	row("body", T("When you open your mailbox:"))
	attach = row("check", T("Automatically attach items"), function(b)
		if not b:GetChecked() then send:SetChecked(false) end
		Refresh()
	end)
	send = row("check", T("Automatically send mail"), function(b)
		if b:GetChecked() then attach:SetChecked(true) end
		Refresh()
	end, T("Auto send also enables auto attach."))
	attach:SetChecked(mode ~= "manual")
	send:SetChecked(mode == "send")
	preview = row("hint", T("no mail"))
	local actionY = dialog.y
	save = row("button", T("Save"), function()
		if not CanClear() and (to == "" or ns.SameName(to, ns.MyFullName())) then return end
		if cat and ns.CatByKey(cat.key) ~= cat then return end
		local function commit()
			if groupKey then
				ns.SetMailRecipient(groupKey, to)
				if ns.MailMode(groupKey) ~= mode then ns.SetMailMode(groupKey, mode) end
			else
				local title = T("Mail to Alt")
				if role == "greenRole" then title = title .. " (BoE)" end
				local c = cat or NewGroup(title)
				if not c then return end
				c[role] = "bank"
				ns.SetMailRecipient(c.key, to)
				ns.SetMailMode(c.key, mode, true)
			end
			Done()
		end
		ns.WithMailMode(groupKey or (cat and cat.key), mode, commit)
	end)
	dialog.y = actionY
	local cancel = row("button", T("Cancel"), ns.CloseMaterials)
	save:ClearAllPoints()
	save:SetPoint("TOPRIGHT", dialog, "TOP", -4, -actionY)
	cancel:ClearAllPoints()
	cancel:SetPoint("TOPLEFT", dialog, "TOP", 4, -actionY)
	AddressField(dialog, y, to, function(name)
		if name ~= to then
			to = name
			attach:SetChecked(false)
			send:SetChecked(false)
		end
		Refresh()
	end)
	Refresh()
end

function ns.EditAlt(cat, role)
	EditAddress(cat, role)
end

function ns.EditGroupMail(key)
	local cat = ns.CatByKey(key)
	if cat or key == "boe" then EditAddress(cat, nil, key) end
end

local function Icon(name)
	return "Interface\\Icons\\" .. name
end

local function Footer(row, other)
	row("button", T("Leave uncategorized"), other,
		T("Keep these items in Other until you decide where they belong."), ns.CategoryIcon("other"))
	row("button", T("Decide later"), function()
		Remember(Clock() + 3 * 86400)
		dialog:Hide()
	end, T("CarefreeBag will ask again in three days when you open your bags."), Icon("INV_Misc_PocketWatch_01"))
	dialog.y = dialog.y + 6
	row("hint", T("Not sure? Don’t worry. Drag an item where you want it, and I’ll remember."))
end

-- Lees bij aanwijzen de actuele tas. Meerdere stapels tellen als één voorbeeld.
local function Examples(key)
	local seen, count = {}, 0
	for _, e in ipairs(ns.Scan()) do
		if not seen[e.itemID] and ns.SectionOf(e) == key then
			local icon = e.info.iconFileID
			GameTooltip:AddLine((icon and Texture(icon) or "") .. e.name, 1, 1, 1, true)
			seen[e.itemID], count = true, count + 1
			if count == 3 then break end
		end
	end
	if count == 0 then GameTooltip:AddLine(T("Empty"), 0.75, 0.75, 0.75) end
end

local function Other(ch, key)
	ch.uncategorized = ch.uncategorized or {}
	ch.uncategorized[key] = true
	ns.Log("uncategorized: " .. key)
	Done()
end

local function AskProfession(ch, id, job)
	local name = job.name
	ns.Log("profession choice: " .. name)
	local row = Begin(name, T("Where should your %s materials go?"):format(name),
		id, nil, job.icon or ns.SuggestIcon(name))
	local function Choose(c)
		if not known or not known[id] or ns.CharEntry() ~= ch or not c or ns.CatByKey(c.key) ~= c then return end
		c.professions = c.professions or {}
		c.professions[id] = true
		ns.Log("profession " .. id .. ": " .. c.key)
		Done()
	end
	row("button", T("Create a new group"), function() Choose(NewGroup(name)) end,
		T("Create a separate group for your %s materials."):format(name), Icon("INV_Misc_Note_01"))
	row("button", T("Use an existing group"), function()
		local groupRow = Begin(T("Choose a group"), nil, id)
		for _, cat in ipairs(ch.cats) do
			local c = cat
			groupRow("button", c.name,
				function() Choose(c) end, function() Examples(c.key) end, ns.CategoryIcon(c.key))
		end
		if #ch.cats == 0 then groupRow("body", T("Empty")) end
		groupRow("button", T("Back"), function() AskProfession(ch, id, job) end)
	end, T("Keep your %s materials in a group you already have."):format(name), Icon("INV_Misc_Bag_10_Blue"))
	Footer(row, function() Other(ch, id) end)
end

local function AuctionGroup(ch)
	for _, c in ipairs(ch.cats) do
		if (c.materialRole == "ah" or c.greenRole == "ah") and (c.mailTo or "") == "" then return c end
	end
end

local function AskDestination(ch, role, count, itemIcon)
	local green = role == "greenRole"
	local hasJobs = known and next(known)
	local title, body
	if green then
		title = T("What about your green gear?")
		body = count == 1 and T("You have 1 green Bind on Equip (BoE) item. Where would you like to keep it?")
			or T("You have %d green Bind on Equip (BoE) items. Where would you like to keep them?"):format(count)
	elseif hasJobs then
		title = T("Where should your extra materials go?")
		body = count == 1 and T("You have 1 tradeable material that isn't used by your professions. Where would you like to keep it?")
			or T("You have %d tradeable materials that aren't used by your professions. Where would you like to keep them?"):format(count)
	else
		title = T("Where should your materials go?")
		body = T("You haven’t learned a profession yet. Where should I put the crafting materials you collect?")
	end
	ns.Log(role .. " choice: " .. count)
	local icon = green and (itemIcon or "Interface\\Icons\\INV_Helmet_03")
	local row = Begin(title, body, role, nil, icon)
	if green then row("hint", T("These green items can’t be equipped by your class. Gear you can wear stays where it is.")) end
	local ah = AuctionGroup(ch)
	local ahIcon = ah and ns.CategoryIcon(ah.key) or Icon("INV_Misc_Coin_01")
	row("button", T("Sell on the AH"), function()
		local c = AuctionGroup(ch) or NewGroup(T("Sell on the AH"))
		if c then c[role] = "ah"; Done() end
	end, T("Keep these items together to sell them later at the Auction House. Nothing is sold automatically."), ahIcon)
	row("button", T("Mail to Alt"), function() ns.EditAlt(nil, role) end,
		T("Send these items to another character. You can even set up automatic mailing, so every time you open your mailbox, CarefreeBag takes care of it for you!"), Icon("INV_Letter_15"))
	Footer(row, function() Other(ch, role) end)
end

local function Check()
	if not ns.main or not ns.main:IsShown() or ns.bankOpen or ns.viewKey or InCombatLockdown() or
		(dialog and dialog:IsShown()) or ns.SidePanelOpen(dialog) or ns.mail.busy or (MailFrame and MailFrame:IsShown()) then return end
	local ch = ns.CharEntry()
	if not ch or not ns.UniqueCharacter() then return end
	if Waiting() then return end
	InitQuestions(ch)
	for id, job in pairs(known or {}) do
		local answered = Quiet(ch, id) or (ch.skipProfession and ch.skipProfession[id])
			or (ch.uncategorized and ch.uncategorized[id])
		for _, c in ipairs(ch.cats) do
			if c.professions and c.professions[id] then answered = true end
		end
		if not answered then return AskProfession(ch, id, job) end
	end
	local mats = known and not Quiet(ch, "materialRole") and not Destination(ch, "materialRole")
	local gear = not Quiet(ch, "greenRole") and not Destination(ch, "greenRole") and ns.On("boe")
	if not mats and not gear then return end
	local count, greens, itemIcon = 0, 0, nil
	for _, e in ipairs(ns.Scan()) do
		local original = ns.OriginalSection(e)
		if mats and Eligible(e, original) and not Owner(e) then count = count + e.count end
		if gear and Green(e, original) then
			greens = greens + e.count
			itemIcon = itemIcon or e.info.iconFileID
		end
	end
	if count > 0 then AskDestination(ch, "materialRole", count)
	elseif greens > 0 then AskDestination(ch, "greenRole", greens, itemIcon) end
end

function ns.CheckMaterials()
	Update()
	C_Timer.After(0, function() ns.Try("materials", Check) end)
end

-- WoW kan de tassen al vóór BANKFRAME_OPENED openen. Een onderbroken
-- vraag is geen keuze voor 'Decide later' en mag bij de volgende tasopening terugkomen.
ns.OnEvent("BANKFRAME_OPENED", "materials", function()
	if dialog and dialog:IsShown() and dialog.question then
		dialog.question = nil
		dialog:Hide()
	end
end)

-- Alleen de tas zelf opent een vraag, nooit het inloggen.
-- Alleen de standaardnaam uit de vorige ontwikkelversie aanpassen.
local oldAltTitle = { ["Mail to Bank Alt"]=true, ["Naar bankalt sturen"]=true,
	["An Bankcharakter schicken"]=true, ["Envoyer au perso banque"]=true,
	["Enviar al personaje banco"]=true, ["Enviar ao personagem de banco"]=true,
	["Invia al personaggio banca"]=true, ["Отправить банкиру"]=true }
local entered
ns.OnEvent("PLAYER_ENTERING_WORLD", "professions", function()
	Update()
	if not entered then
		local ch = ns.CharEntry()
		if ch and ns.UniqueCharacter() then
			for _, c in ipairs(ch.cats) do
				if c.materialRole == "bank" and oldAltTitle[c.name] then c.name = T("Mail to Alt") end
			end
			if not Waiting() then InitQuestions(ch) end
		end
		entered = true
	end
end)
ns.OnEvent("SKILL_LINES_CHANGED", "professions", function()
	local old = lastStatus
	Update()
	if old ~= lastStatus then
		ns.CloseMaterials()
		ns.Refresh()
		Check()
	end
end)
ns.OnEvent("PLAYER_REGEN_ENABLED", "materials", Check)
