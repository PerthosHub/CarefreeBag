-- CarefreeBag: Start.lua
-- Opstarten en /cfb-commando's. De andere events regelt elk bestand zelf (ns.OnEvent, zie Core.lua).
-- Gedeelde namen staan in de addon-tabel `ns` (zie CLAUDE.md).
local ADDON, ns = ...
-- uit eerdere bestanden:
local BuildConfig, BuildMain, BuildMinimapButton, CharEntry, CheckOtherBags = ns.BuildConfig, ns.BuildMain, ns.BuildMinimapButton, ns.CharEntry, ns.CheckOtherBags
local Defaults, FixOrder, HookBags, Log, MyFullName, Print = ns.Defaults, ns.FixOrder, ns.HookBags, ns.Log, ns.MyFullName, ns.Print
local ResetOrder, ScheduleRestack, ShowMain, SnapBags, SurnameSep, Try = ns.ResetOrder, ns.ScheduleRestack, ns.ShowMain, ns.SnapBags, ns.SurnameSep, ns.Try
local T = ns.T

---------------------------------------------------------------------------
-- Opstarten
---------------------------------------------------------------------------

ns.OnEvent("ADDON_LOADED", "settings", function(_, name)
	if name == ADDON then Defaults() end
end)

ns.OnEvent("PLAYER_LOGIN", "login", function()
	-- Volgorde telt: eerst de vensters, dan pas naar events luisteren.
	Try("order", FixOrder)
	Try("window", BuildMain)
	Try("options", BuildConfig)
	Try("minimap", BuildMinimapButton)
	Try("settings", ns.RegisterSettings)
	Try("bags", HookBags)
	Try("bag swap", ns.SetupBagSwap)
	Try("bag bar", ns.SetupBagBar)
	C_Timer.After(3, function() ns.ScheduleBagCheck() end)
	C_Timer.After(2, function() Try("other bags", CheckOtherBags) end)
	ns.mail.step = false
	ns.DB.mailStep = nil -- niet meer onthouden: elk mailboxbezoek eerst automatisch proberen
	ns.StartEvents()
	-- Alleen bij de eerste keer en na een update iets in de chat, niet bij elke login.
	if not ns.DB.lastVersion then
		Print(T("v%s loaded. Open your bags as usual, or type /cfb for options."):format(ns.VERSION))
	elseif ns.DB.lastVersion ~= ns.VERSION then
		Print(T("updated to v%s."):format(ns.VERSION))
	end
	ns.DB.lastVersion = ns.VERSION
	Log("v" .. ns.VERSION .. " loaded as '" .. tostring(MyFullName()) .. "', name separator: '" .. tostring(SurnameSep()) .. "'")
	ns.Note("login", "v" .. ns.VERSION .. " as '" .. tostring(MyFullName()) .. "'") -- context bij de belangrijke momenten
	ScheduleRestack()
	C_Timer.After(3, function() Try("snapshot", SnapBags) end)
end)

-- Waar zit de "taint"? (Johan 2026-12-05: questitem pas na /reload weer te gebruiken.) Op het
-- moment van de blokkade: welke velden van het aangeklikte vakje en welke WoW-globals zijn door
-- CFB aangeraakt. Onze eigen namen en velden tellen niet mee, die horen zo.
-- (UISpecialFrames, dus Escape, is een bekende route die hier niet in staat; zie ook taint.log.)
local OWN_FIELDS = { count = true, group = true, isCarefreeItem = true, multi = true,
	overlay = true, splitCatch = true, swapMark = true, watch = true,
	cfbQuest = true, questKind = true, stockText = true, isMini = true, isLootBar = true }
local function Own(k)
	return OWN_FIELDS[k] or k:find("^Carefree") or k:find("^CAREFREE") or k:find("^SLASH_CAREFREE")
