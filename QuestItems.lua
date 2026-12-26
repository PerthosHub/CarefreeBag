-- CarefreeBag: QuestItems.lua
-- Bij welke quest hoort een quest-item? We lezen je questlog uit (naam, level, doelen)
-- en koppelen de items in je tassen daaraan. Geen koppeling betekent onbekend.
-- Items die een quest starten krijgen een "!", een eigen gloed en een venstertje (QuestStart.lua).
-- Gedeelde namen staan in de addon-tabel `ns` (zie CLAUDE.md).
local ADDON, ns = ...
-- uit eerdere bestanden:
local Log, T = ns.Log, ns.T

---------------------------------------------------------------------------
-- Je questlog uitlezen
---------------------------------------------------------------------------

local quests = {}        -- { { title, level, questID, complete, objectives = { {text, have, need, done} }, text } }
local byID = {}          -- [questID] = quest
local nameCache = {}     -- [itemnaam] = quest of false (opnieuw bij elke nieuwe index)
local textCache = {}     -- [questID] = beschrijving + doeltekst (verandert niet)
local dirty = true
local lastBuild = -10

local function Try(fn, ...)
	if type(fn) ~= "function" then return nil end
	-- met n: GetQuestLogTitle geeft gaten (nil) tussen de waarden, unpack zonder n mist die
	local r = { n = 0 }
	local function pack(...) r.n = select("#", ...); for i = 1, r.n do r[i] = (select(i, ...)) end end
	pack(pcall(fn, ...))
	if not r[1] then return nil end
	return unpack(r, 2, r.n)
end

-- "Kobold Candle: 3/8" (Classic) of "3/8 Kobold Candle" (retail): de getallen eruit.
local function Counts(text)
	local have, need = tostring(text or ""):match("(%d+)%s*/%s*(%d+)")
	return tonumber(have), tonumber(need)
end

