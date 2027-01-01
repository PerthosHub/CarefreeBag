-- CarefreeBag: QuestReminder.lua
-- Bij inloggen: een venster met de quest-items die waarschijnlijk weg kunnen (niet in je questlog).
-- Shift-rechtsklik op een item deelt deze keuzes met het inlogvenster.
local ADDON, ns = ...
-- uit eerdere bestanden:
local Log, T = ns.Log, ns.T

local W, ROW, MAX_ROWS = 540, 30, 8
local win
local rows = {}
local retried = false -- leeg questlog bij inloggen: één keer later opnieuw kijken
local skipNow = {}    -- "Remind me next login": deze sessie niet meer in het lijstje

-- Bij een bevestiging kan de tas of het questlog intussen veranderd zijn.
local function StillListed(id, bank)
	if ns.viewKey or not win or not win:IsShown() then return false end
	if ns.charKeyUnsure and (not bank or not ns.UniqueCharacter()) then return false end
	for _, item in ipairs(ns.QuestLeftovers(win.all)) do
		if item.itemID == id and not win.dismissed[id] then return true end
	end
	return false
end

-- Niet meer bij inloggen geldt alleen zolang dit karakter dit item nog draagt.
-- true = niet meer melden, getal = eerste mogelijke inlogtijd (ook offline).
local function Clock() return GetServerTime and GetServerTime() or time() end
-- Zonder zekere realm alleen onthouden wat verdween, nog geen karakterdata wissen.
local removed = {}
local function Muted()
	local ch = ns.CharEntry()
	if not ch then return {} end
	ch.questMuted = ch.questMuted or {}
	if not ns.charKeyUnsure and not ns.viewKey and next(removed) then
		for id, old in pairs(removed) do
			if old.ch == ch and ch.questMuted[id] == old.value then ch.questMuted[id] = nil end
		end
		removed = {}
	end
	return ch.questMuted
end

local function Ready(bank)
	if bank then return ns.On("toBank") and ns.BankAuto() end
	return ns.On("grey") and ns.DB.autoSell
end

local function Track(action, item, onlyItem)
	if ns.StatsQuest then ns.StatsQuest(action, item and item.itemID, onlyItem) end
end

local function Finish(reason)
	win.why = reason
	win:Hide()
end

local function Refill() ns.QuestReminderFill() end

