-- Shift-rechtsklik zonder het beveiligde OnClick-script van een tasvak aan te passen.
local _, ns = ...
local buttons = {}

local function ShowDetails(id)
	if QuestMapFrame_OpenToQuestDetails then
		local ok, opened = pcall(QuestMapFrame_OpenToQuestDetails, id)
		if ok and opened ~= false then return true end
	end
	if QuestMapFrame and QuestMapFrame.OpenToQuestDetails then
		local ok, opened = pcall(QuestMapFrame.OpenToQuestDetails, QuestMapFrame, id)
		if ok and opened ~= false then return true end
	end
end

local function OpenQuest(q)
	if InCombatLockdown() then return end
	local id = q.questID
	-- Een zonekaart kan nog de vorige quest tonen. Open de detailpagina op ID.
	if id and ShowDetails(id) then return end
	if id and C_QuestLog and C_QuestLog.SetSelectedQuest then
		local build = GetBuildInfo and { GetBuildInfo() } or {}
		if math.floor((build[4] or 0) / 100) == 160 and C_Map and C_Map.OpenWorldMap then
			local map = C_QuestLog.GetQuestUiMapID and C_QuestLog.GetQuestUiMapID(id)
			if not map and C_Map.GetBestMapForUnit then map = C_Map.GetBestMapForUnit("player") end
			C_Map.OpenWorldMap(map)
			-- De kaart kan de selectie resetten en de detailfuncties pas nu laden.
			C_QuestLog.SetSelectedQuest(id)
			if not ShowDetails(id) and QuestMapFrame_ShowQuestDetails then
				local ok, opened = pcall(QuestMapFrame_ShowQuestDetails, id)
				if not ok or opened == false then ns.Log("quest details unavailable: " .. id) end
			end
			return
		end
		C_QuestLog.SetSelectedQuest(id)
	end
	if ToggleQuestLog and not (QuestLogFrame and QuestLogFrame:IsShown()) then ToggleQuestLog() end
	if not (GetNumQuestLogEntries and GetQuestLogTitle and SelectQuestLogEntry) then return end
	if ExpandQuestHeader then ExpandQuestHeader(0) end
	for i = 1, GetNumQuestLogEntries() do
		local title, _, _, header, _, _, _, questID = GetQuestLogTitle(i)
		if not header and ((id and questID == id) or (not id and title == q.title)) then
			SelectQuestLogEntry(i)
			if QuestLog_Update then QuestLog_Update() end
			return
		end
	end
end

local function Show(b)
	local g = b.group
	local e = g and g.rep
	if not e or ns.viewKey or CursorHasItem() then return end
	local state = ns.QuestState(e.bag, e.slot, e.itemID, e.link, e.quest)
	if not state then return end
	local list = ns.QuestBagChoices(e, state)
	if state.kind == "active" and not InCombatLockdown() then
		for i, q in ipairs(ns.ItemQuests(e, state)) do
			table.insert(list, i, { text = ns.T("Open quest") .. (q.title and (" - " .. q.title) or ""),
				fn = function() OpenQuest(q) end })
		end
	end
	-- Een popup verdwijnt zodra de muis naar het menu gaat. Gebruik een blijvend anker.
	local anchor = b
	if not b.isMini and ns.main and b:GetParent() and b:GetParent():GetParent() ~= ns.main.content then
		anchor = ns.main
	end
	ns.ChoiceMenu(anchor, g.name, list)
end

local function Update(b)
	b.questClick:SetShown(b.questKind ~= nil and b.group ~= nil and IsShiftKeyDown()
		and not (b.overlay and b.overlay:IsShown()))
end

function ns.PrepareQuestClick(b)
	local click = CreateFrame("Button", nil, b)
	click:SetAllPoints(b)
	click:Hide()
	click:RegisterForClicks("RightButtonUp")
	if not click.SetPassThroughButtons or not pcall(click.SetPassThroughButtons, click, "LeftButton", "MiddleButton") then
		return -- geen normale Shift-linksklik blokkeren op oudere clients
	end
	if click.SetMouseMotionEnabled then click:SetMouseMotionEnabled(false) end
	click:SetScript("OnClick", function(_, button)
		if button == "RightButton" and IsShiftKeyDown() then Show(b) end
	end)
	b.questClick = click
	buttons[#buttons+1] = b
end

function ns.UpdateQuestClick(b)
	if b.questClick then Update(b) end
end

ns.OnEvent("MODIFIER_STATE_CHANGED", "quest menu", function(_, key)
	if type(key) == "string" and key:find("SHIFT") then
		for _, b in ipairs(buttons) do Update(b) end
	end
end)
