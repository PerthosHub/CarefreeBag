-- CarefreeBag: Core.lua
-- Basis: versie, teksten (T), log, instellingen (Defaults), groepen per karakter (CharEntry).
-- Gedeelde namen staan in de addon-tabel `ns` (zie CLAUDE.md).
local ADDON, ns = ...

ns.VERSION = "1.30.0"
do -- versie uit de .toc (bij een release vult de packager die in vanuit de git-tag)
	local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	local v = get and get(ADDON, "Version")
	if v and v ~= "" and not v:find("@") then ns.VERSION = (v:gsub("^v", "")) end -- tag "v1.2.3" -> "1.2.3"
end


function ns.Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99CarefreeBag|r: " .. tostring(msg))
end

-- Teksten: Engels in de code; vertalingen (nl, de, fr, ...) staan in Locales.lua.
local L = ns.L or {}
ns.L = L
function ns.T(s, lang)
	local t = ns.DB and L[lang or ns.DB.lang]
	return (t and t[s]) or s
end

ns.LANGS = {
	{ "en", "English" }, { "nl", "Nederlands" }, { "de", "Deutsch" }, { "fr", "Français" },
	{ "es", "Español" }, { "it", "Italiano" }, { "pt", "Português" }, { "ru", "Русский" },
}
function ns.LangName(code)
	for _, l in ipairs(ns.LANGS) do if l[1] == code then return l[2] end end
	return "English"
end
-- Taal van de WoW-client (er bestaat geen Nederlandse client, dus nl kies je zelf).
function ns.ClientLanguage()
	local map = { deDE = "de", frFR = "fr", esES = "es", esMX = "es", itIT = "it", ptBR = "pt", ptPT = "pt", ruRU = "ru" }
	return map[GetLocale and GetLocale() or ""] or "en"
end










-- Logboek in de SavedVariables (laatste 80 regels). Lees met /cfb log.
function ns.Log(msg)
	if not ns.DB then return end
	ns.DB.log = ns.DB.log or {}
	local stamp = date and date("%d-%m %H:%M:%S") or tostring(GetTime())
	table.insert(ns.DB.log, stamp .. "  " .. tostring(msg))
	while #ns.DB.log > 300 do table.remove(ns.DB.log, 1) end
	-- Laatste regel onthouden: bij een blokkade zeggen we wat CFB vlak daarvoor deed (Start.lua, Blocked).
	ns.lastLog = { msg = tostring(msg), t = GetTime and GetTime() or 0 }
end

