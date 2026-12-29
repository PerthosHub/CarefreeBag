-- Beroepskeuzes horen bij het huidige karakter. De groepen bewaren de koppeling,
-- zodat verwijderen en opnieuw aanmaken nooit een oude regel activeert.
local _, ns = ...
local T = ns.T
local known, lastStatus, dialog
local later = {}
local function Defer()
	if not dialog.question then return end
	later[dialog.question] = true
	dialog.character.materialLater = later
	ns.Log("decide later: " .. dialog.question)
	dialog.question = nil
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
		if c[role] then return c.key, c[role] == "bank" end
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
		if c.professions and c.professions[owner] then return c.key end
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

-- Eén herbruikbaar venster. Teksthoogte volgt de vertaling.
local function Begin(title, body, question, demo)
	if not dialog then
		dialog = ns.NewWindow("CarefreeBagMaterials", nil, 440, 300, 0.96)
		dialog:SetPoint("CENTER")
		dialog:SetFrameStrata("DIALOG")
		dialog.rows = {}
		dialog:SetScript("OnHide", function(f)
			Defer()
			if f.help then f.help:Hide() end
		end)
	end
	for key, row in pairs(dialog.rows) do
		row:Hide()
		if key:match("^check") then row.label:Hide() end
	end
	if demo then
		title = "|cff66ccffTEST " .. demo.step .. "/4|r  " .. title
		dialog.question, dialog.character = nil, nil
	else
		dialog.question, dialog.character = question, ns.CharEntry()
	end
	dialog.demo = demo
	if dialog.help then dialog.help:Hide() end
	dialog.details = nil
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

function ns.EditAlt(cat, role, demo)
	role = role or (cat and cat.greenRole and "greenRole" or "materialRole")
	local row = Begin(T("Choose your alt"), T("Which character should receive these items?"), not cat and role or nil, demo)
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
		for _, value in ipairs(demo and { "Thrall Frostwolf", "Jaina Proudmoore" } or ns.RecipientNames()) do
			local name = value
			list[#list + 1] = { text = name, fn = function() Select(name) end }
		end
		if not demo then
			list[#list + 1] = { text = T("Enter name") .. "...", fn = function() ns.EnterRecipient(b, to, Select) end }
		end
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
		if demo then return demo.next() end
		if to == "" or ns.SameName(to, ns.MyFullName()) then return end
		if cat and ns.CatByKey(cat.key) ~= cat then return end
		local title = T("Mail to Alt")
		if role == "greenRole" then title = title .. " (BoE)" end
		local c = cat or NewGroup(title)
		if not c then return end
		c[role] = "bank"
		ns.SetMailRecipient(c.key, to)
		ns.SetMailMode(c.key, send:GetChecked() and "send" or attach:GetChecked() and "attach" or "manual")
		Done()
	end)
	row("button", T("Cancel"), demo and demo.show or ns.CloseMaterials)
end

-- De uitleg staat naast de vraag. De knoppen blijven bij Shift op hun plaats.
local function ShowHelp()
	local f = dialog
	if not f or not f:IsShown() or not f.details then return end
	if not IsShiftKeyDown() then
		if f.help then f.help:Hide() end
		return
	end
	if not f.help then
		local h = CreateFrame("Frame", nil, f, "BackdropTemplate")
		f.help = h
		h:SetClampedToScreen(true)
		h:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 })
		h:SetBackdropColor(0.04, 0.04, 0.06, 0.98)
		h.text = h:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		h.text:SetJustifyH("LEFT")
		h.text:SetPoint("TOPLEFT", 16, -16)
	end
	local h = f.help
	h:ClearAllPoints()
	local width = UIParent:GetWidth()
	local left = f:GetLeft() or (width - 440) / 2
	local right = width - left - 440
	if left > right then h:SetPoint("RIGHT", f, "LEFT", -3, 0)
	else h:SetPoint("LEFT", f, "RIGHT", 3, 0) end
	local w = math.max(240, math.min(362, math.max(left, right) - 6))
	h.text:SetWidth(w - 32)
	h.text:SetText(f.details)
	h:SetSize(w, h.text:GetStringHeight() + 32)
	h:Show()
end
ns.OnEvent("MODIFIER_STATE_CHANGED", "material help", ShowHelp)

local function Explain(label, body)
	return "|cffffd100" .. label .. "|r\n" .. body
