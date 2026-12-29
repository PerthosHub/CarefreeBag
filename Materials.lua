-- Beroepskeuzes horen bij het huidige karakter. De groepen bewaren de koppeling,
-- zodat verwijderen en opnieuw aanmaken nooit een oude regel activeert.
local _, ns = ...
local T = ns.T
local known, lastStatus, dialog
local primary = { [164]=true, [165]=true, [171]=true, [182]=true, [186]=true,
	[197]=true, [202]=true, [333]=true, [393]=true, [755]=true, [773]=true }

local function ReadProfessions(...)
	-- Een ontbrekende functie of lege stub is geen bevestiging van twee lege vakken.
	if select("#", ...) < 2 then return end
	local result = {}
	for i = 1, 2 do
		local index = select(i, ...)
		if index ~= nil then
			local name, _, rank, _, _, _, id = GetProfessionInfo(index)
			if not primary[id] or not name or name == "" or not rank or rank < 1 then return end
			result[id] = name
		end
	end
	return result
end

local function Update()
	if type(GetProfessions) ~= "function" or type(GetProfessionInfo) ~= "function" then
		known = nil
		if not lastStatus then ns.Log("professions: API unavailable"); lastStatus = "unknown" end
		return
	end
	local ok, result = pcall(function() return ReadProfessions(GetProfessions()) end)
	known = ok and result or nil
	local status = "unknown"
	if known then
		local names = {}
		for _, name in pairs(known) do names[#names + 1] = name end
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
	if ns.viewKey or ns.charKeyUnsure or not known or not uses[e.itemID] or e.quality ~= 1 or e.classID ~= 7 or e.bound or
		e.bindType ~= 0 or not e.bindKnown or e.quest or e.key or (e.equipLoc or "") ~= "" or
		not e.info or e.info.quality ~= 1 or ns.Assign()[e.itemID] or original == "hidden" or
		ns.QuestMaterial(e) then return false end
	local cat = ns.CatByKey(original)
	return original == "other" or (cat and cat.preset == "prof" and (cat.mailTo or "") == "")
end

local function Owner(e)
	for _, id in ipairs(uses[e.itemID]) do if known[id] then return id end end
end

function ns.MaterialSection(e, original)
	if not Eligible(e, original) then return end
	local owner = Owner(e)
	for _, c in ipairs(ns.CS().cats) do
		if owner then
			if c.professions and c.professions[owner] then return c.key end
		elseif c.materialRole then
			return c.key, c.materialRole == "bank"
		end
	end
end

local function NewGroup(name)
	local cats = ns.CS().cats
	if #cats >= 12 then ns.Print(T("at most 12 categories.")); return end
	local c = ns.InitCategoryIcon({ key = ns.NewCatKey(name), name = name })
	cats[#cats + 1] = c
	return c
end

local function Done()
	dialog:Hide()
	ns.ResetOrder()
	ns.Refresh()
	ns.RefreshConfig()
	ns.CheckMaterials()
end

-- Eén herbruikbaar venster. Teksthoogte volgt de vertaling.
local function Begin(title, body)
	if not dialog then
		dialog = ns.NewWindow("CarefreeBagMaterials", nil, 440, 300, 0.96)
		dialog:SetPoint("CENTER")
		dialog:SetFrameStrata("DIALOG")
		dialog.rows = {}
	end
	for key, row in pairs(dialog.rows) do
		row:Hide()
		if key:match("^check") then row.label:Hide() end
	end
	dialog.y, dialog.n = 24, 0
	dialog:Show()
	local function Row(kind, text, click)
		local f = dialog
		f.n = f.n + 1
		local key = kind .. f.n
		local r = f.rows[key]
		if not r then
			if kind == "button" then r = ns.MakeButton(f, "", 380)
			elseif kind == "check" then
				r = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
				r:SetSize(24, 24)
				r.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
				r.label:SetPoint("LEFT", r, "RIGHT", 3, 0)
			else
				r = f:CreateFontString(nil, "OVERLAY", kind == "title" and "GameFontNormalLarge" or "GameFontHighlight")
				r:SetWidth(380)
			end
			f.rows[key] = r
		end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 30, -f.y)
		r:Show()
		if kind == "check" then r.label:SetText(text); r.label:Show() else r:SetText(text) end
		if click then r:SetScript("OnClick", click) end
		f.y = f.y + (click and 24 or math.max(16, r:GetStringHeight())) + 10
		f:SetHeight(f.y + 14)
		return r
	end
	Row("title", title)
	Row("body", body)
	return Row
end

function ns.CloseMaterials()
	if dialog then dialog:Hide() end
end

function ns.EditBankAlt(cat)
	local row = Begin(T("Choose your bank alt"), T("Which character should receive these materials?"))
	local to = cat and ns.MailRecipient(cat.key) or ""
	local mode = cat and ns.MailMode(cat.key) or "manual"
	local attach, send, selectAlt
	local function Select(name)
		if name ~= to then
			to = name
			attach:SetChecked(false)
			send:SetChecked(false)
		end
		selectAlt:SetText((to ~= "" and to or T("Select character")) .. "  |TInterface\\Buttons\\Arrow-Down-Up:14|t")
	end
	selectAlt = row("button", "", function(b)
		local list = {}
		for _, value in ipairs(ns.RecipientNames()) do
			local name = value
			list[#list + 1] = { text = name, fn = function() Select(name) end }
		end
		list[#list + 1] = { text = T("Enter name") .. "...", fn = function() ns.EnterRecipient(b, to, Select) end }
		ns.ChoiceMenu(b, T("Select character"), list)
	end)
	Select(to)
	row("body", T("When you open your mailbox:"))
	attach = row("check", T("Automatically attach items"), function(b)
		if not b:GetChecked() then send:SetChecked(false) end
	end)
	send = row("check", T("Automatically send mail"), function(b)
		if b:GetChecked() then attach:SetChecked(true) end
	end)
	attach:SetChecked(mode ~= "manual")
	send:SetChecked(mode == "send")
	row("body", T("Auto send also enables auto attach."))
	row("button", T("Save"), function()
		if to == "" or ns.SameName(to, ns.MyFullName()) then return end
		if cat and ns.CatByKey(cat.key) ~= cat then return end
		local c = cat or NewGroup(T("Mail to Bank Alt"))
		if not c then return end
		c.materialRole = "bank"
		ns.SetMailRecipient(c.key, to)
		ns.SetMailMode(c.key, send:GetChecked() and "send" or attach:GetChecked() and "attach" or "manual")
		Done()
	end)
	row("button", T("Cancel"), ns.CloseMaterials)
end

local function Suggestion(row)
	row("body", T("This is just a suggestion. Drag an item to another group at any time and CarefreeBag will remember your choice."))
end

local function AskProfession(ch, id, name)
	ns.Log("profession choice: " .. name)
	local row = Begin(T("You learned %s!"):format(name), T("Where would you like to keep your %s materials?"):format(name))
	local function Choose(c)
		if not known or not known[id] or ns.CharEntry() ~= ch then return end
		if c then
			if ns.CatByKey(c.key) ~= c then return end
			c.professions = c.professions or {}
			c.professions[id] = true
		else
			ch.skipProfession = ch.skipProfession or {}
			ch.skipProfession[id] = true
		end
		ns.Log("profession " .. id .. ": " .. (c and c.key or "skip"))
		Done()
	end
	row("button", T("Create a new group"), function()
		local c = NewGroup(name)
		if c then Choose(c) end
	end)
	row("button", T("Use an existing group"), function(b)
		local choices = {}
		for _, cat in ipairs(ch.cats) do
			local c = cat
			choices[#choices + 1] = { text = c.name, fn = function() Choose(c) end }
		end
		ns.ChoiceMenu(b, name, choices)
	end)
	row("button", T("Do nothing"), function() Choose(nil) end)
	Suggestion(row)
end

local function AskMaterials(count)
	ns.Log("material choice: " .. count)
	local row = Begin(T("Where should your materials go?"),
		T("You haven't learned any professions yet. Where would you like to keep your tradeable crafting materials?"))
	row("button", T("Sell on the AH") .. " (" .. count .. ")", function()
		local c = NewGroup(T("Sell on the AH"))
		if c then c.materialRole = "ah"; Done() end
	end)
	row("button", T("Mail to Bank Alt") .. " (" .. count .. ")", function() ns.EditBankAlt() end)
	Suggestion(row)
end

local function Check()
	if not ns.main or not ns.main:IsShown() or ns.viewKey or InCombatLockdown() or
		(dialog and dialog:IsShown()) or ns.mail.busy or (MailFrame and MailFrame:IsShown()) then return end
	local ch = ns.CharEntry()
	if not ch or ns.charKeyUnsure or not known then return end
	local role
	for _, c in ipairs(ch.cats) do if c.materialRole then role = c.materialRole end end
	for id, name in pairs(known) do
		local answered = ch.skipProfession and ch.skipProfession[id]
		for _, c in ipairs(ch.cats) do
			if c.professions and c.professions[id] then answered = true end
		end
		if not answered then return AskProfession(ch, id, name) end
	end
	if role or next(known) then return end
	local count = 0
	for _, e in ipairs(ns.Scan()) do
		if Eligible(e, ns.OriginalSection(e)) and not Owner(e) then count = count + e.count end
	end
	if count > 0 then AskMaterials(count) end
end

function ns.CheckMaterials()
	Update()
	C_Timer.After(0, function() ns.Try("materials", Check) end)
end

-- Ook bij een gesloten tas de juiste regels gebruiken aan de brievenbus.
ns.OnEvent("PLAYER_ENTERING_WORLD", "professions", ns.CheckMaterials)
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