-- WoW's eigen "nieuw item"-effect op een tasknop (rand in de kleur van het item + flits, weg bij
-- aanwijzen) verbergen. Mini bag: daar is alles nieuw. Quest-gloed: die gaat voor. Alleen
-- verbergen, niet C_NewItems.RemoveNewItem: het item blijft "nieuw" voor de grote tas.
-- Geeft terug wat aan stond (voor de log). Na b:Show() aanroepen: de knop zet het zelf aan bij tonen.
local NEW_LOOK = { "NewItemTexture", "BattlepayItemTexture", "flash" }
local NEW_ANIMS = { "newitemglowAnim", "flashAnim" }
function ns.HideNewLook(b)
	local was = {}
	for _, k in ipairs(NEW_LOOK) do
		local t = b[k]
		if type(t) == "table" then
			if t.IsShown and t:IsShown() then was[#was + 1] = k end
			if t.Hide then pcall(t.Hide, t) end
		end
	end
	for _, k in ipairs(NEW_ANIMS) do
		local a = b[k]
		if type(a) == "table" then
			if a.IsPlaying and a:IsPlaying() then was[#was + 1] = k end
			if a.Stop then pcall(a.Stop, a) end
		end
	end
	return was
end

-- Belangrijke momenten (clams, tassen vol, geblokkeerd door WoW, fouten) apart bewaren in
-- DB.events (laatste 200), zodat ze later nog terug te lezen zijn, ook als het gewone log al
-- is doorgeschoven (Johan kan niet altijd meteen uitzoeken wat er gebeurde). Staat ook in het log.
-- Dezelfde regel binnen 10 s maar één keer (ook als er andere regels tussen zitten,
-- bijv. twee aanbiedingen bij volle tassen die bij elke tas-update terugkomen).
local recentNotes = {}
function ns.Note(kind, msg)
	if not ns.DB then return end
	local line = kind .. ": " .. tostring(msg)
	local now = GetTime and GetTime() or 0
	if recentNotes[line] and now - recentNotes[line] < 10 then return end
	for l, t in pairs(recentNotes) do if now - t >= 10 then recentNotes[l] = nil end end
	recentNotes[line] = now
	ns.Log(line)
	ns.DB.events = ns.DB.events or {}
	local stamp = date and date("%d-%m %H:%M:%S") or tostring(now)
	table.insert(ns.DB.events, stamp .. "  " .. line)
	while #ns.DB.events > 200 do table.remove(ns.DB.events, 1) end
end

-- Fout onthouden (voor /cfb error) mét tijdstip, en in de belangrijke momenten.
function ns.SetError(msg)
	if not ns.DB then return end
	ns.DB.lastError = tostring(msg)
	ns.DB.lastErrorTime = date and date("%d-%m %H:%M:%S") or nil
	ns.Note("error", msg)
	if ns.StatsError then pcall(ns.StatsError, msg) end -- gebruiksstatistieken (Stats.lua, alleen met toestemming)
end

-- Iets uitvoeren; gaat het mis, dan in het logboek, bij /cfb error en één regel in de chat.
function ns.Try(label, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		ns.SetError(label .. ": " .. tostring(err))
		ns.Print(ns.T("error in %s: %s"):format(label, tostring(err)))
	end
	return ok
end

---------------------------------------------------------------------------
-- Events: elk bestand meldt zelf waar het op reageert, met ns.OnEvent(event, naam, functie).
-- De functie krijgt (event, ...) zoals WoW ze geeft. Een fout in één bestand stopt de andere niet.
-- Tot PLAYER_LOGIN luisteren we alleen naar ADDON_LOADED en PLAYER_LOGIN (vensters bestaan nog niet).
---------------------------------------------------------------------------

local bus = CreateFrame("Frame")
local handlers = {}
local live = false
bus:RegisterEvent("ADDON_LOADED") -- de tests vuren alle events af op het frame dat dit als eerste registreert
bus:RegisterEvent("PLAYER_LOGIN")

function ns.OnEvent(event, label, fn)
	local list = handlers[event]
	if not list then
		list = {}
		handlers[event] = list
		if live then pcall(bus.RegisterEvent, bus, event) end
	end
	list[#list + 1] = { label = label, fn = fn }
end

-- Aangeroepen bij PLAYER_LOGIN (Start.lua), als alle vensters er zijn.
function ns.StartEvents()
	live = true
	for event in pairs(handlers) do
		if event ~= "ADDON_LOADED" and event ~= "PLAYER_LOGIN" then pcall(bus.RegisterEvent, bus, event) end
	end
end

bus:SetScript("OnEvent", function(_, event, ...)
	if not live and event ~= "ADDON_LOADED" and event ~= "PLAYER_LOGIN" then return end
	local list = handlers[event]
	if not list then return end
	for i = 1, #list do ns.Try(list[i].label, list[i].fn, event, ...) end
end)

---------------------------------------------------------------------------
-- Instellingen
---------------------------------------------------------------------------

-- Kant-en-klare categorieën: vullen zichzelf op itemsoort (zoals WoW die in de
-- tooltip toont). De naam staat vast, zodat altijd duidelijk is wat erin komt.
-- Itemsoort (Enum.ItemClass): 0 Consumable, 2 Weapon, 3 Gem, 4 Armor, 7 Tradegoods,
-- 8 ItemEnhancement, 9 Recipe, 19 Profession. Consumable-subsoort: 1 Potion,
-- 2 Elixir, 3 Flask, 4 Scroll, 5 Food & Drink.
-- Volgorde = voorrang: Food & Drink wint van het bredere Consumables.
ns.PRESETS = {
	{ id = "food", name = "Food & Drink", tip = "Fills itself with food and drink.",
		match = function(e) return e.classID == 0 and e.subclassID == 5 end },
	{ id = "potions", name = "Potions & Elixirs", tip = "Fills itself with potions, elixirs and flasks.",
		match = function(e) return e.classID == 0 and (e.subclassID == 1 or e.subclassID == 2 or e.subclassID == 3) end },
	{ id = "scrolls", name = "Scrolls", tip = "Fills itself with scrolls.",
		match = function(e) return e.classID == 0 and e.subclassID == 4 end },
	{ id = "consum", name = "Consumables", tip = "Fills itself with food, drink, potions, elixirs, scrolls, bandages and enchants.",
		match = function(e) return e.classID == 0 or e.classID == 8 end },
	{ id = "prof", name = "Professions", tip = "Fills itself with trade goods and recipes.",
		match = function(e) return e.classID == 3 or e.classID == 7 or e.classID == 9 or e.classID == 19 end },
	{ id = "gear", name = "Gear", tip = "Fills itself with weapons and armor you can wear.",
		match = function(e) return (e.classID == 2 or e.classID == 4) and (e.equipLoc or "") ~= "" end },
}
ns.PRESET = {}
for i, p in ipairs(ns.PRESETS) do p.rank = i; ns.PRESET[p.id] = p end

-- Nieuwe installaties beginnen met drie kant-en-klare categorieën.
local DEFAULT_CATS = { "consum", "prof", "gear" }

function ns.Defaults()
	local fresh = (CarefreeBagDB == nil) or (next(CarefreeBagDB) == nil)
	CarefreeBagDB = CarefreeBagDB or {}
	ns.DB = CarefreeBagDB
	if fresh then ns.DB.materialWait = 7200 end
	if ns.DB.defaultBagBar == nil then ns.DB.defaultBagBar = fresh and "recent" or "blizzard" end
	-- Taal: bestaande installaties (van voor 0.6.0) waren Nederlands.
	if ns.DB.lang == nil then ns.DB.lang = fresh and ns.ClientLanguage() or "nl" end
	if not L[ns.DB.lang] and ns.DB.lang ~= "en" then ns.DB.lang = "en" end
	-- Auto Sell: nieuwe gebruikers krijgen bij de eerste vendor een vraag.
	if ns.DB.autoSellAsked == nil then ns.DB.autoSellAsked = (not fresh) and ns.DB.autoSell ~= nil end
	ns.DB.chars = ns.DB.chars or {}     -- per karakter: { assign = { [itemID] = categorie-key } }
	ns.DB.hidden = ns.DB.hidden or {}   -- [itemID] = true
	ns.DB.locked = nil               -- locken is weggehaald in 0.3.0
	ns.DB.invest = nil               -- AH-prijslog van een weggehaalde functie
	if not ns.DB.cats then
		ns.DB.cats = {}
		for _, id in ipairs(DEFAULT_CATS) do
			ns.DB.cats[#ns.DB.cats + 1] = { key = id, preset = id }
		end
	end
	-- 1.1.0-test had "auto"; kant-en-klare categorieën krijgen hun vaste naam in jouw taal.
	local OLD = { consumable = "consum", profession = "prof", gear = "gear" }
	for _, c in ipairs(ns.DB.cats) do
		if c.auto then c.preset = OLD[c.auto]; c.auto = nil end
		if c.preset and ns.PRESET[c.preset] then c.name = ns.T(ns.PRESET[c.preset].name) else c.preset = nil end
	end
	-- Post: elke categorie heeft zijn eigen adres (mailTo). Oude instellingen omzetten.
	if ns.DB.bankAlt ~= nil or ns.DB.boeAlt ~= nil then
		for _, c in ipairs(ns.DB.cats) do
			if c.mail == "bank" and ns.DB.bankAlt and ns.DB.bankAlt ~= "" then c.mailTo = ns.DB.bankAlt
			elseif c.mail == "boe" and ns.DB.boeAlt and ns.DB.boeAlt ~= "" then c.mailTo = ns.DB.boeAlt end
			c.mail = nil
		end
		if ns.DB.boeMail == nil then ns.DB.boeMail = ns.DB.boeAlt or "" end
		ns.DB.bankAlt, ns.DB.boeAlt = nil, nil
	end
	if ns.DB.boeMail == nil then ns.DB.boeMail = "" end
	-- Oude accountkeuze alleen meenemen voor adressen die al bestonden.
	if ns.DB.mailAlwaysAuto then
		local function Upgrade(cats)
			for _, c in ipairs(cats or {}) do
				if (c.mailTo or "") ~= "" and not c.mailMode then c.mailMode = "send" end
			end
		end
		Upgrade(ns.DB.cats)
		for _, ch in pairs(ns.DB.chars) do Upgrade(ch.cats) end
		if ns.DB.boeMail ~= "" and not ns.DB.boeMailMode then ns.DB.boeMailMode = "send" end
		ns.DB.mailAlwaysAuto = nil
	end
	ns.DB.merge, ns.DB.autoStack = true, true -- altijd aan: dit is wat CarefreeBag doet
	-- Vaste groepen aan/uit. Uit = de items vallen terug naar Overig.
	ns.DB.fixedOn = ns.DB.fixedOn or {}
	if ns.DB.fixedOn.boe == nil then ns.DB.fixedOn.boe = (ns.DB.boeAuto ~= false) end
	ns.DB.boeAuto = nil
	for _, k in ipairs({ "quest", "keys", "grey" }) do
		if ns.DB.fixedOn[k] == nil then ns.DB.fixedOn[k] = true end
	end
	-- De oude standaard verborg de hele sleutelring. Eenmalig naar het compacte icoon.
	if ns.DB.keysOffDone then ns.DB.fixedOn.keys = true; ns.DB.keysOffDone = nil end
	-- To Bank (issue #32): standaard uit (Johans keuze); aanzetten in de opties.
	if ns.DB.fixedOn.toBank == nil then ns.DB.fixedOn.toBank = false end
	if ns.DB.enabled == nil then ns.DB.enabled = (ns.DB.replaceBags ~= false) end
	ns.DB.replaceBags = nil
	ns.DB.questAuto = true -- quest-items gaan altijd naar Quest (groep uit = naar Overig)
	ns.DB.greyAuto = true -- grijze items gaan altijd naar Auto Sell
	if ns.DB.autoSell == nil then ns.DB.autoSell = false end
	if ns.DB.autoOpenClams == nil then ns.DB.autoOpenClams = true end -- clams na het looten openen
	if ns.DB.autoBags == nil then ns.DB.autoBags = true end -- betere tassen vanzelf aandoen (BagSwap.lua)
	if ns.DB.mailSubject == nil then ns.DB.mailSubject = true end -- onderwerp van een mail vanzelf invullen (Mail.lua)
	if ns.DB.bagFill == nil then ns.DB.bagFill = true end -- vulbalk op de rugzakknop van WoW (BlizzBagBar.lua)
	ns.DB.conflictOK = ns.DB.conflictOK or {}
	ns.DB.maxCols = ns.DB.maxCols or 14  -- breder dan dit wordt het venster niet; daarna scrollen
	ns.DB.cols = nil
	ns.DB.minimapAngle = ns.DB.minimapAngle or 230
end

-- Forever gebruikt voornaam + achternaam ("Voornaam Achternaam"). Intern zet de game er
-- een vast scheidingsteken tussen. Dat teken lezen we uit de game zelf, of we leiden
-- het af van je eigen naam.
function ns.SurnameSep()
	local c = Constants and Constants.CharacterNameSeparatorConsts
	local sep = c and c.CHARACTERNAME_SURNAME_SEPARATOR
	if type(sep) == "string" and sep ~= "" then return sep end
	local me = UnitName("player")
	if me and me:find("-", 1, true) then return "-" end
	if me and me:find(" ", 1, true) then return " " end
	return nil
end

function ns.FullName(input)
	input = (input or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local first, last = input:match("^([^%s%-]+)[%s%-]+([^%s%-]+)$")
	local sep = ns.SurnameSep()
	if first and sep then return first .. sep .. last end
	return input
end

-- Je eigen volledige naam. UnitName("player") geeft in Forever alleen de voornaam;
-- UnitNameUnmodified geeft voornaam én achternaam terug.
function ns.MyFullName()
	local n, sur
	if UnitNameUnmodified then n, sur = UnitNameUnmodified("player") end
	if not n then n, sur = UnitName("player") end
	if sur and sur ~= "" then return n .. " " .. sur end
	return n
end

function ns.SameName(a, b)
	local function norm(x) return (x or ""):lower():gsub("[%s%-]+", " ") end
	return norm(a) == norm(b)
end

-- Wat jij versleept onthoudt CarefreeBag per karakter. Van voor 1.1.0 was dat
-- één lijst voor het hele account (DB.assign); elk karakter begint met een kopie daarvan.
-- Bekijk je de tassen of bank van een ander karakter, dan wijst viewKey even naar dat
-- karakter: zo gebruiken we dezelfde groepen-indeling zonder iets dubbel te bouwen.
-- WoW geeft de realmnaam soms niet: GetRealmName() = "" (Forever, 2026-11-21: beide
-- karakters kregen een nieuwe sleutel "Naam-", dus groepen van het sjabloon, alles in Other
-- en de eerste-keer-vragen opnieuw). Zonder realm maken we dus nooit een nieuwe sleutel,
-- maar zoeken we je bestaande gegevens (bij meerdere realms: de laatst bekende realm,
-- anders de nieuwste tassen-snapshot).
local function FindOwnEntry(full)
	local pre = full .. "-"
	local best, bestT
	for k, c in pairs(ns.DB.chars) do
		if #k > #pre and k:sub(1, #pre) == pre and not c.legacy then
			if ns.DB.lastRealm and k == pre .. ns.DB.lastRealm then return k end
			local t = c.snap and c.snap.bagsTime or 0
			if not best or t > bestT then best, bestT = k, t end
		end
	end
	return best
end

-- Herstel na die fout: gegevens onder "Naam-" (zonder realm) terug onder de echte sleutel.
-- Bestond die al, dan blijft alles daarvan (jouw groepen); erbij komen alleen wat nog niet
-- bestond (gesleept naar een groep die je echt hebt, verborgen, bewaard) en nieuwere snapshots.
local function RepairEmptyRealm(full, key)
	local badKey = full .. "-"
	local bad = ns.DB.chars[badKey]
	if not bad or bad.legacy or badKey == key then return end
	local good = ns.DB.chars[key]
	if not good then
		ns.DB.chars[key] = bad
	else
		-- wat je tijdens de fout sleepte/bewaarde: erbij, als het nog niet bestond
		local groups = { grey = true, other = true, quest = true, boe = true, keys = true, toBank = true }
		for _, c in ipairs(good.cats or {}) do groups[c.key] = true end
		for k, hidden in pairs(bad.hiddenGroups or {}) do
			if groups[k] and hidden then
				good.hiddenGroups = good.hiddenGroups or {}
				if good.hiddenGroups[k] == nil then good.hiddenGroups[k] = true end
			end
		end
		good.assign = good.assign or {}
		if bad.groupHintSeen then good.groupHintSeen = true end
		for id, k in pairs(bad.assign or {}) do
			if good.assign[id] == nil and groups[k] then good.assign[id] = k end
		end
		for questID, items in pairs(bad.questLinks or {}) do
			good.questLinks = good.questLinks or {}
			local links = good.questLinks
			links[questID] = links[questID] or {}
			for itemID in pairs(items) do links[questID][itemID] = true end
		end
		for _, f in ipairs({ "hidden", "keep", "questKeep", "questSnooze", "questMuted", "questOffered", "stock" }) do
			if bad[f] then
				good[f] = good[f] or {}
				for id, v in pairs(bad[f]) do if good[f][id] == nil then good[f][id] = v end end
			end
		end
	end
	if good and bad.snap then
		good.snap = good.snap or {}
		local b, g = bad.snap, good.snap
		for _, part in ipairs({ { "bagsTime", "bags", "bagsFree", "bagsSlots", "money" }, { "bankTime", "bank", "bankFree", "bankSlots" } }) do
			if b[part[2]] and (b[part[1]] or 0) > (g[part[1]] or 0) then
				for _, f in ipairs(part) do g[f] = b[f] end
			end
		end
		g.name, g.class = g.name or b.name, g.class or b.class
	end
	ns.DB.chars[badKey] = nil
	ns.Note("realm", "settings found under '" .. badKey .. "' moved back to '" .. key .. "'")
end

local warnedNoRealm
-- Sleutel van dit karakter; de tweede waarde zegt of hij zeker is (dan onthouden we hem).
-- Bij ontbrekende realm is een eerder gekozen profiel alleen bruikbaar
-- voor automatische acties als er één ondubbelzinnige volledige naam is.
function ns.UniqueCharacter()
	if ns.viewKey or not ns.CharEntry() then return false end
	if not ns.charKeyUnsure then return true end
	local name = ns.MyFullName()
	if not name or name == "" then return false end
	local prefix, match = name .. "-"
	for key, ch in pairs(ns.DB.chars) do
		if not ch.legacy and #key > #prefix and key:sub(1, #prefix) == prefix then
			if match then return false end
			match = key
		end
	end
	return match ~= nil and match == ns.charKey
end

local function ResolveKey(name)
	-- Forever: twee karakters kunnen dezelfde voornaam hebben (Thrall Frostwolf en
	-- Thrall Stormrage). Daarom de volledige naam als sleutel.
	local full = ns.MyFullName() or name
	local realm = GetRealmName and GetRealmName() or ""
	if realm ~= "" then
		ns.DB.lastRealm = realm
		local key = full .. "-" .. realm
		RepairEmptyRealm(full, key)
		return key, true, full
	end
	local key = FindOwnEntry(full)
	-- Nog geen gegevens (nieuw karakter, of nog nooit een realm gezien): "Naam-" zoals vroeger.
	-- Geeft WoW later de realm wel, dan zet RepairEmptyRealm het onder de echte sleutel.
	if not key then return full .. "-", not ns.DB.lastRealm, full end
	if not warnedNoRealm then
		warnedNoRealm = true
		ns.Note("realm", "WoW gave no realm name; using '" .. key .. "'")
	end
	return key, false, full
end

function ns.CharEntry()
	if ns.viewKey and ns.DB.chars[ns.viewKey] then return ns.DB.chars[ns.viewKey] end
	local key = ns.charKey
	local now = GetTime and GetTime() or 0
	-- zonder realm: om de seconde opnieuw kijken tot WoW hem wel geeft
	if not key or (ns.charKeyUnsure and math.abs(now - (ns.charKeyTime or -10)) >= 1) then
		ns.charKeyTime = now
		local name = UnitName and UnitName("player")
		if not name or name == "" or name == UNKNOWNOBJECT then return nil end
		local sure, full
		key, sure, full = ResolveKey(name)
		ns.charKey, ns.charKeyUnsure = key, not sure
		local realm = key:sub(#full + 1) -- "-Realm"
		-- Tot 1.5.0 was de sleutel alleen de voornaam; die gedeelde gegevens kopiëren we
		-- (zonder de onthouden tassen/bank, want die waren van wie het laatst inlogde).
		local old = ns.DB.chars[name .. realm]
		if full ~= name and old and not ns.DB.chars[key] then
			local function copy(t) local n = {}; for k, v in pairs(t or {}) do n[k] = type(v) == "table" and copy(v) or v end; return n end
			-- Wie het laatst inlogde, heeft de groepen het laatst aangepast: die houdt ze.
			-- De anderen beginnen weer met de groepen van vóór 1.3.0 (de accountlijst).
			local owner = (old.snap and old.snap.name) or old.lastName
			old.lastName = owner
			local ch = copy(old)
			ch.snap, ch.legacy, ch.lastName = nil, nil, nil
			if owner and owner ~= full then
				ch.cats, ch.order, ch.sort, ch.collapsed, ch.hiddenGroups = nil, nil, nil, nil, nil
				ch.folded, ch.quickOrder, ch.keysExpanded = nil, nil, nil
			end
			ns.DB.chars[key] = ch
			old.snap, old.legacy = nil, true -- oude sleutel: niet meer tonen als karakter
		end
	end
	local ch = ns.DB.chars[key]
	if not ch then
		ch = { assign = {} }
		for id, k in pairs(ns.DB.assign or {}) do ch.assign[id] = k end
		ns.DB.chars[key] = ch
	end
	if not ch.hidden then -- verbergen geldt per karakter; begin met de oude lijst
		ch.hidden = {}
		for id in pairs(ns.DB.hidden or {}) do ch.hidden[id] = true end
	end
	ch.seen = ch.seen or {}
	ch.manual = ch.manual or {}
	-- Groepen gelden per karakter (sinds 1.3.0). Elk karakter begint met een kopie
	-- van de oude accountlijst; daarna past elk karakter zijn eigen lijst aan.
	if not ch.cats then
		ch.cats = {}
		for i, c in ipairs(ns.DB.cats or {}) do
			local n = {}
			for k, v in pairs(c) do n[k] = v end
			ch.cats[i] = n
		end
		local function copy(t) local n = {}; for k, v in pairs(t or {}) do n[k] = v end; return n end
		ch.order = ch.order or copy(ns.DB.order)
		ch.sort = ch.sort or copy(ns.DB.sort)
		ch.collapsed = ch.collapsed or copy(ns.DB.collapsed)
	end
	if not ch.toBankDone and not ns.viewKey and not ns.charKeyUnsure and ns.StatsIsCollector then ns.ToBankUpgrade(ch) end
	if not ch.iconsInitialized then
		for _, c in ipairs(ch.cats) do ns.InitCategoryIcon(c) end
		ch.iconsInitialized = true
	end
	if not ns.catsNamed then -- kant-en-klare groepen krijgen hun vaste naam in jouw taal
		ns.catsNamed = true
		for _, c in ipairs(ch.cats) do
			if c.preset and ns.PRESET[c.preset] then c.name = ns.T(ns.PRESET[c.preset].name) else c.preset = nil end
		end
	end
	return ch
end
-- Vaste groep To Bank (issue #32). Johan (de maker) had al een eigen groep "To Bank" (sleutel
-- "tobank"); alleen die zetten we om (Johans keuze: bij andere spelers blijft hun eigen groep staan).
-- De vaste groep heeft sleutel "toBank": met een hoofdletter, dus nooit gelijk aan een eigen groep
-- (NewCatKey maakt alleen kleine letters). Eén keer per karakter, alleen met zekere sleutel.
function ns.ToBankUpgrade(ch)
	ch.toBankDone = true
	if not ns.StatsIsCollector() then return end
	local c, idx
	for i, x in ipairs(ch.cats or {}) do if x.key == "tobank" then c, idx = x, i end end
	if not c then return end
	table.remove(ch.cats, idx)
	local n = 0
	for id, k in pairs(ch.assign or {}) do
		if k == "tobank" then ch.assign[id] = "toBank"; n = n + 1 end
	end
	for i, k in ipairs(ch.order or {}) do if k == "tobank" then ch.order[i] = "toBank" end end
	for i, k in ipairs(ch.quickOrder or {}) do if k == "tobank" then ch.quickOrder[i] = "toBank" end end
	for _, f in ipairs({ "keepGroups", "sort", "collapsed", "folded", "hiddenGroups" }) do
		if ch[f] and ch[f].tobank ~= nil then ch[f].toBank, ch[f].tobank = ch[f].tobank, nil end
	end
	ns.DB.fixedOn.toBank = true
	ns.Note("to bank", "own group '" .. tostring(c.name) .. "' is now the fixed group To Bank (" .. n .. " items"
		.. ((c.mailTo or "") ~= "" and ", mail address dropped" or "") .. ")")
end
-- Items uit To Bank vanzelf naar de bank? Per karakter, standaard ja (ch.bankAutoOff = true = uit).
function ns.BankMode(key)
	if key == "toBank" then
		local ch = ns.CharEntry()
		return ch and ch.bankAsk and "ask" or ch and ch.bankAutoOff and "off" or "auto"
	end
	local c = ns.CatByKey(key)
	return c and c.bankMode or "off"
end

function ns.BankAuto()
	return ns.BankMode("toBank") == "auto"
end
function ns.SetBankAuto(v, ask)
	local ch = ns.CharEntry()
	if not ch then return end
	ch.bankAsk = ask or nil
	ch.bankAutoOff = (not v) or nil
	ns.Log(ask and "to bank: ask before transferring" or ("to bank: move automatically " .. (v and "on" or "off")))
end
-- De instellingen van dit karakter (groepen, volgorde, sortering, ingeklapt).
function ns.CS() return ns.CharEntry() or ns.DB end
-- Stapels van hetzelfde item samen in één vakje tonen ("2x")? Per karakter, standaard ja.
-- ch.stacksApart = true: elke stapel een eigen vakje, ook in het bankpaneel (issue #34).
function ns.StacksTogether()
	local ch = ns.CharEntry()
	return not (ch and ch.stacksApart)
end
function ns.Assign()
	local ch = ns.CharEntry()
	return ch and ch.assign or (ns.DB.assign or {})
end
local NOHIDDEN = {}
function ns.Hidden()
	local ch = ns.CharEntry()
	return ch and ch.hidden or NOHIDDEN
end
-- Bij volle tassen nooit weggooien (per karakter): losse items en hele groepen.
function ns.Kept()
	local ch = ns.CharEntry()
	if not ch then return {} end
	ch.keep = ch.keep or {}
	return ch.keep
end
function ns.KeptGroups()
	local ch = ns.CharEntry()
	if not ch then return {} end
	ch.keepGroups = ch.keepGroups or {}
	return ch.keepGroups
end

-- Hoeveel items heeft dit karakter aan een groep geleerd (door slepen)?
function ns.LearnedCount(key)
	local n = 0
	for _, k in pairs(ns.Assign()) do if k == key then n = n + 1 end end
	return n
end

function ns.CatByKey(key)
	for i, c in ipairs(ns.CS().cats) do
		if c.key == key then return c, i end
	end
end

function ns.NewCatKey(name)
	local base = (name:lower():gsub("[^%w]", "")):sub(1, 12)
	if base == "" then base = "cat" end
	local key, n = base, 1
	while ns.CatByKey(key) or key == "hidden" or (ns.FIXED and ns.FIXED[key]) do
		n = n + 1
		key = base .. n
	end
	return key
end