end
local function TaintedByUs(t)
	local list = {}
	for k in pairs(t) do
		if type(k) == "string" and not Own(k) then
			local secure, by = issecurevariable(t, k)
			if not secure and by == ADDON then list[#list + 1] = k end
		end
	end
	table.sort(list)
	local more = #list - 25
	if more > 0 then
		for i = #list, 26, -1 do list[i] = nil end
		list[#list + 1] = "+" .. more .. " more"
	end
	return #list > 0 and table.concat(list, ", ") or "none"
end

-- Blizzard-tabellen die bij een klik op een tasvak meedoen.
local BLIZZ = { "StackSplitFrame", "MerchantFrame", "BankFrame", "StaticPopupDialogs" }
local lastScan
local function NoteTaint(frame)
	if not issecurevariable then return end
	-- hooguit eens per minuut: heel _G aflopen geeft anders een hapering bij elke blokkade
	if lastScan and GetTime() - lastScan < 60 then return end
	lastScan = GetTime()
	local line = "slot fields: " .. (frame and TaintedByUs(frame) or "no click") .. " | globals: " .. TaintedByUs(_G)
	for _, name in ipairs(BLIZZ) do
		local t = _G[name]
		local found = type(t) == "table" and TaintedByUs(t)
		if found and found ~= "none" then line = line .. " | " .. name .. ": " .. found end
	end
	ns.Note("taint", line)
end

-- Welke WoW-vensters open staan (vendor, bank, post, ...), kort.
local WINDOWS = { { "MerchantFrame", "vendor" }, { "BankFrame", "bank" }, { "MailFrame", "mail" },
	{ "TradeFrame", "trade" }, { "AuctionHouseFrame", "AH" }, { "AuctionFrame", "AH" }, { "LootFrame", "loot" },
	{ "GuildBankFrame", "guild bank" }, { "QuestFrame", "quest" }, { "GossipFrame", "gossip" } }
local function OpenWindows()
	local list, seen = {}, {}
	for _, w in ipairs(WINDOWS) do
		local f = _G[w[1]]
		if type(f) == "table" and f.IsShown and f:IsShown() and not seen[w[2]] then
			seen[w[2]] = true
			list[#list + 1] = w[2]
		end
	end
	return #list > 0 and table.concat(list, ",") or "none"
end

-- Korte context bij een blokkade, voor /cfb error én de gebruiksstatistieken (Paco Pacoa kreeg er
-- 71 in 10 dagen, maar WoW zegt alleen "UNKNOWN()"). Geen wisselende getallen (vrije vakjes, seconden):
-- de statistieken tellen per unieke tekst (max 20). Wel: combat, open vensters, laatste klik op een
-- CFB-vakje (welke knop, welk item, groot of mini, gemaakt in combat) en wat CFB vlak daarvoor deed.
local function BlockContext(free, now)
	local parts = { "combat " .. (InCombatLockdown and InCombatLockdown() and "yes" or "no"), "open: " .. OpenWindows() }
	if free and #free == 0 then parts[#parts + 1] = "bags full" end
	local c = ns.lastClick
	if c and now - c.t < 15 then
		parts[#parts + 1] = ("click: %s%s on %s %s %s%s"):format((tostring(c.button):gsub("Button", "")),
			c.shift and "+shift" or "", tostring(c.id), c.frame and c.frame.isMini and "(mini)" or "(bag)",
			now - c.t < 2 and "just now" or "earlier", c.combatMade and ", made in combat" or "")
	else
		parts[#parts + 1] = "no click"
	end
	if SpellIsTargeting and SpellIsTargeting() then parts[#parts + 1] = "targeting" end
	local l = ns.lastLog
	if l and now - l.t < 10 then
		parts[#parts + 1] = ("before: %s"):format(l.msg:gsub("%d%d%d%d+", "#"):sub(1, 40))
	end
	return table.concat(parts, "; ")
end
ns.BlockContext = BlockContext -- voor de test

-- WoW blokkeerde iets van ons: onthouden voor /cfb error (Chores.lua en Mail.lua reageren er zelf op).
local function Blocked(event, addon, what)
	if addon ~= ADDON then return end
	local now = GetTime()
	-- welke toestand erbij hoorde (voor later terugkijken, ook via de statistieken)
	local okS, _, free = pcall(ns.Scan)
	local okC, context = pcall(BlockContext, okS and free or nil, now)
	ns.SetError(event .. ": " .. tostring(what) .. " [" .. (okC and context or "context failed") .. "]")
	-- Wat deed je vlak daarvoor? (Johan wist het niet meer, 27-11): de laatste klik op een
	-- CFB-vakje en of WoW op een doel wachtte. Apart genoteerd, zodat de fout zelf gelijk blijft.
	local c = ns.lastClick
	local targeting = SpellIsTargeting and SpellIsTargeting() and "yes" or "no"
	if c and now - c.t < 15 then
		ns.Note("blocked", ("%s after a %s%s on item %s at %d:%d, %.1f s before, waiting for a target: %s, clam tried: %s, button made in combat: %s"):format(
			tostring(what), c.button, c.shift and "+shift" or "", tostring(c.id), c.bag or -9, c.slot or -9, now - c.t,
			targeting, ns.ClamTriedRecently and ns.ClamTriedRecently() and "yes" or "no", c.combatMade and "yes" or "no"))
	else
		ns.Note("blocked", ("%s, no click on a CFB slot in the last 15 s, waiting for a target: %s, clam tried: %s"):format(
			tostring(what), targeting, ns.ClamTriedRecently and ns.ClamTriedRecently() and "yes" or "no"))
	end
	ns.Try("taint log", NoteTaint, c and now - c.t < 15 and c.frame or nil)
end
ns.OnEvent("ADDON_ACTION_BLOCKED", "blocked", Blocked)
ns.OnEvent("ADDON_ACTION_FORBIDDEN", "blocked", Blocked)

---------------------------------------------------------------------------
-- /cfb
---------------------------------------------------------------------------

SLASH_CAREFREEBAG1 = "/carefree"
SLASH_CAREFREEBAG2 = "/cfb"
SlashCmdList["CAREFREEBAG"] = function(msg)
	msg = (msg or ""):lower():match("^%s*(.-)%s*$")
	if msg == "show" or msg == "tassen" then
		ShowMain()
	elseif msg == "minimap" then
		ns.DB.hideMinimap = not ns.DB.hideMinimap
		if CarefreeBagMinimapButton then CarefreeBagMinimapButton:SetShown(not ns.DB.hideMinimap) end
	elseif msg == "log" then
		local l = ns.DB.log or {}
		Print(T("last %d lines of the log:"):format(math.min(15, #l)))
		for i = math.max(1, #l - 14), #l do print("  " .. l[i]) end
	elseif msg == "resetgroups" then
		-- Groepen van dit karakter terugzetten naar de accountlijst van vóór 1.3.0.
		local ch = CharEntry()
		if ch then
			ch.cats, ch.order, ch.sort, ch.collapsed, ch.hiddenGroups = nil, nil, nil, nil, nil
			ch.folded, ch.quickOrder, ch.keysExpanded = nil, nil, nil
			ns.catsNamed = nil
			CharEntry(); ResetOrder(); ns.Refresh(); ns.RefreshConfig()
			Print(T("Groups of this character reset."))
			Log("groups reset by /cfb resetgroups")
		end
	elseif msg == "dev" and ns.devBuild then
		ns.OpenDev()
	elseif msg == "stats" then
		ns.StatsReport()
	elseif msg == "fout" or msg == "error" then
		Print(T("last error: %s"):format(tostring(ns.DB.lastError or T("none")) .. (ns.DB.lastErrorTime and (" (" .. ns.DB.lastErrorTime .. ")") or "")))
	else
		ns.ToggleConfig()
	end
end