end

local function Icon(name)
	return "|TInterface\\Icons\\" .. name .. ":16:16:0:0:64:64:5:59:5:59|t "
end

local function Footer(row, details, other, demo)
	row("button", Icon("INV_Misc_Bag_08") .. T("Leave uncategorized"), demo and demo.next or other)
	row("button", Icon("INV_Misc_PocketWatch_01") .. T("Decide later"), demo and demo.next or ns.CloseMaterials)
	row("body", "|cffffd100" .. T("Hold Shift for more information.") .. "|r")
	row("body", T("Drag an item to another group at any time. CarefreeBag will remember your choice."))
	details[#details + 1] = Explain(T("Leave uncategorized"), T("Keep these items in Other until you decide where they belong."))
	details[#details + 1] = Explain(T("Decide later"), T("CarefreeBag will ask you again the next time you log in and open your bags."))
	dialog.details = table.concat(details, "\n\n")
	ShowHelp()
end

local function Other(ch, key)
	ch.uncategorized = ch.uncategorized or {}
	ch.uncategorized[key] = true
	ns.Log("uncategorized: " .. key)
	Done()
end

local function AskProfession(ch, id, name, demo)
	if not demo then ns.Log("profession choice: " .. name) end
	local row = Begin(T("You learned %s!"):format(name), T("Where would you like to keep your %s materials?"):format(name), id, demo)
	local function Choose(c)
		if not known or not known[id] or ns.CharEntry() ~= ch or not c or ns.CatByKey(c.key) ~= c then return end
		c.professions = c.professions or {}
		c.professions[id] = true
		ns.Log("profession " .. id .. ": " .. c.key)
		Done()
	end
	row("button", Icon("INV_Misc_Note_01") .. T("Create a new group"), demo and demo.next or function() Choose(NewGroup(name)) end)
	row("button", Icon("INV_Misc_Bag_10_Blue") .. T("Use an existing group"), function(b)
		local choices = {}
		for _, cat in ipairs(ch.cats) do
			local c = cat
			choices[#choices + 1] = { text = c.name, fn = demo and demo.next or function() Choose(c) end }
		end
		ns.ChoiceMenu(b, name, choices)
	end)
	Footer(row, {
		Explain(T("Create a new group"), T("Create a separate group for your %s materials."):format(name)),
		Explain(T("Use an existing group"), T("Choose a group you already have. You can even keep materials from multiple professions together.")),
	}, function() Other(ch, id) end, demo)
end

local function AskDestination(ch, role, count, demo)
	local green = role == "greenRole"
	local hasJobs = known and next(known)
	if demo then hasJobs = demo.step ~= 1 end
	local title, body
	local details = {}
	if green then
		title = T("What about your green gear?")
		body = count == 1 and T("You have 1 green Bind on Equip (BoE) item. Where would you like to keep it?")
			or T("You have %d green Bind on Equip (BoE) items. Where would you like to keep them?"):format(count)
		details[1] = Explain(T("What does BoE mean?"), T("Bind on Equip items can be traded or sold until you equip them."))
	elseif hasJobs then
		title = T("Where should your extra materials go?")
		body = count == 1 and T("You have 1 tradeable material that isn't used by your professions. Where would you like to keep it?")
			or T("You have %d tradeable materials that aren't used by your professions. Where would you like to keep them?"):format(count)
	else
		title = T("Where should your materials go?")
		body = T("You haven't learned any professions yet. Where would you like to keep your tradeable crafting materials?")
	end
	if not demo then ns.Log(role .. " choice: " .. count) end
	local row = Begin(title, body, role, demo)
	local suffix = not green and not hasJobs and (" (" .. count .. ")") or ""
	row("button", Icon("INV_Misc_Coin_01") .. T("Sell on the AH") .. suffix, demo and demo.next or function()
		local c
		for _, cat in ipairs(ch.cats) do
			if (cat.materialRole == "ah" or cat.greenRole == "ah") and (cat.mailTo or "") == "" then c = cat; break end
		end
		c = c or NewGroup(T("Sell on the AH"))
		if c then c[role] = "ah"; Done() end
	end)
	row("button", Icon("INV_Letter_15") .. T("Mail to Alt") .. suffix, function() ns.EditAlt(nil, role, demo) end)
	details[#details + 1] = Explain(T("Sell on the AH"), T("Keep these items together to sell them later at the Auction House. Nothing is sold automatically."))
	details[#details + 1] = Explain(T("Mail to Alt"), T("Send these items to another character. You can even set up automatic mailing, so every time you open your mailbox, CarefreeBag takes care of it for you!"))
	if not green and not hasJobs then
		details[#details + 1] = T("When you learn a profession, CarefreeBag will help you organize the materials you need.")
	end
	Footer(row, details, function() Other(ch, role) end, demo)
end

-- /cfb test gebruikt dezelfde vensters met losse voorbeeldgegevens. Geen
-- wisseling van profiel, opgeslagen keuzes, uitstel of posttoestemming.
function ns.TestMaterials()
	local demo = { step = 1 }
	local sample = { cats = { { name = T("Professions") }, { name = T("Gear") } } }
	function demo.show()
		if demo.step == 1 then AskDestination(sample, "materialRole", 12, demo)
		elseif demo.step == 2 then AskProfession(sample, 164, "Blacksmithing", demo)
		elseif demo.step == 3 then AskDestination(sample, "materialRole", 8, demo)
		elseif demo.step == 4 then AskDestination(sample, "greenRole", 5, demo)
		else ns.CloseMaterials() end
	end
	function demo.next()
		demo.step = demo.step + 1
		demo.show()
	end
	demo.show()
end

local function Check()
	if not ns.main or not ns.main:IsShown() or ns.viewKey or InCombatLockdown() or
		(dialog and dialog:IsShown()) or ns.mail.busy or (MailFrame and MailFrame:IsShown()) then return end
	local ch = ns.CharEntry()
	if not ch or not ns.UniqueCharacter() then return end
	for id, name in pairs(known or {}) do
		local answered = later[id] or (ch.skipProfession and ch.skipProfession[id])
			or (ch.uncategorized and ch.uncategorized[id])
		for _, c in ipairs(ch.cats) do
			if c.professions and c.professions[id] then answered = true end
		end
		if not answered then return AskProfession(ch, id, name) end
	end
	local mats = known and not later.materialRole and not Destination(ch, "materialRole")
	local gear = not later.greenRole and not Destination(ch, "greenRole") and ns.On("boe")
	if not mats and not gear then return end
	local count, greens = 0, 0
	for _, e in ipairs(ns.Scan()) do
		local original = ns.OriginalSection(e)
		if mats and Eligible(e, original) and not Owner(e) then count = count + e.count end
		if gear and Green(e, original) then greens = greens + e.count end
	end
	if count > 0 then AskDestination(ch, "materialRole", count)
	elseif greens > 0 then AskDestination(ch, "greenRole", greens) end
end

function ns.CheckMaterials()
	Update()
	C_Timer.After(0, function() ns.Try("materials", Check) end)
end

-- Uitstel overleeft een UI-reload en zonewissel, niet een nieuwe login.
-- Alleen de tas zelf opent een vraag, nooit het inloggen.
-- Alleen de standaardnaam uit de vorige ontwikkelversie aanpassen.
local oldAltTitle = { ["Mail to Bank Alt"]=true, ["Naar bankalt sturen"]=true,
	["An Bankcharakter schicken"]=true, ["Envoyer au perso banque"]=true,
	["Enviar al personaje banco"]=true, ["Enviar ao personagem de banco"]=true,
	["Invia al personaggio banca"]=true, ["Отправить банкиру"]=true }
local entered
ns.OnEvent("PLAYER_ENTERING_WORLD", "professions", function(_, initial, reload)
	if not entered then
		local ch = ns.CharEntry()
		if ch then
			for _, c in ipairs(ch.cats) do
				if c.materialRole == "bank" and oldAltTitle[c.name] then c.name = T("Mail to Alt") end
			end
			if reload and not initial then later = ch.materialLater or later end
			ch.materialLater = later
		end
		entered = true
	end
	Update()
end)
ns.OnEvent("SKILL_LINES_CHANGED", "professions", function()
	local old = lastStatus
	Update()
	if old ~= lastStatus then
		if dialog and dialog:IsShown() and dialog.demo then return end
		if dialog then dialog.question = nil end
		ns.CloseMaterials()
		ns.Refresh()
		Check()
	end
end)
ns.OnEvent("PLAYER_REGEN_ENABLED", "materials", Check)