-- Alle quest-restjes in je tassen, één regel per item. all = ook wat je altijd houdt of hebt
-- uitgesteld (achteraan, item.kind = "kept"/"snoozed"). Tweede waarde: hoeveel daarvan restjes zijn.
function ns.QuestLeftovers(all)
	local list, rest, at = {}, {}, {}
	if not (ns.Scan and ns.QuestState) then return list, 0 end
	local muted = Muted()
	local selling, banking = Ready(false), Ready(true)
	for _, e in ipairs(ns.Scan()) do
		local group = ns.AssignedGroup(e)
		if (group == "grey" and selling) or (group == "toBank" and banking) then
			-- Al ingedeeld voor de eerstvolgende vendor of bank.
		elseif not e.key and at[e.itemID] then
			at[e.itemID].count = at[e.itemID].count + (e.count or 1) -- meer stapels van hetzelfde item
		elseif not e.key then
			local s = ns.QuestState(e.bag, e.slot, e.itemID, e.link, e.quest)
			local left = ns.QuestLeftover(s) and (all or (not skipNow[e.itemID] and not muted[e.itemID]))
			if left or (all and s and (s.kind == "kept" or s.kind == "snoozed")) then
				local item = { itemID = e.itemID, bag = e.bag, slot = e.slot, link = e.link, icon = e.info and e.info.iconFileID,
					muted = muted[e.itemID], kind = not left and s.kind or nil, level = s.level, price = not (e.info and e.info.hasNoValue) and e.price or 0, count = e.count or 1 }
				at[e.itemID] = item
				if left then list[#list + 1] = item else rest[#rest + 1] = item end
			end
		end
	end
	local n = #list
	for _, item in ipairs(rest) do list[#list + 1] = item end
	return list, n
end

local function Money(m) return GetMoneyString and GetMoneyString(math.floor(m), true) or tostring(m) end

local function Route(item, bank)
	local id = item.itemID
	if not bank and item.price <= 0 then return end
	local function Apply()
		if not ns.CharEntry() or not StillListed(id, bank) or ns.Stock()[id] ~= nil then
			ns.Print(T("Could not assign %s. Check the list and try again."):format(item.link or tostring(id)))
			Refill()
			return
		end
		local group = bank and "toBank" or "grey"
		ns.DB.fixedOn[group] = true
		if bank then ns.SetBankAuto(true)
		else ns.DB.autoSell, ns.DB.autoSellAsked = true, true end
		ns.Hidden()[id] = nil
		ns.Assign()[id] = group
		Log("quest leftover " .. id .. " -> " .. group)
		if bank and not ns.bankOpen then
			ns.Print((item.link or tostring(id)) .. "  " .. T("Goes to the bank when you open the bank."))
		end
		if ns.RefreshConfig then ns.RefreshConfig() end
		if ns.Refresh then ns.Refresh() end
		if bank and ns.bankOpen and ns.BankMoveSoon then ns.BankMoveSoon("dropped") end
		Refill()
	end
	if Ready(bank) then Apply(); return end
	-- Vraag in het questvenster zelf, ook als WoW geen vrije popup heeft.
	win.pendingRoute = Apply
	local question = bank and T("Enable To Bank? All items in this group will move when you open the bank.")
		or T("Enable Auto Sell? All eligible items in this group will sell at the next vendor.")
	win.text:SetText((item.link or tostring(id)) .. "\n\n" .. question)
	Refill()
end

local function Professions()
	local list = {}
	if GetProfessions and GetProfessionInfo then
		for _, index in pairs({ GetProfessions() }) do
			local name, _, rank = GetProfessionInfo(index)
			if name then list[#list + 1] = name .. " " .. (rank or "") end
		end
	elseif GetNumSkillLines and GetSkillLineInfo then
		local prof = false
		for i = 1, GetNumSkillLines() do
			local name, header, _, rank = GetSkillLineInfo(i)
			if header then prof = name == TRADE_SKILLS or name == SECONDARY_SKILLS
			elseif prof and name then list[#list + 1] = name .. " " .. (rank or "") end
		end
	end
	return table.concat(list, ", ")
end

local function Address(item, ai)
	local build = GetBuildInfo and { GetBuildInfo() } or {}
	local version, toc = build[1], build[4]
	local family = math.floor((toc or 0) / 100)
	local path = ({ [160] = "forever/", [115] = "classic/", [205] = "tbc/", [505] = "mop-classic/" })[family] or ""
	if not ai then return "https://www.wowhead.com/" .. path .. "item=" .. item.itemID end
	local name = item.link and item.link:match("%[(.-)%]") or ""
	local ok, jobs = pcall(Professions)
	local info = { "WoW " .. (path == "forever/" and "Forever " or path:gsub("/", " ")) .. (version or ""),
		"lvl " .. (UnitLevel and UnitLevel("player") or "?"), UnitRace and UnitRace("player") or "?",
		UnitClass and UnitClass("player") or "?", UnitFactionGroup and UnitFactionGroup("player") or "?" }
	if ok and jobs ~= "" then info[#info + 1] = jobs end
	local question = T("%s. %s (ID %d). In English, max 50 words: first explain what this is and what it is used for. Then mention only relevant quests, professions and how hard it is to replace, so I can decide whether to keep it. Flag uncertainty.", ns.DB.aiLang or ns.ClientLanguage()):format(table.concat(info, ", "), name, item.itemID)
	return "https://www.google.com/search?udm=50&q=" .. question:gsub("([^%w%-_%.~])", function(c) return ("%%%02X"):format(c:byte()) end), question
end

local copy
local function LinkField(parent, template)
	local edit = CreateFrame("EditBox", nil, parent, template)
	edit:SetFontObject("GameFontHighlightSmall")
	edit:SetMaxLetters(0)
	edit:SetAutoFocus(false)
	edit:SetScript("OnEscapePressed", function() copy:Hide() end)
	edit:SetScript("OnMouseUp", function(self) self:HighlightText() end)
	return edit
end

-- Beide weergaven kopiëren dezelfde ononderbroken URL, ook na opnieuw uitklappen.
local function ShowLink(expanded)
	copy.expanded = expanded
	copy.single:SetShown(not expanded)
	copy.scroll:SetShown(expanded)
	copy.toggle:SetNormalTexture(expanded and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
	copy.toggle:SetPushedTexture(expanded and "Interface\\Buttons\\UI-MinusButton-Down" or "Interface\\Buttons\\UI-PlusButton-Down")
	copy.edit = expanded and copy.multi or copy.single
	copy.edit:SetText(copy.url)
	local height = 24
	if expanded then
		height = math.min(240, math.max(42, copy.multi:GetHeight() + 8, math.ceil(#copy.url / 56) * 15))
		copy.scroll:SetHeight(height)
	end
	copy:SetHeight(copy.top + height + 20)
	copy.edit:SetFocus()
	copy.edit:SetCursorPosition(0)
	copy.edit:HighlightText()
	if expanded then copy.scroll:SetVerticalScroll(0) end
end

local function Lookup(item, ai)
	if not copy then
		copy = ns.NewWindow("CarefreeBagQuestLink", T("Copy link"), 510, 106)
		copy:SetFrameStrata("FULLSCREEN_DIALOG")
		copy:SetPoint("CENTER", UIParent, "CENTER")
		local bg = copy:CreateTexture(nil, "BACKGROUND", nil, 1)
		bg:SetPoint("TOPLEFT", 11, -12)
		bg:SetPoint("BOTTOMRIGHT", -11, 12)
		bg:SetColorTexture(0.035, 0.025, 0.018, 0.97)

		local hover = CreateFrame("Frame", nil, copy)
		hover:SetPoint("TOP", copy, "TOP", 0, 12)
		hover:SetSize(190, 36)
		hover:EnableMouse(true)
		hover:SetScript("OnEnter", function(self)
			if not copy.question then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddLine(T("AI prompt"))
			GameTooltip:AddLine(copy.question, 1, 1, 1, true)
			GameTooltip:Show()
		end)
		hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
		hover:SetScript("OnHide", function(self)
			if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
		end)
		copy.hover = hover
		local label = copy:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		label:SetPoint("TOP", 0, -33)
		label:SetWidth(466)
		label:SetText(T("Press Ctrl+C, then paste the link in your browser."))
		copy.top = 43 + label:GetStringHeight()

		copy.single = LinkField(copy, "InputBoxTemplate")
		copy.single:SetPoint("TOPLEFT", 26, -copy.top)
		copy.single:SetSize(428, 24)
		local scroll = CreateFrame("ScrollFrame", nil, copy, "UIPanelScrollFrameTemplate")
		scroll:SetPoint("TOPLEFT", 26, -copy.top)
		scroll:SetWidth(408)
		copy.scroll = scroll
		copy.multi = LinkField(scroll)
		copy.multi:SetMultiLine(true)
		copy.multi:SetWidth(408)
		scroll:SetScrollChild(copy.multi)
		local toggle = CreateFrame("Button", nil, copy)
		toggle:SetPoint("TOPRIGHT", -20, -copy.top)
		toggle:SetSize(24, 24)
		toggle:SetHighlightTexture("Interface\\Buttons\\UI-PlusButton-Hilight", "ADD")
		toggle:SetScript("OnClick", function() ShowLink(not copy.expanded) end)
		ns.Tooltip(toggle, T("Expand or collapse link"))
		copy.toggle = toggle
	end
	copy.url, copy.question = Address(item, ai)
	copy:SetHeaderText(ai and (T("AI prompt") .. "  (?)") or T("Copy link"))
	copy.hover:SetShown(ai)
	copy.toggle:SetShown(ai)
	copy:Show()
	ShowLink(false)
end

-- Weggooien (alle stapels van dit item), na een vraag. Mag alleen tijdens een echte klik: de knop
-- in WoW's vraagvenster is die klik.
local function DestroyNow(_, item)
	if not item or not StillListed(item.itemID) then return end
	local n = 0
	for _, e in ipairs(ns.Scan()) do
		if e.itemID == item.itemID and not e.key and not e.info.isLocked and not ns.SetProtected(e, "Destroy") then
			if CursorHasItem() then ClearCursor() end
			C_Container.PickupContainerItem(e.bag, e.slot)
			local kind, id = GetCursorInfo()
			if kind == "item" and id == item.itemID then
				DeleteCursorItem()
				n = n + (e.count or 1)
			else
				ClearCursor()
			end
		end
	end
	if n > 0 then
		ns.Print(T("Destroyed %s."):format((item.link or tostring(item.itemID)) .. (n > 1 and (" x" .. n) or "")))
		Log("quest leftover destroyed " .. tostring(item.itemID) .. " x" .. n)
	end
	Refill()
end

local function AskDestroy(item)
	if not (StaticPopupDialogs and StaticPopup_Show) then return end
	StaticPopupDialogs["CAREFREEBAG_DESTROY"] = {
		text = T("Destroy %s?\nYou cannot get it back."),
		button1 = T("Destroy"), button2 = T("Cancel"),
		OnAccept = DestroyNow,
		timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
	}
	StaticPopup_Show("CAREFREEBAG_DESTROY", item.link or tostring(item.itemID), nil, item)
end

local function Choose(item, what)
	if not item or ns.viewKey then return end
	local id = item.itemID
	Track(what, item)
	Log("quest choice: " .. what .. " " .. id)
	if what == "ai" or what == "wow" then Lookup(item, what == "ai"); return end
	if what == "sell" or what == "bank" then Route(item, what == "bank"); return end
	if what == "destroy" then AskDestroy(item); return end
	Muted()[id] = nil
	removed[id] = nil
	skipNow[id] = nil
	if what == "days" then
		Muted()[id] = Clock() + 3 * 86400
		if win and win:IsShown() then win.dismissed[id] = true end
	elseif what == "login" then
		skipNow[id] = true
		if win and win:IsShown() then win.dismissed[id] = true end
	elseif what == "keep" then ns.QuestSetKeep(id, true, item.link)
	elseif what == "remind" then
		if item.kind == "kept" then ns.QuestSetKeep(id, false, item.link)
		elseif item.kind == "snoozed" then ns.QuestSetSnooze(id, false, item.link) end
	end
	Refill()
end

local function MenuChoices(r)
	local item = r.item
	if not item then return {} end
	local list = {}
	local function Add(label, key, divider)
		list[#list + 1] = { text = label, divider = divider, fn = function()
			if r.before and not r.before(key) then return end
			Choose(item, key)
		end }
	end
	Add(T("Look up on Wowhead"), "wow")
	Add(T("Ask Google AI"), "ai")
	if r.protected then
		if not ns.QuestKeep()[item.itemID] then Add(T("Always keep"), "keep", true) end
		return list
	end
	if item.kind or item.muted then Add(T("Remind me"), "remind", true) end
	if not item.kind then
		Add(T("Remind me next login"), "login", not item.muted)
		Add(T("Remind in 3 days"), "days")
	end
	if item.kind ~= "kept" then Add(T("Always keep"), "keep") end
	-- Een bestaande Keep N-regel blijft voorrang houden.
	if not (ns.Stock and ns.Stock()[item.itemID] ~= nil) then
		Add(T("Move to bank"), "bank", true)
		if item.price > 0 then Add(T("Sell at vendor"), "sell") end
	end
	Add(T("Destroy"), "destroy", true)
	r.menuChoices = list
	return list
end

local function Row(i)
	if rows[i] then return rows[i] end
	local r = CreateFrame("Button", nil, win)
	r:SetSize(W - 2 * ns.PAD, ROW)
	r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(22, 22)
	r.icon:SetPoint("LEFT", r, "LEFT", 2, 0)
	r.opt = ns.ActionDropdown(r, 164, function() return MenuChoices(r) end)
	r.opt:SetPoint("RIGHT", r, "RIGHT")
	r.opt:SetDefaultText(T("Choose action"))
	r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
	r.name:SetPoint("RIGHT", r.opt, "LEFT", -6, 0)
	r.name:SetJustifyH("LEFT")
	r.name:SetWordWrap(true)
	-- voor de tests: een keuze maken zonder menu
	r.Choose = function(self, what) Choose(self.item, what) end
	-- zo ziet de tooltip (QuestItems.lua) welk tasvak het is
	r.GetBagID = function(self) return self.item and self.item.bag end
	r:SetScript("OnEnter", function(self)
		if not self.item then return end
		self:SetID(self.item.slot)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetBagItem(self.item.bag, self.item.slot)
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	rows[i] = r
	return r
end

local function Build()
	win = ns.NewWindow("CarefreeBagQuestReminder", T("Quest items you may not need"), W, 200)
	win:SetFrameStrata("DIALOG")
	win:ClearAllPoints()
	win:SetPoint("TOP", UIParent, "TOP", 0, -120)
	win.text = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	win.text:SetPoint("TOPLEFT", win, "TOPLEFT", ns.PAD, -32)
	win.text:SetWidth(W - 2 * ns.PAD)
	win.text:SetJustifyH("LEFT")
	win.text:SetWordWrap(true)
	win.more = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	local width = (W - ns.PAD * 2 - 8) / 2
	win.confirmRoute = ns.MakeButton(win, T("OK"), width)
	win.confirmRoute:SetPoint("BOTTOMRIGHT", win, "BOTTOM", -4, 14)
	win.confirmRoute:SetScript("OnClick", function()
		local apply = win.pendingRoute
		win.pendingRoute = nil
		if apply then apply() end
	end)
	win.cancelRoute = ns.MakeButton(win, T("Cancel"), width)
	win.cancelRoute:SetPoint("BOTTOMLEFT", win, "BOTTOM", 4, 14)
	win.cancelRoute:SetScript("OnClick", function() win.pendingRoute = nil; Refill() end)
	win.later = ns.MakeButton(win, T("Remind me next login"), width)
	win.later:SetPoint("BOTTOMRIGHT", win, "BOTTOM", -4, 14)
	local function LoginChoice(never)
		if ns.viewKey then return end
		local muted = Muted()
		for _, r in ipairs(rows) do
			if r.item and not r.item.kind then
				local id = r.item.itemID
				muted[id] = never or nil
				removed[id], skipNow[id] = nil, nil
			end
		end
		Finish(never and "never" or "later")
	end
	win.later:SetScript("OnClick", function() LoginChoice(false) end)
	win.never = ns.MakeButton(win, T("Never remind at login"), width)
	win.never:SetPoint("BOTTOMLEFT", win, "BOTTOM", 4, 14)
	win.never:SetScript("OnClick", function() LoginChoice(true) end)
	ns.Tooltip(win.never, T("Never remind at login"), T("Only for the items shown. The orange border stays until you remove the item."))
	win:SetScript("OnHide", function()
		win.pendingRoute = nil
		if copy then copy:Hide() end
		local reason = win.why == "X button" and "close" or win.why or "escape"
		if reason ~= "empty" then
			Track(reason)
			for _, r in ipairs(rows) do
				if r.item and not r.item.kind then Track(reason, r.item, true) end
			end
		end
		Log("quest window: " .. reason)
		win.why = nil
	end)
end

function ns.ShowQuestReminders(all)
	if ns.viewKey then return end
	if not win then Build() end
	win.all, win.dismissed, win.seen = all, {}, {}
	win:Show()
	ns.QuestReminderFill()
	if win:IsShown() then
		Track(all and "manual" or "open")
		local n = 0
		for _ in pairs(win.seen) do n = n + 1 end
		Track(n)
	end
end

-- Deel de acties en bevestigingen met het inlogvenster. Actieve quests en
-- queststarters krijgen alleen informatie en bewaren, ook bij een oud menu.
function ns.QuestBagChoices(e, state)
	local row = { protected = true, item = { itemID = e.itemID, link = e.link } }
	if ns.QuestLeftover(state) or state.kind == "kept" or state.kind == "snoozed" then
		for _, item in ipairs(ns.QuestLeftovers(true)) do
			if item.itemID == e.itemID then row.item, row.protected = item, false; break end
		end
	end
	row.before = function(action)
		if action == "bank" or action == "sell" or action == "destroy" then
			ns.QuestDirty()
			ns.ShowQuestReminders(true)
			return StillListed(e.itemID, action == "bank")
		end
		return true
	end
	return MenuChoices(row)
end

-- Venster (opnieuw) vullen; niets meer over = dicht.
function ns.QuestReminderFill()
	if not win or not win:IsShown() then return end
	if win.pendingRoute then
		for _, r in ipairs(rows) do r:Hide() end
		win.more:Hide()
		win.later:Hide()
		win.never:Hide()
		win.confirmRoute:Show()
		win.cancelRoute:Show()
		win:SetHeight(90 + (win.text:GetStringHeight() or 48))
		return
	end
	win.confirmRoute:Hide()
	win.cancelRoute:Hide()
	win.later:Show()
	win.never:Show()
	win.text:SetText(T("These items are not in your quest log. Hover over an item for details."))
	local list = {}
	for _, item in ipairs(ns.QuestLeftovers(win.all)) do
		if not win.dismissed[item.itemID] then list[#list + 1] = item end
	end
	if #list == 0 then
		for _, r in ipairs(rows) do r.item = nil; r:Hide() end
		Finish("empty")
		return
	end
	local y = -32 - (win.text:GetStringHeight() or 24) - 8
	for i = 1, math.max(#rows, math.min(#list, MAX_ROWS)) do
		local item = list[i]
		if item and i <= MAX_ROWS then
			local r = Row(i)
			r.item = item
			if r.opt.GenerateMenu then r.opt:GenerateMenu() end
			r.icon:SetTexture(item.icon)
			local name = item.link or tostring(item.itemID)
			if not win.seen[item.itemID] then
				Track("shown", item)
				win.seen[item.itemID] = true
			end
			local note
			if type(item.muted) == "number" then
				note = T("Reminder after %s"):format(date("%d/%m %H:%M", item.muted))
			elseif item.muted then note = T("No login reminder") end
			if item.kind == "kept" then
				note = T("always kept")
			elseif item.kind == "snoozed" then
				note = T("from level %d"):format(item.level or 0)
			end
			if item.price > 0 then name = name .. "  " .. Money(item.price * item.count) end
			if note then name = name .. "  |cff888888" .. note .. "|r" end
			r.name:SetText(name)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", win, "TOPLEFT", ns.PAD, y)
			r:Show()
			y = y - math.max(ROW, (r.name:GetStringHeight() or 0) + 6)
		elseif rows[i] then
			rows[i].item = nil
			rows[i]:Hide()
		end
	end
	if #list > MAX_ROWS then
		win.more:SetText(T("and %d more in your bags (orange border)"):format(#list - MAX_ROWS))
		win.more:ClearAllPoints()
		win.more:SetPoint("TOPLEFT", win, "TOPLEFT", ns.PAD, y - 4)
		win.more:Show()
		y = y - 20
	else
		win.more:Hide()
	end
	win:SetHeight(-y + 50)
end

-- voor de tests
function ns.QuestReminderRows() return rows end

-- Bij inloggen (niet bij /reload of laadschermen): even wachten tot questlog en tassen er zijn.
function ns.QuestReminderLogin(loginTime)
	loginTime = loginTime or Clock()
	C_Timer.After(6, function()
		if InCombatLockdown and InCombatLockdown() then return end
		-- questlog vers uitlezen: bij inloggen was het eerst nog leeg (dan leek alles een restje)
		if ns.QuestDirty then ns.QuestDirty() end
		local n = (GetNumQuestLogEntries and GetNumQuestLogEntries()) or (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries()) or 1
		if n == 0 and not retried then
			-- leeg questlog: misschien echt leeg, misschien nog niet geladen. Eén keer later opnieuw.
			retried = true
			ns.QuestReminderLogin(loginTime)
			return
		end
		if ns.viewKey then return end
		local muted = Muted()
		for id, untilTime in pairs(muted) do
			if type(untilTime) == "number" and loginTime >= untilTime then muted[id] = nil end
		end
		local list = ns.QuestLeftovers()
		Log(("quest reminder: %d leftover quest items"):format(#list))
		if #list == 0 then return end
		ns.ShowQuestReminders(false)
	end)
end

-- Lijstje open en je gooit iets weg: lijstje bijwerken.
ns.OnEvent("BAG_UPDATE_DELAYED", "quest list", function()
	if ns.viewKey then return end
	local ch = ns.CharEntry()
	local muted = ch and ch.questMuted and Muted()
	if muted and next(muted) then
		-- Een opgepakt item en een nog niet geladen tas tellen niet als weg.
		local count = C_Item and C_Item.GetItemCount or GetItemCount
		if not (CursorHasItem and CursorHasItem()) and (C_Container.GetContainerNumSlots(0) or 0) > 0 then
			local present
			if not count then
				present = {}
				for _, e in ipairs(ns.Scan()) do present[e.itemID] = true end
			end
			for id in pairs(muted) do
				if (present and not present[id]) or (count and count(id, false) == 0) then
					if ns.charKeyUnsure then removed[id] = { ch = ch, value = muted[id] }
					else muted[id] = nil end
				end
			end
		end
	end
	if win and win:IsShown() then ns.QuestReminderFill() end
end)
