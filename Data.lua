-- CarefreeBag: Data.lua
-- Tassen en bank uitlezen (Scan), indeling (SectionOf), onthouden per karakter en de tooltip "waar heb je dit nog meer".
-- Gedeelde namen staan in de addon-tabel `ns` (zie CLAUDE.md).
local ADDON, ns = ...
-- uit eerdere bestanden:
local Assign, CatByKey, CharEntry, CS, FullName, Hidden = ns.Assign, ns.CatByKey, ns.CharEntry, ns.CS, ns.FullName, ns.Hidden
local Log, MyFullName, PRESET, SameName, T = ns.Log, ns.MyFullName, ns.PRESET, ns.SameName, ns.T

---------------------------------------------------------------------------
-- Tassen uitlezen
---------------------------------------------------------------------------

local LAST_BAG = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
-- Retail heeft een aparte reagent-tas (alleen voor crafting reagents). In Classic is die er niet.
local REAGENT_BAG = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
ns.needInfo = false

local function ItemExtra(itemID)
	local ok, name, _, _, _, _, _, _, stack, equipLoc, _, price, classID, subclassID, bind = pcall(C_Item.GetItemInfo, itemID)
	if ok and name then return stack or 1, bind, price or 0, classID, equipLoc, subclassID end
	ns.needInfo = true
	if C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
	return nil, nil, 0, nil, nil, nil
end

local QUEST_CLASS = (Enum and Enum.ItemClass and Enum.ItemClass.Questitem) or 12

local function IsQuestItem(bag, slot, classID)
	if classID == QUEST_CLASS then return true end
	if C_Container.GetContainerItemQuestInfo then
		local ok, q = pcall(C_Container.GetContainerItemQuestInfo, bag, slot)
		if ok and q and (q.isQuestItem or q.questID) then return true end
	end
	return false
end

-- AH-prijs per stuk via Auctionator (als die geïnstalleerd is en een scan heeft).
function ns.AHPrice(link)
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	if not (api and api.GetAuctionPriceByItemLink and link) then return nil end
	local ok, price = pcall(api.GetAuctionPriceByItemLink, "CarefreeBag", link)
	if ok and type(price) == "number" and price > 0 then return price end
	return nil
end

-- Waar komt de prijs vandaan? "none" = geen Auctionator, "noprice" = Auctionator kent het
-- item (nog) niet, "price" = wel een prijs; age = dagen sinds Auctionator het zag (of nil).
function ns.AHInfo(link)
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	if not (api and api.GetAuctionPriceByItemLink) then return "none" end
	if not ns.AHPrice(link) then return "noprice" end
	local age
	if api.GetAuctionAgeByItemLink then
		local ok, a = pcall(api.GetAuctionAgeByItemLink, "CarefreeBag", link)
		if ok and type(a) == "number" then age = a end
	end
	return "price", age
end

local AH_CUT = 0.05

-- Onze regels onder de item-tooltip: wat de stack op het AH oplevert na kosten,
-- en of het AH of de vendor meer geeft.
-- Icoontjes voor het advies, zodat je niet hoeft te lezen waar het heen moet.
local AH_ICON = "|TInterface\\Minimap\\Tracking\\Auctioneer:14:14|t"
local VENDOR_ICON = "|TInterface\\GossipFrame\\VendorGossipIcon:14:14|t"
-- Het woord ernaast in de kleur van het icoon (bruine geldbuidel, gouden AH-hamer).
local AH_COLOR, VENDOR_COLOR = "|cffffcc33", "|cffd9a066"

-- Kan dit niet op het AH? Geeft de reden (voor de log), anders nil. e = tasvak of loot:
-- bound, quest, bindType (1 = bij oppakken, 4 = quest, 7-9 = account/warband). Een BoE die
-- nog niet gebonden is, kan gewoon op het AH.
function ns.NoAH(e)
	if not e then return nil end
	if e.bound then return "bound" end
	if e.quest or e.bindType == 4 then return "quest item" end
	if e.bindType == 1 then return "binds on pickup" end
	if e.bindType == 7 or e.bindType == 8 or e.bindType == 9 then return "account bound" end
	return nil
end