local function Objectives(q, index)
	local list = {}
	local objs = q.questID and C_QuestLog and Try(C_QuestLog.GetQuestObjectives, q.questID)
	if type(objs) == "table" and #objs > 0 then
		for _, o in ipairs(objs) do
			local have, need = o.numFulfilled, o.numRequired
			if not have then have, need = Counts(o.text) end
			list[#list + 1] = { text = o.text or "", have = have, need = need, done = o.finished, kind = o.type }
		end
		return list
	end
	local n = Try(GetNumQuestLeaderBoards, index) or 0
	for j = 1, n do
		local text, kind, done = Try(GetQuestLogLeaderBoard, j, index)
		if text then
			local have, need = Counts(text)
			list[#list + 1] = { text = text, have = have, need = need, done = done, kind = kind }
		end
	end
	return list
end

-- De questtekst (voor items die je krijgt of moet gebruiken, maar die geen doel zijn).
-- Daarvoor moet de quest even "gekozen" zijn in het questlog; we zetten de keuze terug.
local function QuestText(q, index)
	if not q.questID then return "" end
	if textCache[q.questID] then return textCache[q.questID] end
	local text
	if type(GetQuestLogQuestText) == "function" then
		if type(SelectQuestLogEntry) == "function" and type(GetQuestLogSelection) == "function" then
			local old = Try(GetQuestLogSelection)
			ns.questTouched = true
			Try(SelectQuestLogEntry, index)
			local desc, obj = Try(GetQuestLogQuestText)
			text = (desc or "") .. " " .. (obj or "")
			if old then Try(SelectQuestLogEntry, old) end
		elseif C_QuestLog and C_QuestLog.SetSelectedQuest then
			local old = Try(C_QuestLog.GetSelectedQuest)
			ns.questTouched = true
			Try(C_QuestLog.SetSelectedQuest, q.questID)
			local desc, obj = Try(GetQuestLogQuestText)
			text = (desc or "") .. " " .. (obj or "")
			if old and old ~= 0 then Try(C_QuestLog.SetSelectedQuest, old) end
		end
	end
	if not text or not text:find("%S") then return "" end
	textCache[q.questID] = text:lower()
	return textCache[q.questID]
end

-- Lees dit terwijl de kopjes nog open zijn. De index kan daarna veranderen.
local function SpecialItem(index)
	local link = Try(GetQuestLogSpecialItemInfo, index)
	if type(link) == "string" then return tonumber(link:match("item:(%d+)")) end
end

-- Alle quests in je log, ook onder dichtgeklapte kopjes (Classic laat die anders niet zien).
local function ReadLog()
	local list = {}
	if type(GetQuestLogTitle) == "function" and type(GetNumQuestLogEntries) == "function" then
		-- Classic-manier (ook Forever): dichtgeklapte kopjes even openklappen.
		local collapsed = {}
		local n = Try(GetNumQuestLogEntries) or 0
		for i = 1, n do
			local title, _, _, isHeader, isCollapsed = Try(GetQuestLogTitle, i)
			if isHeader and isCollapsed and title then collapsed[title] = true end
		end
		if next(collapsed) and type(ExpandQuestHeader) == "function" then
			ns.questTouched = true
			Try(ExpandQuestHeader, 0)
		end
		-- in een pcall: gaat er iets mis, dan klappen we de kopjes hieronder tóch weer dicht
		local ok, err = pcall(function()
			n = Try(GetNumQuestLogEntries) or 0
			for i = 1, n do
				local title, level, _, isHeader, _, isComplete, _, questID = Try(GetQuestLogTitle, i)
				if title and not isHeader then
					local q = { title = title, level = level, questID = questID, complete = (isComplete == 1 or isComplete == true) }
					q.objectives = Objectives(q, i)
					q.special = SpecialItem(i)
					q.text = QuestText(q, i)
					list[#list + 1] = q
				end
			end
		end)
		if not ok then Log("quest log read: " .. tostring(err)) end
		if next(collapsed) and type(CollapseQuestHeader) == "function" then
			for i = (Try(GetNumQuestLogEntries) or 0), 1, -1 do
				local title, _, _, isHeader = Try(GetQuestLogTitle, i)
				if isHeader and collapsed[title] then Try(CollapseQuestHeader, i) end
			end
		end
	elseif C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
		-- Retail-manier.
		local n = Try(C_QuestLog.GetNumQuestLogEntries) or 0
		for i = 1, n do
			local info = Try(C_QuestLog.GetInfo, i)
			if info and not info.isHeader and info.title then
				local done = info.questID and C_QuestLog.IsComplete and Try(C_QuestLog.IsComplete, info.questID)
				local q = { title = info.title, level = info.level, questID = info.questID, complete = done and true or false }
				q.objectives = Objectives(q, i)
				q.special = SpecialItem(i)
				q.text = QuestText(q, i)
				list[#list + 1] = q
			end
		end
	end
	return list
end

local lastTouched = false -- heeft de vorige Build kopjes opengeklapt of een quest gekozen?
local byItem, questieItems = {}, nil

local function Links()
	local ch = ns.CharEntry and ns.CharEntry()
	if not ch then return {} end
	ch.questLinks = ch.questLinks or {}
	return ch.questLinks
end

-- Alleen expliciete ID's bewaren. Een tekstovereenkomst kan toeval zijn.
local function Remember(links, id, item)
	if not id or id <= 0 then return end
	links[id] = links[id] or {}
	links[id][item] = true
end

-- Questie is optioneel. Alleen actieve quests opzoeken, één keer per index.
local function QuestieIndex()
	local loader = _G.QuestieLoader
	local db = loader and loader:ImportModule("QuestieDB")
	local get = db and db.QueryQuestSingle
	local items = {}
	if not get then return items end
	local function Add(item, q)
		if type(item) == "number" and item > 0 then items[item] = q end
	end
	for id, q in pairs(byID) do
		Add(Try(get, id, "sourceItemId"), q)
		for _, item in pairs(Try(get, id, "requiredSourceItems") or {}) do Add(item, q) end
		local objectives = Try(get, id, "objectives")
		for _, entry in pairs(objectives and objectives[3] or {}) do Add(entry[1], q) end
	end
	return items
end

local function Build()
	ns.questTouched = false
	quests = ReadLog()
	byID, nameCache, byItem, questieItems = {}, {}, {}, nil
	local links = Links()
	for _, q in ipairs(quests) do
		local id = q.questID
		if id then
			byID[id] = q
			for item in pairs(links[id] or {}) do byItem[item] = q end
			if q.special then Remember(links, id, q.special) end
		end
	end
	for _, q in ipairs(quests) do
		if q.special then byItem[q.special] = q end
	end
end

local function Index()
	if dirty then
		local ok, err = pcall(Build)
		if not ok then Log("quest log: " .. tostring(err)) end
		dirty = false
		lastBuild = GetTime and GetTime() or 0
		lastTouched = ns.questTouched and true or false
	end
	return quests
end

-- Questlog opnieuw uitlezen bij de volgende vraag (bijv. vlak voor de herinnering bij inloggen).
function ns.QuestDirty() dirty = true end

-- Bij welke quest hoort een item met deze naam? Eerst de doelen ("Kobold Candle: 3/8"),
-- dan de questtekst ("Use the Kobold Candle ..."). Korte namen niet in de tekst zoeken.
local function QuestForName(name)
	if not name or name == "" then return nil end
	Index()
	local hit = nameCache[name]
	if hit ~= nil then return hit or nil end
	local low = name:lower()
	hit = false
	for _, q in ipairs(quests) do
		for _, o in ipairs(q.objectives or {}) do
			if o.text:lower():find(low, 1, true) then hit = { quest = q, obj = o }; break end
		end
		if hit then break end
	end
	if not hit and #low >= 4 then
		for _, q in ipairs(quests) do
			if (q.text or ""):find(low, 1, true) then hit = { quest = q }; break end
		end
	end
	nameCache[name] = hit
	return hit or nil
end

---------------------------------------------------------------------------
-- Wat is dit quest-item?
---------------------------------------------------------------------------

local startsCache = {} -- [itemID] = true/false: "This Item Begins a Quest" in de tooltip

-- Alleen quest-items (klasse 12) en "overig" (15) kunnen een quest starten: de rest niet scannen.
local function MaybeStarter(itemID)
	local get = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
	local classID = select(6, Try(get, itemID))
	return classID == 12 or classID == 15
end

local function StartsQuestByTooltip(bag, slot, itemID)
	if startsCache[itemID] ~= nil then return startsCache[itemID] end
	local want = ITEM_STARTS_QUEST
	if not want or not MaybeStarter(itemID) then startsCache[itemID] = false; return false end
	local found = false
	local data = C_TooltipInfo and C_TooltipInfo.GetBagItem and Try(C_TooltipInfo.GetBagItem, bag, slot)
	if type(data) == "table" and data.lines then
		for _, l in ipairs(data.lines) do
			if l.leftText == want then found = true end
		end
		startsCache[itemID] = found
	end
	return found
end

local function Completed(questID)
	if not questID then return false end
	if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
		return Try(C_QuestLog.IsQuestFlaggedCompleted, questID) and true or false
	end
	return Try(IsQuestFlaggedCompleted, questID) and true or false
end

-- Quest-restjes die je altijd wilt houden (geen markering, geen herinnering). Per karakter.
function ns.QuestKeep()
	local ch = ns.CharEntry and ns.CharEntry()
	if not ch then return {} end
	ch.questKeep = ch.questKeep or {}
	return ch.questKeep
end

-- "Remind me next level": [itemID] = je level toen je het uitstelde. Per karakter.
-- Pas als je hoger bent is het weer een restje (oranje rand, lijstje bij inloggen).
function ns.QuestSnooze()
	local ch = ns.CharEntry and ns.CharEntry()
	if not ch then return {} end
	ch.questSnooze = ch.questSnooze or {}
	return ch.questSnooze
end

local function PlayerLevel() return tonumber(Try(UnitLevel, "player")) or 0 end

local function MaxLevel()
	return tonumber(Try(GetMaxLevelForPlayerExpansion)) or tonumber(Try(GetMaxPlayerLevel))
		or tonumber(MAX_PLAYER_LEVEL)
end

-- Uitstellen tot het volgende level kan alleen als je nog kunt levelen.
function ns.QuestCanSnooze()
	local lvl, max = PlayerLevel(), MaxLevel()
	return lvl > 0 and not (max and lvl >= max)
end

local function ItemName(itemID, link)
	local n = link and link:match("%[(.-)%]")
	if n then return n end
	return C_Item and C_Item.GetItemInfo and Try(C_Item.GetItemInfo, itemID) or nil
end

-- Wat weten we van het item in dit tasvak?
-- kind: "active" (hoort bij een quest in je log), "start" (start een quest die je nog niet hebt),
-- "done" (start een quest die je al gedaan hebt), "unknown" (geen betrouwbare koppeling),
-- "kept" (je houdt het altijd), "snoozed" (herinnering pas
-- op een hoger level), of nil.
local RawState
function ns.QuestState(bag, slot, itemID, link, isQuest)
	local s = RawState(bag, slot, itemID, link, isQuest)
	if s and s.kind == "done" then
		if ns.QuestKeep()[itemID] then return { kind = "kept", was = s.kind } end
		local snooze = ns.QuestSnooze()
		local at = snooze[itemID]
		if at then
			if PlayerLevel() <= at then return { kind = "snoozed", was = s.kind, level = at + 1 } end
			snooze[itemID] = nil -- je bent hoger: weer gewoon een restje
		end
	end
	return s
end

-- "Kan waarschijnlijk weg": quest-item dat niet in je log staat (en dat je niet altijd houdt).
function ns.QuestLeftover(s)
	return s and s.kind == "done" or false
end

RawState = function(bag, slot, itemID, link, isQuest)
	if not (bag and slot and itemID) then return nil end
	local q = C_Container and C_Container.GetContainerItemQuestInfo and Try(C_Container.GetContainerItemQuestInfo, bag, slot)
	q = type(q) == "table" and q or {}
	local qid = q.questID
	if qid == 0 then qid = nil end
	Index()
	if qid and (q.isActive or byID[qid]) then
		Remember(Links(), qid, itemID)
		if byID[qid] then byItem[itemID] = byID[qid] end
		return { kind = "active", quest = byID[qid], questID = qid }
	end
	if byItem[itemID] then return { kind = "active", quest = byItem[itemID] } end
	if q.isActive then return { kind = "active" } end
	local quest = isQuest or q.isQuestItem
	local starts = qid or StartsQuestByTooltip(bag, slot, itemID)
	if not quest and not starts then return nil end
	local hit = QuestForName(ItemName(itemID, link))
	if hit then return { kind = "active", quest = hit.quest, obj = hit.obj } end
	if _G.QuestieLoader then
		questieItems = questieItems or Try(QuestieIndex) or {}
		if questieItems[itemID] then return { kind = "active", quest = questieItems[itemID] } end
	end
	if qid and Completed(qid) then return { kind = "done", questID = qid } end
	if starts then return { kind = "start", questID = qid } end
	return { kind = "unknown" }
end

-- Alleen bij het openen van het menu zoeken we ook naar andere passende doelen.
function ns.ItemQuests(e, state)
	Index()
	local result, seen = {}, {}
	local function Add(q)
		local key = q and (q.questID or q.title)
		if not key or seen[key] then return end
		seen[key] = true
		result[#result+1] = q
	end
	Add(state.quest or (state.questID and { questID = state.questID }))
	local name = ItemName(e.itemID, e.link)
	if name and name ~= "" then
		local low = name:lower()
		for _, q in ipairs(quests) do
			for _, o in ipairs(q.objectives or {}) do
				if o.text:lower():find(low, 1, true) then Add(q); break end
			end
		end
	end
	return result
end

---------------------------------------------------------------------------
-- Tooltip
---------------------------------------------------------------------------

local BLUE = "|cff66ccff"

-- Kleur zoals Blizzards questlog (Johan 2026-12-06: [44] groen bij Blizzard, geel bij ons): per quest
-- GetDifficultyColor(C_PlayerInfo.GetContentDifficultyQuestForPlayer(id)), 0 grijs t/m 4 rood.
-- Ontbreekt dat, dan de oude levelkleur. Verschil met de levelkleur = één logregel per quest.
local DIFF = { [0] = { r = 0.5, g = 0.5, b = 0.5 }, [1] = { r = 0.25, g = 0.75, b = 0.25 }, [2] = { r = 1, g = 0.82, b = 0 },
	[3] = { r = 1, g = 0.5, b = 0.25 }, [4] = { r = 1, g = 0.1, b = 0.1 } }
local colorLogged = {}
local function QuestColor(q, level)
	local lc = level and level > 0 and Try(GetQuestDifficultyColor, level)
	if type(lc) ~= "table" or not lc.r then lc = nil end
	local PI = rawget(_G, "C_PlayerInfo")
	local d = q.questID and PI and Try(PI.GetContentDifficultyQuestForPlayer, q.questID)
	if type(d) ~= "number" then return lc end
	local c = Try(rawget(_G, "GetDifficultyColor"), d)
	if type(c) ~= "table" or not c.r then c = DIFF[d] end
	if not c then return lc end
	if lc and not colorLogged[q.questID] and math.abs(c.r - lc.r) + math.abs(c.g - lc.g) + math.abs(c.b - lc.b) > 0.05 then
		colorLogged[q.questID] = true
		Log(("questkleur %s [%s]: Blizzard %d, level gaf %.2f/%.2f/%.2f"):format(q.title or "?", tostring(level), d, lc.r, lc.g, lc.b))
	end
	return c
end

local function QuestLabel(q)
	local name = q.title or "?"
	local level = tonumber(q.level)
	local text = level and level > 0 and ("[" .. level .. "] " .. name) or name
	local c = QuestColor(q, level)
	if type(c) == "table" and c.r then
		local f = math.floor
		return ("|cff%02x%02x%02x%s|r"):format(f(c.r * 255), f(c.g * 255), f(c.b * 255), text)
	end
	return "|cffffd100" .. text .. "|r"
end

-- Regels onder de tooltip. Werkt voor onze vakjes en die van Blizzard (bagID + slot).
function ns.QuestTooltip(tt, owner)
	if not (tt and owner) then return end
	local bag, slot
	if owner.isCarefreeItem and owner.group and owner.group.rep then
		bag, slot = owner.group.rep.bag, owner.group.rep.slot
	elseif owner.GetBagID and owner.GetID then
		bag, slot = Try(owner.GetBagID, owner), Try(owner.GetID, owner)
	end
	if not (bag and slot) then return end
	local info = C_Container.GetContainerItemInfo(bag, slot)
	if not (info and info.itemID) then return end
	-- alleen als de tooltip echt over dit item gaat
	if tt.GetItem then
		local _, link = tt:GetItem()
		local id = link and tonumber(link:match("item:(%d+)"))
		if id and id ~= info.itemID then return end
	end
	local isQuest = owner.group and owner.group.rep and owner.group.rep.quest
	local s = ns.QuestState(bag, slot, info.itemID, info.hyperlink, isQuest)
	if not s then return end
	local brand, full = ns.TipBrand()
	if not full then
		local hint = T("Shift: quest details")
		if s.kind == "unknown" then
			hint = T("Quest unknown. You may still need this item.")
		elseif s.kind == "done" then
			hint = "|cffff9933" .. T("Not in quest log") .. "|r  " .. T("Hold Shift for more.")
		end
		tt:AddLine(brand .. hint, 0.8, 0.8, 0.8, true)
		tt:Show()
		return
	end
	tt:AddLine(" ")
	if s.kind == "active" then
		if s.quest then
			tt:AddLine(BLUE .. "CarefreeBag:|r " .. T("For the quest %s"):format(QuestLabel(s.quest)), 1, 1, 1, true)
			local o = s.obj
			if s.quest.complete then
				tt:AddLine(T("Quest ready to turn in."), 0.25, 1, 0.25, true)
			elseif o and o.have and o.need then
				tt:AddLine(T("Progress: %d/%d"):format(o.have, o.need), 1, 1, 1, true)
			end
		else
			tt:AddLine(BLUE .. "CarefreeBag:|r " .. T("For a quest in your quest log."), 1, 1, 1, true)
		end
	elseif s.kind == "start" then
		tt:AddLine(BLUE .. "CarefreeBag:|r |cffffd100" .. T("Starts a quest. Right-click to read it and accept.") .. "|r", 1, 1, 1, true)
	elseif s.kind == "kept" then
		tt:AddLine(BLUE .. "CarefreeBag:|r " .. T("You always keep this item."), 1, 1, 1, true)
	elseif s.kind == "snoozed" then
		tt:AddLine(BLUE .. "CarefreeBag:|r " .. T("Not in your quest log. Reminder again at level %d."):format(s.level), 1, 1, 1, true)
	elseif s.kind == "done" then
		tt:AddLine(BLUE .. "CarefreeBag:|r " .. T("You already did the quest this item starts. It can probably go."), 1, 0.6, 0.2, true)
	else
		tt:AddLine(BLUE .. "CarefreeBag:|r " .. T("Quest unknown. You may still need this item."), 1, 1, 1, true)
	end
	if owner.questClick then tt:AddLine(T("Shift + right-click: quest options."), 0.7, 0.85, 1, true) end
	tt:Show()
end

function ns.QuestSetKeep(itemID, keep, link)
	ns.QuestKeep()[itemID] = keep or nil
	if keep then ns.QuestSnooze()[itemID] = nil end -- altijd houden gaat voor uitstellen
	local name = link or tostring(itemID)
	if keep then
		ns.Print(T("%s is kept. No more reminders."):format(name))
	else
		ns.Print(T("%s: you get reminders again."):format(name))
	end
	Log("quest keep " .. tostring(itemID) .. " = " .. tostring(keep))
	if ns.Refresh then pcall(ns.Refresh) end
end

-- Herinnering uitstellen tot je een level hoger bent (on = true), of weer nu (on = false).
-- quiet = geen chatregel (bij "All next level" in het lijstje).
function ns.QuestSetSnooze(itemID, on, link, quiet)
	local lvl = PlayerLevel()
	ns.QuestSnooze()[itemID] = on and lvl or nil
	local name = link or tostring(itemID)
	if quiet then
		-- niets melden
	elseif on then
		ns.Print(T("%s: reminder again at level %d."):format(name, lvl + 1))
	else
		ns.Print(T("%s: you get reminders again."):format(name))
	end
	Log("quest snooze " .. tostring(itemID) .. " = " .. tostring(on and lvl))
	if ns.Refresh then pcall(ns.Refresh) end
end

---------------------------------------------------------------------------
-- Markering op de vakjes in het tassenvenster
---------------------------------------------------------------------------

local START_ICON = "Interface\\GossipFrame\\AvailableQuestIcon" -- geel "!"

local function Parts(b)
	if b.cfbQuest then return b.cfbQuest end
	local p = {}
	p.icon = b:CreateTexture(nil, "OVERLAY", nil, 7)
	p.icon:SetSize(14, 14)
	p.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
	p.icon:Hide()
	-- Kan waarschijnlijk weg: vaste oranje rand (knippert niet, anders dan "nieuw" en "quest start").
	-- Twee lagen over elkaar: één laag was in het spel te zwak.
	local function Ring(sub)
		local t = b:CreateTexture(nil, "OVERLAY", nil, sub)
		t:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
		t:SetBlendMode("ADD")
		t:SetVertexColor(1, 0.45, 0)
		t:SetPoint("CENTER")
		t:SetSize(ns.TILE * 1.85, ns.TILE * 1.85)
		t:Hide()
		return t
	end
	p.border = Ring(4)
	p.border2 = Ring(5)
	-- Quest-start: lichtblauwe, rustig pulserende rand. Anders dan de gouden "nieuw"-rand,
	-- en hij blijft tot de quest in je log staat (niet weg bij hover).
	p.glow = b:CreateTexture(nil, "OVERLAY", nil, 6)
	p.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	p.glow:SetBlendMode("ADD")
	p.glow:SetVertexColor(0.3, 0.75, 1)
	p.glow:SetPoint("CENTER")
	p.glow:SetSize(ns.TILE * 1.9, ns.TILE * 1.9)
	p.glow:Hide()
	local okA, ag = pcall(p.glow.CreateAnimationGroup, p.glow)
	if okA and ag then
		ag:SetLooping("BOUNCE")
		local a = ag:CreateAnimation("Alpha")
		a:SetFromAlpha(1); a:SetToAlpha(0.1); a:SetDuration(1.2)
		p.pulse = ag
	end
	b.cfbQuest = p
	return p
end

-- Aangeroepen voor elk vakje in het tassenvenster (BagWindow.lua, SetupItemButton).
function ns.QuestMark(b, g)
	local e = g and g.rep
	local s = e and ns.QuestState(e.bag, e.slot, e.itemID, e.link, e.quest)
	local kind = s and s.kind
	if not kind and not b.cfbQuest then return end
	local p = Parts(b)
	b.questKind = kind
	local leftover = not b.isMini and ns.QuestLeftover(s)
	if kind == "start" then
		p.icon:SetTexture(START_ICON); p.icon:SetVertexColor(1, 1, 1); p.icon:SetSize(14, 14); p.icon:Show()
	else
		-- restjes: geen icoon (Johan: vraagteken weg), alleen oranje rand + grijs icoon
		p.icon:Hide()
	end
	p.border:SetShown(leftover)
	p.border2:SetShown(leftover)
	local info = e and e.info
	SetItemButtonDesaturated(b, leftover or (info and info.isLocked) or false)
	local glow = kind == "start" and ns.searchText == ""
	p.glow:SetShown(glow)
	if glow then
		ns.HideNewLook(b) -- de quest-gloed gaat voor WoW's "nieuw"-rand
		if p.pulse and not (p.pulse.IsPlaying and p.pulse:IsPlaying()) then p.pulse:Play() end
	elseif p.pulse then
		p.pulse:Stop()
	end
end

---------------------------------------------------------------------------
-- Events: questlog veranderd = opnieuw uitlezen (en het venster bijwerken)
---------------------------------------------------------------------------

local refreshPending = false
local function ScheduleRefresh()
	if refreshPending then return end
	refreshPending = true
	C_Timer.After(0.5, function()
		refreshPending = false
		if ns.main and ns.main:IsShown() and ns.Refresh then pcall(ns.Refresh) end
		if ns.QuestStartCheck then pcall(ns.QuestStartCheck) end
	end)
end

function ns.QuestEvent(event, a1)
	if event == "QUEST_LOG_UPDATE" then
		-- Ons eigen uitlezen (kopjes open/dicht, quest kiezen) geeft ook deze melding: die
		-- negeren we heel even, maar alleen als we het questlog echt aangeraakt hebben.
		local now = GetTime and GetTime() or 0
		if not dirty and lastTouched and now - lastBuild < 0.3 then return end
		dirty = true
		ScheduleRefresh()
	elseif event == "UNIT_QUEST_LOG_CHANGED" and a1 ~= "player" then
		return
	elseif event == "QUEST_ACCEPTED" or event == "QUEST_REMOVED" or event == "QUEST_TURNED_IN"
		or event == "UNIT_QUEST_LOG_CHANGED" or event == "QUEST_WATCH_UPDATE" then
		-- echte veranderingen (voortgang, nieuwe of ingeleverde quest): altijd opnieuw uitlezen
		dirty = true
		if a1 and (event == "QUEST_TURNED_IN" or event == "QUEST_REMOVED") then
			textCache[a1] = nil
			Links()[a1] = nil
		end
		ScheduleRefresh()
	elseif event == "BAG_UPDATE_DELAYED" or event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_ENTERING_WORLD" then
		-- laadscherm voorbij: na 3 s mag het quest-startvenster een basis nemen (QuestStart.lua)
		if event == "PLAYER_ENTERING_WORLD" and ns.QuestStartReady then C_Timer.After(3, ns.QuestStartReady) end
		if ns.QuestStartCheck then pcall(ns.QuestStartCheck) end
		-- a1 = isInitialLogin: alleen bij echt inloggen het lijstje met restjes (QuestReminder.lua)
		if event == "PLAYER_ENTERING_WORLD" and a1 and ns.QuestReminderLogin then pcall(ns.QuestReminderLogin) end
	end
end

local events = CreateFrame("Frame")
for _, ev in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "BAG_UPDATE_DELAYED",
	"PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "PLAYER_ENTERING_WORLD", "UNIT_QUEST_LOG_CHANGED", "QUEST_WATCH_UPDATE" }) do
	pcall(events.RegisterEvent, events, ev)
end
events:SetScript("OnEvent", function(_, event, a1)
	-- gevecht begint: het quest-startvenster (beveiligde knop) moet weg, ook als CFB uit staat
	if event == "PLAYER_REGEN_DISABLED" and ns.QuestStartCombat then pcall(ns.QuestStartCombat) end
	if not (ns.DB and ns.DB.enabled ~= false) then return end
	local ok, err = pcall(ns.QuestEvent, event, a1)
	if not ok then Log("quest items: " .. tostring(err)) end
end)
ns.questEvents = events