-- Begin van onze tooltipregels, in het blauw: kort "CFB:", met Shift ingedrukt "CarefreeBag:" (#31, Johan 2026-12-16).
-- Geeft ook terug of Shift ingedrukt is (dan de uitgebreide regel).
function ns.TipBrand()
	local full = (IsShiftKeyDown and IsShiftKeyDown()) and true or false
	return "|cff66ccff" .. (full and "CarefreeBag:" or "CFB:") .. "|r ", full
end

local noAdvice = {} -- reden: al in de log dat er daarom geen verkoopregel was

local function AddAHLines(tt, g)
	if not g then return end
	local each = ns.AHPrice(g.link)
	if not each then return end
	local reason = ns.NoAH(g.rep or g)
	if reason then
		-- Eén keer per reden per sessie, alleen in het gewone log: per item vulde dit DB.events (log 11-12).
		if g.itemID and not noAdvice[reason] then
			noAdvice[reason] = true
			Log(("ah: no sell advice on %s items (first: %s)"):format(reason, tostring(g.itemID)))
		end
		return
	end
	local money = function(m) return GetMoneyString and GetMoneyString(math.floor(m), true) or tostring(math.floor(m)) end
	local net = each * g.count * (1 - AH_CUT)
	local vendor = g.value or 0
	tt:AddLine(" ")
	-- Eén regel: "CFB:" in blauw + kort advies + hoeveel meer (AH al na 5% kosten). Met Shift: de hele zin.
	-- Levert het AH (afgerond) niets meer op, dan gewoon: verkoop aan de vendor, zonder bedrag.
	local diff = math.floor(net) - vendor
	local brand, full = ns.TipBrand()
	if diff > 0 then
		-- het bedrag zelf in gewoon wit, zoals WoW geld altijd toont
		local amount = "|r|cffffffff" .. money(diff) .. "|r|cff40ff40"
		local ah = "|r" .. AH_ICON .. " " .. AH_COLOR .. T("AH") .. "|r|cff40ff40"
		tt:AddLine(brand .. "|cff40ff40" .. (full and T("Sell on the %s to earn %s more than at a vendor") or T("Sell on %s to earn %s")):format(ah, amount) .. "|r")
	else
		local vendorWord = "|r" .. VENDOR_ICON .. " " .. VENDOR_COLOR .. T("vendor") .. "|r|cffffd100"
		tt:AddLine(brand .. "|cffffd100" .. (full and T("Sell to a %s for the best price") or T("Sell at %s")):format(vendorWord) .. "|r")
	end
end
-- Auctionator kijkt voor zijn "Auction"-regel alleen naar het soort item (BoE = te veilen),
-- niet of dit exemplaar al soulbound is. In onze tas slaan we zijn AH-regels dan over; op
-- andere plekken en bij andere items blijft Auctionator gewoon zichzelf. Hernoemt Auctionator
-- deze functies, dan doen we niets (en staat de regel er weer).
local AUCTION_TIPS = { "AddAuctionTip", "AddAuctionMeanTip", "AddAuctionAgeTip" }
local hidden = {} -- reden: al in de log (één keer per sessie, niet per item: dat vulde DB.events)
local function HideForTile(tt)
	local owner = tt and tt.GetOwner and tt:GetOwner()
	local g = owner and owner.isCarefreeItem and owner.group
	local reason = g and ns.NoAH(g.rep or g)
	if reason and g.itemID and not hidden[reason] then
		hidden[reason] = true
		Log(("ah: Auctionator price hidden on %s items (first: %s)"):format(reason, tostring(g.itemID)))
	end
	return reason ~= nil
end

local auctionatorHooked
local function HookAuctionatorTips()
	local tips = Auctionator and Auctionator.Tooltip
	if auctionatorHooked or not Auctionator then return end
	auctionatorHooked = true
	for _, name in ipairs(AUCTION_TIPS) do
		local original = tips and tips[name]
		if type(original) == "function" then
			tips[name] = function(tt, ...)
				local ok, hide = pcall(HideForTile, tt)
				if ok and hide then return end
				return original(tt, ...)
			end
		elseif name == "AddAuctionTip" then
			ns.Note("ah", "Auctionator has no AddAuctionTip: its price stays on soulbound items")
		end
	end
end
ns.OnEvent("PLAYER_LOGIN", "auctionator tips", HookAuctionatorTips)

local AddOwnerLines -- vooruit: "waar heb je dit nog meer" (zie Overzicht van je karakters)
local ahHooked
function ns.HookAHTooltip()
	if ahHooked then return end
	ahHooked = true
	local function post(tt)
		if tt ~= GameTooltip or not tt.GetOwner then return end
		local owner = tt:GetOwner()
		if owner and owner.setItem then pcall(ns.SetTooltip, tt, owner) end
		if owner and owner.isCarefreeItem and owner.group then AddAHLines(tt, owner.group) end
		if owner and owner.isCarefreeItem and owner.group and ns.KeptLine then pcall(ns.KeptLine, tt, owner.group.itemID) end
		if owner and owner.isCarefreeItem and owner.group and ns.StockLine then pcall(ns.StockLine, tt, owner.group) end -- "Keep N" (Stock.lua)
		if owner and ns.QuestTooltip then pcall(ns.QuestTooltip, tt, owner) end -- bij welke quest hoort het (QuestItems.lua)
		if AddOwnerLines then pcall(AddOwnerLines, tt) end
	end
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, post)
	elseif GameTooltip.HookScript then
		pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetItem", post)
	end
end -- het AH houdt 5% van de verkoopprijs in (de borg krijg je terug)

local function IsBoE(e)
	return e.bindType == 2 and not e.bound and (e.quality or 0) >= 2
end

-- Keyring (sleutelring): alleen als het spel die heeft en toont.
function ns.KeyringBag()
	local id = KEYRING_CONTAINER or (Enum and Enum.BagIndex and Enum.BagIndex.Keyring)
	if not id then return nil end
	-- Classic Era en TBC hebben een keyring; retail en MoP niet (0 vakjes = geen keyring).
	local okN, n = pcall(C_Container.GetContainerNumSlots, id)
	if not okN or not n or n == 0 then return nil end
	if C_ActionBar and C_ActionBar.ShouldShowKeyring then
		local ok, show = pcall(C_ActionBar.ShouldShowKeyring)
		if ok and not show then return nil end
	end
	return id
end

-- Een GUID volgt het exemplaar ook na ompakken of opnieuw betoveren.
local function BagGUID(bag, slot)
	return C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(bag, slot))
end

local function LinkKey(link)
	if not (issecretvalue and issecretvalue(link)) and link then return link:match("|H(item:[^|]+)") end
end

local function CopyKey(bag, slot, link, id)
	if ItemLocation and C_Item and C_Item.GetItemGUID then
		local ok, guid = pcall(BagGUID, bag, slot)
		if ok and not (issecretvalue and issecretvalue(guid)) and type(guid) == "string" and guid ~= "" then
			return "guid:" .. id .. ":" .. guid
		end
	end
	-- Oudere clients kunnen nog wel verschillende betoveringen onderscheiden.
	return LinkKey(link)
end

ns.EquipmentCopyKey = CopyKey

function ns.AssignedGroup(e)
	local rules = Assign()
	if rules[e.copyKey] then return rules[e.copyKey] end
	-- Een regel op de itemlink blijft gelden als WoW de GUID weer doorgeeft.
	if e.copyKey and rules[LinkKey(e.link)] then return rules[LinkKey(e.link)] end
	-- Als WoW tijdelijk geen GUID geeft, mag een oude verkoopregel niet invallen.
	if e.bag and (not e.stackKnown or e.maxStack == 1) and rules[e.itemID] and
		(not e.copyKey or (e.copyKey:sub(1,5) == "item:" and not rules[e.copyKey])) then
		local prefix = "guid:" .. e.itemID .. ":"
		for key in pairs(rules) do
			if type(key) == "string" and key:sub(1,#prefix) == prefix then return "other" end
		end
	end
	return rules[e.itemID]
end

-- Eén item uit een tasvak, met alles wat de indeling nodig heeft.
local function MakeEntry(bag, slot, info, isKey)
	local stack, bind, price, classID, equipLoc, subclassID = ItemExtra(info.itemID)
	local link = info.hyperlink
	if issecretvalue and issecretvalue(link) then link = nil end
	return {
		bag = bag, slot = slot, info = info, itemID = info.itemID,
		count = info.stackCount or 1, quality = info.quality or 1,
		bound = info.isBound, link = link,
		copyKey = not isKey and stack == 1 and CopyKey(bag, slot, link, info.itemID) or nil,
		name = link and link:match("%[(.-)%]") or tostring(info.itemID),
		maxStack = stack or ((info.stackCount or 1) > 1 and 20 or 1),
		stackKnown = stack ~= nil,
		bindType = bind or 0,
		bindKnown = bind ~= nil,
		price = price or 0,
		quest = IsQuestItem(bag, slot, classID),
		classID = classID, subclassID = subclassID, equipLoc = equipLoc,
		key = isKey,
	}
end

-- Controle vlak voor een uitgestelde actie. Hetzelfde nummer is bij uitrusting niet genoeg.
function ns.CurrentEntry(e)
	local info = C_Container.GetContainerItemInfo(e.bag, e.slot)
	if not info or info.isLocked or info.itemID ~= e.itemID or (issecretvalue and issecretvalue(info.hyperlink)) then return end
	local now = MakeEntry(e.bag, e.slot, info, e.key)
	if now.copyKey == e.copyKey and now.link == e.link and now.count == e.count then return now end
end

function ns.Scan()
	local items, free = {}, {}
	local total = 0
	ns.needInfo = false
	local bags = {}
	for bag = 0, LAST_BAG do bags[#bags + 1] = bag end
	local keyBag = ns.KeyringBag()
	if keyBag then bags[#bags + 1] = keyBag end
	for _, bag in ipairs(bags) do
		local isKey = (bag == keyBag)
		local n = C_Container.GetContainerNumSlots(bag) or 0
		for slot = 1, n do
			if not isKey then total = total + 1 end
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.itemID then
				items[#items + 1] = MakeEntry(bag, slot, info, isKey)
			elseif not isKey then
				free[#free + 1] = { bag = bag, slot = slot, reagent = (bag == REAGENT_BAG) or nil }
			end
		end
	end
	return items, free, total
end

---------------------------------------------------------------------------
-- Overzicht van je karakters: wat zit er in hun tassen en bank?
-- De bank kun je alleen bij de bankier uitlezen; daarna onthouden we wat erin zat.
---------------------------------------------------------------------------

ns.bankOpen = false
local ownerIndex -- [itemID] = { { key, bags, bank }, ... }; nil = opnieuw opbouwen

-- Compacte kopie van een lijst items (zelfde item + gebonden = één regel).
local function Snapshot(items)
	local list, at = {}, {}
	local rules = Assign()
	for _, e in ipairs(items) do
		local copy = rules[e.copyKey] and e.copyKey
		local id = copy or (e.link or e.itemID) .. (e.bound and "b" or "")
		local r = at[id]
		if r then
			-- losse stapels onthouden voor "Show stacks together" uit (bankpaneel, #34)
			r.st = r.st or { r.n }
			r.st[#r.st + 1] = e.count
			r.n = r.n + e.count
		else
			r = { id = e.itemID, n = e.count, l = e.link, q = e.quality, i = e.info and e.info.iconFileID,
				b = e.bound or nil, qu = e.quest or nil, bt = e.bindType, c = e.classID, s = e.subclassID,
				e = e.equipLoc, p = e.price, k = e.key or nil, copy = copy }
			at[id] = r
			list[#list + 1] = r
		end
	end
	return list
end

-- Alle bankvakken: oude bank (vak -1 + banktassen; Forever en Classic) en de
-- nieuwe banktabbladen (retail). We nemen alleen wat echt vakjes heeft.
local function BankBags()
	local ids, seen = {}, {}
	-- Nooit je eigen tassen of de sleutelring meetellen als bank (issue #16: op Forever
	-- is de sleutelring vak 6, net als de eerste "banktas" LAST_BAG + 1; sleutels stonden dan ook bij de bank).
	for bag = 0, LAST_BAG do seen[bag] = true end
	local ring = KEYRING_CONTAINER or (Enum and Enum.BagIndex and Enum.BagIndex.Keyring)
	if ring then seen[ring] = true end
	local function add(id)
		if id and not seen[id] then
			seen[id] = true
			local ok, n = pcall(C_Container.GetContainerNumSlots, id)
			if ok and n and n > 0 then ids[#ids + 1] = id end
		end
	end
	add(BANK_CONTAINER or (Enum and Enum.BagIndex and Enum.BagIndex.Bank) or -1)
	-- Banktassen: liefst de namen uit WoW zelf (BankBag_1..7); anders tellen vanaf de laatste tas,
	-- en één verder als de sleutelring daartussen zit.
	local nBank = NUM_BANKBAGSLOTS or 0
	local shift = (ring and ring > LAST_BAG and ring <= LAST_BAG + nBank) and 1 or 0
	for i = 1, nBank do
		local named = Enum and Enum.BagIndex and Enum.BagIndex["BankBag_" .. i]
		add(named or (LAST_BAG + i + shift))
	end
	if Enum and Enum.BagIndex then
		for i = 1, 12 do add(Enum.BagIndex["CharacterBankTab_" .. i]) end
	end
	return ids
end

ns.BankBags = BankBags -- ook voor slepen naar/van de bank (BagWindow.lua, BankPanel.lua)

local function ScanBags(bags)
	local items = {}
	for _, bag in ipairs(bags) do
		local n = C_Container.GetContainerNumSlots(bag) or 0
		for slot = 1, n do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.itemID then items[#items + 1] = MakeEntry(bag, slot, info) end
		end
	end
	return items
end

local function MySnap()
	if ns.viewKey then return nil end
	local ch = CharEntry()
	if not ch then return nil end
	ch.snap = ch.snap or {}
	ch.snap.name = MyFullName()
	-- Let op: `UnitClass and UnitClass(...)` geeft maar één waarde terug (de klassenaam),
	-- dan bleef de klasse altijd leeg (issue #17). Daarom select(2, ...).
	if UnitClass then
		local okC, class = pcall(function() return select(2, UnitClass("player")) end)
		if okC and class then ch.snap.class = class end
	end
	-- goud van dit karakter, voor het bankpaneel (per karakter en alles samen)
	local okM, m = pcall(GetMoney)
	if okM and type(m) == "number" then ch.snap.money = m end
	return ch.snap
end

function ns.SnapBags()
	local s = MySnap()
	if not s then return end
	-- Alleen tijdens het spelen opslaan; bij uitloggen zijn de tassen al leeg (dat ging mis).
	local items, free, total = ns.Scan()
	if #items == 0 and #free == 0 then return end -- tassen nog niet geladen
	local list = Snapshot(items)
	s.bagsFree, s.bagsSlots = #free, total -- vrije vakjes, voor het bankpaneel
	if not s.bags or #s.bags ~= #list then Log(("snapshot: bags %d items"):format(#list)) end
	s.bags, s.bagsTime = list, time and time() or nil
	ownerIndex = nil
end

function ns.SnapBank()
	if not ns.bankOpen then return end
	local s = MySnap()
	if not s then return end
	local ids = BankBags()
	if #ids == 0 then return end -- bank nog niet geladen
	local raw = ScanBags(ids)
	local list = Snapshot(raw)
	local slots = 0
	for _, id in ipairs(ids) do slots = slots + (C_Container.GetContainerNumSlots(id) or 0) end
	s.bankFree, s.bankSlots = math.max(0, slots - #raw), slots -- vrije vakjes, voor het bankpaneel
	if not s.bank or #s.bank ~= #list then
		Log(("snapshot: bank %d items (containers %s; keyring %s)"):format(#list, table.concat(ids, ","),
			tostring(KEYRING_CONTAINER or (Enum and Enum.BagIndex and Enum.BagIndex.Keyring))))
	end
	s.bank, s.bankTime = list, time and time() or nil
	ownerIndex = nil
end

-- Na veranderingen in je tassen (of bank) even wachten en dan één keer opslaan.
local snapPending = false
function ns.ScheduleSnap()
	if snapPending then return end
	snapPending = true
	C_Timer.After(1, function()
		snapPending = false
		pcall(ns.SnapBags)
		if ns.bankOpen then pcall(ns.SnapBank) end
		if ns.ViewRefresh then pcall(ns.ViewRefresh) end
	end)
end

-- Logging voor #30 (twee regels met dezelfde naam in de tooltip). Verandert niets aan de gegevens.
local function When(t) return (t and date) and date("%d-%m %H:%M", t) or "never" end
local function SnapText(key)
	local ch = ns.DB.chars[key] or {}
	local s = ch.snap or {}
	return ("'%s' (bags %s, bank %s%s%s)"):format(key, When(s.bagsTime), When(s.bankTime),
		ch.legacy and ", legacy" or "", key == ns.charKey and ", current" or "")
end

-- Per paar sleutels één voorbeelditem per sessie: anders duwt elk gedeeld item andere meldingen uit de log.
local sameNoted = {}
local function NoteSameName(id, list)
	local byName = {}
	for _, row in ipairs(list) do
		local first = byName[row.name]
		if first then
			local pair = first.key < row.key and (first.key .. "|" .. row.key) or (row.key .. "|" .. first.key)
			if sameNoted[pair] then return end
			sameNoted[pair] = true
			local function Row(r) return ("%s bags %d bank %d"):format(SnapText(r.key), r.bags, r.bank) end
			ns.Note("owners", ("item %s shows the same name twice: %s; %s"):format(tostring(id), Row(first), Row(row)))
			return
		end
		byName[row.name] = row
	end
end

-- Staat dit karakter vaker in de gegevens (bijv. ook als "Naam-" zonder realm)?
-- Alleen in de log als dat verandert (DB.dupSeen), niet bij elke login.
function ns.NoteOwnEntries()
	if not CharEntry() then return end
	local pre = MyFullName() .. "-"
	local keys = {}
	for key in pairs(ns.DB.chars) do
		if key:sub(1, #pre) == pre then keys[#keys + 1] = key end
	end
	if #keys < 2 then return end
	table.sort(keys)
	local realm = GetRealmName and GetRealmName() or ""
	local sig = table.concat(keys, "|") .. " > " .. tostring(ns.charKey) .. " > " .. realm
	-- per karakter onthouden, anders komt de regel bij elke wissel tussen twee karakters terug
	if type(ns.DB.dupSeen) ~= "table" then ns.DB.dupSeen = {} end
	if ns.DB.dupSeen[ns.charKey] == sig then return end
	ns.DB.dupSeen[ns.charKey] = sig
	local parts = {}
	for i, key in ipairs(keys) do parts[i] = SnapText(key) end
	ns.Note("owners", ("this character is saved %d times (realm from WoW: '%s', last known: '%s'): %s"):format(
		#keys, realm, tostring(ns.DB.lastRealm), table.concat(parts, "; ")))
end
ns.OnEvent("PLAYER_LOGIN", "own entries", function()
	C_Timer.After(10, function() ns.Try("own entries", ns.NoteOwnEntries) end)
end)

-- Oude kopie van een karakter: opgeslagen als "Naam-" (zonder realm, zie Core.lua), terwijl
-- "Naam-Realm" minstens even nieuwe tassen en bank heeft (#30). Alleen niet meer tonen,
-- niets wissen. Heeft de kopie iets nieuwers, dan blijft hij zichtbaar.
local staleNoted = {}
function ns.StaleKey(key)
	if key == ns.charKey or key:sub(-1) ~= "-" then return false end
	local old = ns.DB.chars[key]
	local s = old and old.snap
	if not s then return false end
	for other, ch in pairs(ns.DB.chars) do
		local o = ch.snap
		if o and not ch.legacy and #other > #key and other:sub(1, #key) == key
			and (o.bagsTime or 0) >= (s.bagsTime or 0) and (o.bankTime or 0) >= (s.bankTime or 0) then
			if not staleNoted[key] then
				staleNoted[key] = true
				ns.Note("owners", ("old copy not shown: '%s' (newer: '%s')"):format(key, other))
			end
			return true
		end
	end
	return false
end

-- Waar heb je dit item nog meer? Voor de tooltip.
local function BuildOwnerIndex()
	ownerIndex = {}
	for key, ch in pairs(ns.DB.chars or {}) do
		local s = ch.snap
		if s and not ns.StaleKey(key) then
			for _, part in ipairs({ "bags", "bank" }) do
				for _, r in ipairs(s[part] or {}) do
					local list = ownerIndex[r.id]
					if not list then list = {}; ownerIndex[r.id] = list end
					local row
					for _, x in ipairs(list) do if x.key == key then row = x end end
					if not row then row = { key = key, name = s.name or key, bags = 0, bank = 0 }; list[#list + 1] = row end
					row[part] = row[part] + r.n
				end
			end
		end
	end
end

-- Eén regel "waar heb je het nog meer" (#30: kort). Je eigen tassen zie je al, dus van jezelf alleen de bank.
local function OwnerText(row)
	if row.key == ns.charKey then
		return row.bank > 0 and T("+%d in bank"):format(row.bank) or nil
	elseif row.bags > 0 and row.bank > 0 then
		return T("+%d on %s (%d in bank)"):format(row.bags + row.bank, row.name, row.bank)
	elseif row.bank > 0 then
		return T("+%d on %s (bank)"):format(row.bank, row.name)
	elseif row.bags > 0 then
		return T("+%d on %s"):format(row.bags, row.name)
	end
end

-- Kort, voor het lijstje bij het AH (AuctionList.lua): je eigen bank, anders het karakter dat er het meeste van heeft.
function ns.ElsewhereText(id)
	if not ownerIndex then BuildOwnerIndex() end
	local best, most = nil, 0
	for _, row in ipairs(ownerIndex[id] or {}) do
		local n = row.key == ns.charKey and (row.bank > 0 and math.huge or 0) or row.bags + row.bank
		if n > most then best, most = row, n end
	end
	return best and OwnerText(best)
end

AddOwnerLines = function(tt)
	local id
	if tt.GetItem then
		local _, link = tt:GetItem()
		id = link and tonumber(link:match("item:(%d+)"))
	end
	if not id then return end
	if not ownerIndex then BuildOwnerIndex() end
	local list = ownerIndex[id]
	if not list or #list == 0 then return end
	-- alleen tonen als het ergens anders ligt dan in je eigen tassen
	local other = false
	for _, row in ipairs(list) do
		if row.key ~= ns.charKey or row.bank > 0 then other = true end
	end
	if not other then return end
	NoteSameName(id, list)
	table.sort(list, function(a, b) return (a.key == ns.charKey) and b.key ~= ns.charKey or ((a.key == ns.charKey) == (b.key == ns.charKey) and a.name < b.name) end)
	-- Subtiel (#30): korte grijze regels.
	local shown = 0
	for _, row in ipairs(list) do
		local text = OwnerText(row)
		if text then
			tt:AddLine(text, 0.6, 0.6, 0.6)
			shown = shown + 1
			if shown >= 8 then break end
		end
	end
	tt:Show()
end

function ns.On(k) return not (ns.DB.fixedOn and ns.DB.fixedOn[k] == false) end

function ns.OriginalSection(e)
	if Hidden()[e.itemID] then return "hidden" end
	-- Sleutels uit de keyring: groep Keys uit = niet in het venster (ze blijven gewoon in de keyring).
	if e.key then return "keys" end
	local key = ns.AssignedGroup(e)
	if key == "grey" and ns.On("grey") then return "grey" end    -- zelf naar Auto Sell gesleept
	if key == "other" then return "other" end                 -- zelf naar Overig gesleept: nooit automatisch
	if key == "quest" and ns.On("quest") then return "quest" end -- zelf naar Quest gesleept
	if key == "boe" and ns.On("boe") then return "boe" end       -- zelf naar BoE gesleept
	if key == "toBank" and ns.On("toBank") then return "toBank" end -- zelf naar To Bank gesleept (#32)
	if key and CatByKey(key) then return key end
	if ns.On("quest") and ns.DB.questAuto and e.quest then return "quest" end
	if ns.On("grey") and ns.DB.greyAuto and e.quality == 0 then return "grey" end
	if ns.On("boe") and IsBoE(e) then return "boe" end
	local best, bestKey
	for _, c in ipairs(CS().cats) do
		local p = c.preset and PRESET[c.preset]
		if p and (not best or p.rank < best.rank) and p.match(e) then best, bestKey = p, c.key end
	end
	if bestKey then return bestKey end
	return "other"
end

function ns.SectionOf(e)
	local original = ns.OriginalSection(e)
	return ns.MaterialSection(e, original) or original
end

-- Waar moet een item heen bij de mailbox? (nil = nergens)
function ns.MailTarget(e)
	if Hidden()[e.itemID] or e.bound or e.key then return nil end
	local original = ns.OriginalSection(e)
	local proposed, mailAllowed = ns.MaterialSection(e, original)
	if proposed and not mailAllowed then return nil end
	local sec = proposed or original
	local name
	if sec == "boe" then
		name = ns.DB.boeMail
	else
		local c = CatByKey(sec)
		name = c and c.mailTo
	end
	if not name or name == "" then return nil end
	if SameName(name, MyFullName()) then return nil end -- nooit naar jezelf
	return FullName(name), sec
end

---------------------------------------------------------------------------
-- Events: tassen en goud van dit karakter onthouden (voor het bankpaneel en de tooltip)
---------------------------------------------------------------------------

ns.OnEvent("BAG_UPDATE_DELAYED", "snapshot", function() ns.ScheduleSnap() end)
ns.OnEvent("PLAYER_MONEY", "snapshot", function() ns.ScheduleSnap() end)
-- Meteen na versturen onthouden (anders mist het bankpaneel het als je vlak daarna van karakter wisselt).
ns.OnEvent("MAIL_SEND_SUCCESS", "snapshot", function()
	C_Timer.After(0.5, function() ns.Try("snapshot", ns.SnapBags) end)
end)
