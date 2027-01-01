-- CarefreeBag: Mail.lua
-- Post naar je alts bij de mailbox (per groep, handmatig, bijvoegen of verzenden).
-- Gedeelde namen staan in de addon-tabel `ns` (zie CLAUDE.md).
local ADDON, ns = ...
-- uit eerdere bestanden:
local CatByKey, Log, MailTarget, MakeButton, NewWindow, Print = ns.CatByKey, ns.Log, ns.MailTarget, ns.MakeButton, ns.NewWindow, ns.Print
local Scan, SectionList, T = ns.Scan, ns.SectionList, ns.T

---------------------------------------------------------------------------
-- Post naar je alts
---------------------------------------------------------------------------

ns.mail = { busy = false }

function ns.MailRecipient(key)
	if key == "boe" then return ns.DB.boeMail or "" end
	local c = CatByKey(key)
	return c and c.mailTo or ""
end

function ns.MailMode(key)
	if ns.MailRecipient(key) == "" then return "manual" end
	local c = CatByKey(key)
	local mode, old
	if key == "boe" then mode, old = ns.DB.boeMailMode, ns.DB.boeMailAuto
	elseif c then mode, old = c.mailMode, c.mailAuto end
	if mode then return mode end
	return old and "send" or "manual"
end

function ns.MailModeLabel(key, mode)
	mode = mode or ns.MailMode(key)
	if mode == "send" then return T("Auto send") end
	if mode == "attach" then return T("Auto attach") end
	return T("Manual")
end

function ns.SetMailMode(key, mode, onlyMaterials)
	if mode ~= "send" and mode ~= "attach" then mode = "manual" end
	if ns.MailRecipient(key) == "" then mode = "manual" end
	Log("mail: " .. tostring(key) .. " mode " .. mode)
	if key == "boe" then ns.DB.boeMailMode, ns.DB.boeMailAuto = mode, nil
	else
		local c = CatByKey(key)
		if c then c.mailMode, c.mailAuto = mode, nil end
		-- Een beroep toevoegen aan een bestaande groep neemt geen toestemming
		-- over. De speler kan daarna wel bewust post voor de hele groep aanzetten.
		if c and c.professions and not onlyMaterials then
			for id in pairs(c.professions) do c.professions[id] = mode ~= "manual" and "mail" or true end
		end
	end
end

function ns.SetMailRecipient(key, to)
	to = (to or ""):match("^%s*(.-)%s*$")
	if ns.MailRecipient(key) == to then return end
	if key == "boe" then ns.DB.boeMail = to
	else
		local c = CatByKey(key)
		if not c then return end
		c.mailTo = to ~= "" and to or nil
	end
	-- Een nieuw adres krijgt nooit automatisch de toestemming van het vorige.
	ns.SetMailMode(key, "manual")
	ns.Refresh()
	ns.RefreshConfig()
end

-- Eén momentopname per bezoek. Geen nieuwe items bijpakken tijdens het versturen.
local function BuildMailPlan()
	local groups, queue = {}, {}
	for _, e in ipairs(Scan()) do
		local to, key = MailTarget(e)
		local mode = to and ns.MailMode(key)
		if (mode == "send" or mode == "attach") and not ns.SetProtected(e, "AutoMail") then
			local p = groups[key] or { key = key, to = to, mode = mode, items = {}, pos = 1 }
			groups[key] = p
			p.items[#p.items + 1] = e
		end
	end
	local sections = SectionList()
	for _, mode in ipairs({ "send", "attach" }) do
		for _, sec in ipairs(sections) do
			local p = groups[sec.key]
			if p and p.mode == mode then
				p.cat = sec.title
				queue[#queue + 1] = p
			end
		end
	end
	return queue
end

local function Text(box) return box and box:GetText() or "" end
local function DraftMatches(c)
	if not GetSendMailItem or not SendMailNameEditBox or (CursorHasItem and CursorHasItem())
		or (GetCursorInfo and GetCursorInfo()) then return false end
	if Text(SendMailNameEditBox) ~= (c and c.to or "") or Text(SendMailBodyEditBox) ~= ""
		or (SendMailSubjectEditBox and Text(SendMailSubjectEditBox) ~= (c and c.subject or "")) then return false end
	if SendMailCODButton and SendMailCODButton:GetChecked() then return false end
	if SendMailMoney and MoneyInputFrame_GetCopper and MoneyInputFrame_GetCopper(SendMailMoney) ~= 0 then return false end
	for i = 1, ATTACHMENTS_MAX_SEND or 12 do
		local name, id, _, count = GetSendMailItem(i)
		local it = c and c.items[i]
		if it then
			if not name or id ~= it.itemID or count ~= it.count then return false end
			if GetSendMailItemLink and it.link and GetSendMailItemLink(i) ~= it.link then return false end
		elseif name then return false end
	end
	return true
end

local function Allowed(p)
	return ns.mailOpen and MailFrame and MailFrame:IsShown() and ns.DB.enabled and ns.UniqueCharacter() and ns.MailMode(p.key) == p.mode
		and ns.FullName(ns.MailRecipient(p.key)) == p.to and not ns.SameName(p.to, ns.MyFullName())
end

function ns.MailStop(msg)
	ns.mail.busy, ns.mail.current, ns.mail.waiting, ns.mail.queue = false, nil, nil, nil
	if msg then Print(msg); Log("mail: " .. msg) end
	ns.UpdateMailPanel()
end

local function SendCurrent()
	local c = ns.mail.current
	if not c or ns.mail.waiting or c.mode ~= "send" then return end
	if not Allowed(c) or not SendMailFrame:IsShown() or not DraftMatches(c) then
		ns.MailStop(T("stopped.")); return
	end
	for _, it in ipairs(c.items) do
		local to, key = MailTarget(it)
		if to ~= c.to or key ~= c.key then ns.MailStop(T("stopped.")); return end
	end
	ns.mail.waiting = true
	Log("mail: sending " .. c.key .. " (" .. #c.items .. ")")
	SendMail(c.to, c.subject, "")
end

local function PackNext()
	local queue = ns.mail.queue
	local p = queue and queue[1]
	if not p then return end
	if not Allowed(p) or not DraftMatches() then ns.MailStop(); return end
	if MailFrameTab_OnClick then pcall(MailFrameTab_OnClick, nil, 2) end
	if not SendMailFrame or not SendMailFrame:IsShown() then ns.MailStop(); return end
	if not DraftMatches() then ns.MailStop(); return end
	local c = { key = p.key, cat = p.cat, mode = p.mode, to = p.to, items = {} }
	ns.mail.busy = true
	while p.pos <= #p.items and #c.items < (ATTACHMENTS_MAX_SEND or 12) do
		local it = p.items[p.pos]
		local info = C_Container.GetContainerItemInfo(it.bag, it.slot)
		local to, key = MailTarget(it)
		if not info or info.itemID ~= it.itemID or info.stackCount ~= it.count or info.isLocked or info.isBound
			or ns.SetProtected(it, "AutoMail") or to ~= p.to or key ~= p.key or (it.link and it.link ~= info.hyperlink) then
			ns.MailStop(T("stopped.")); return
		end
		C_Container.PickupContainerItem(it.bag, it.slot)
		ClickSendMailItemButton()
		ClearCursor()
		c.items[#c.items + 1] = it
		p.pos = p.pos + 1
	end
	if p.pos > #p.items then table.remove(queue, 1) end
	SendMailNameEditBox:SetText(c.to)
	if c.mode == "send" then
		c.subject = "CarefreeBag: " .. #c.items .. " item(s)"
		if SendMailSubjectEditBox then SendMailSubjectEditBox:SetText(c.subject) end
	end
	ns.mail.current = c
	if c.mode == "attach" then
		Log("mail: prepared " .. c.key .. " (" .. #c.items .. ")")
		ns.mail.busy = false
		ns.MailSubjectUpdate()
	elseif not ns.mail.step then
		C_Timer.After(0.4, function()
			if ns.mail.current == c and not ns.mail.step then SendCurrent() end
		end)
	end
	ns.UpdateMailPanel()
end

--------------------
-- Verslag na het versturen: de mailbox gaat dicht, het paneel blijft nog
-- 5 seconden staan met wat er verstuurd is. De knop telt af en sluit het ook.
---------------------------------------------------------------------------

local REPORT_SECONDS = 5

-- Na elke gelukte mail: onthouden wat er naar wie ging (dit mailboxbezoek).
function ns.MailSent(c)
	if not c then return end
	if ns.StatsCount then ns.StatsCount("cm") end -- gebruiksstatistieken (Stats.lua)
	ns.mail.report = ns.mail.report or {}
	local r
	for _, x in ipairs(ns.mail.report) do if x.cat == c.cat and x.to == c.to then r = x end end
	if not r then
		r = { cat = c.cat or "?", to = c.to, items = {} }
		table.insert(ns.mail.report, r)
	end
	for _, it in ipairs(c.items or {}) do r.items[#r.items + 1] = it end
end

-- Paneel weer aan de mailbox vastmaken (voor het volgende bezoek).
local function Reattach()
	local p = ns.mailPanel
	if not p or not MailFrame then return end
	p:SetParent(MailFrame)
	p:ClearAllPoints()
	p:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 4, 0)
end

function ns.MailReportClose()
	local p = ns.mailPanel
	if not p or not p.reporting then return end
	p.reporting, p.reportToken = false, nil
	ns.mail.report = nil
	-- Ook als de mailbox open bleef (post in de inbox): er valt niets meer te versturen, dus weg.
	p.boxOpen = nil
	p:Hide()
	Reattach()
end

-- Is er post met iets erin (items of goud) om op te halen? Lege brieven tellen niet.
local function InboxHasLoot()
	if not GetInboxNumItems then return false end
	local okN, n = pcall(GetInboxNumItems)
	n = okN and tonumber(n) or 0
	for i = 1, n do
		local okH, _, _, _, _, money, _, _, hasItem = pcall(GetInboxHeaderInfo, i)
		if not okH then return n > 0 end -- onbekend: voorzichtig, mailbox open laten
		if (money or 0) > 0 or (hasItem and hasItem ~= 0) then return true end
	end
	return false
end

local function ReportTick(token, left)
	local p = ns.mailPanel
	if not p or p.reportToken ~= token then return end -- al gesloten of opnieuw begonnen
	if left <= 0 then ns.MailReportClose(); return end
	p.send:SetText(T("Close (%d)"):format(left))
	C_Timer.After(1, function() ReportTick(token, left - 1) end)
end

-- Alles is verstuurd: verslag tonen, mailbox dicht, aftellen.
function ns.MailFinish()
	local p = ns.mailPanel
	local report = ns.mail.report
	if not p or not report or #report == 0 then return end
	local lines = { "|cff33ff99" .. T("Sent:") .. "|r", " " }
	local shown, more = 0, 0
	for _, r in ipairs(report) do
		lines[#lines + 1] = "|cffffd100" .. r.cat .. "|r > |cff66ccff" .. r.to .. "|r"
		for _, it in ipairs(r.items) do
			if shown < 10 then
				lines[#lines + 1] = "  " .. (it.name or "?") .. ((it.count or 1) > 1 and (" x" .. it.count) or "")
				shown = shown + 1
			else
				more = more + 1
			end
		end
	end
	if more > 0 then lines[#lines + 1] = "  |cff888888+" .. more .. " " .. T("more") .. "|r" end
	-- Post met items of goud in je inbox (bijv. van het AH)? Dan blijft de mailbox open om die op te halen.
	local closeBox = not InboxHasLoot()
	if closeBox then
		-- Los van de mailbox, op dezelfde plek op het scherm, zodat het blijft staan.
		-- GetLeft/GetTop zijn in de schaal van het paneel: omrekenen naar die van UIParent.
		local x, y = p:GetLeft(), p:GetTop()
		local k = 1
		local s1, s2 = p:GetEffectiveScale(), UIParent:GetEffectiveScale()
		if s1 and s2 and s2 > 0 then k = s1 / s2 end
		p:SetParent(UIParent)
		p:ClearAllPoints()
		if x and y then p:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x * k, y * k)
		else p:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
	end
	p.boxOpen = not closeBox
	p.reporting = true
	p.reportToken = {}
	p.text:SetText(table.concat(lines, "\n"))
	p.send:SetEnabled(true)
	p:SetHeight(math.max(120, p.text:GetStringHeight() + 80))
	p:Show()
	if closeBox then
		Log("mail: report shown, mailbox closed")
		-- Het venster sluiten (dat beëindigt ook het gesprek met de mailbox); lukt dat niet, dan CloseMail.
		if HideUIPanel and MailFrame then pcall(HideUIPanel, MailFrame) end
		if MailFrame and MailFrame:IsShown() and CloseMail then pcall(CloseMail) end
	else
		-- Post om op te halen: mailbox blijft open, en meteen naar de inbox (niet op "Send Mail" blijven staan).
		Log("mail: report shown, mailbox stays open on the inbox (mail to pick up)")
		if MailFrameTab_OnClick then pcall(MailFrameTab_OnClick, nil, 1) end
	end
	ReportTick(p.reportToken, REPORT_SECONDS)
end

local function MailButtonClick()
	if ns.mailPanel.reporting then ns.MailReportClose(); return end
	if not ns.mail.step then ns.MailStop(T("stopped.")); return end
	if ns.mail.current then SendCurrent() else PackNext() end
	ns.UpdateMailPanel()
end

-- Rechtsklik op een item bij de mailbox (tabblad Versturen): WoW voegt één stapel toe.
-- CarefreeBag toont alle stapels van een item als één vakje, dus voegen wij de rest erbij
-- (zolang er vakjes in de mail vrij zijn). Bijv. 60 cloth = 3 x 20 in de mail.
local function FreeAttachments()
	local max, used = ATTACHMENTS_MAX_SEND or 12, 0
	if not GetSendMailItem then return max end
	for i = 1, max do
		local ok, name = pcall(GetSendMailItem, i)
		if ok and name then used = used + 1 end
	end
	return max - used
end

-- Is het tabblad Versturen echt te zien? SendMailFrame:IsShown() blijft waar als de mailbox dicht
-- gaat met dat tabblad voor; dan kwam een stapel bij de bank in een onzichtbare mail en bleef
-- hij op slot, ook na /reload (Johan, 2026-12-15). Daarom ook MailFrame zelf.
local function SendTabOpen()
	return (MailFrame and MailFrame:IsShown() and SendMailFrame and SendMailFrame:IsShown()) or false
end

local lastSkip -- laatste item waarvoor "mailbox is closed" gelogd is (geen spam)

function ns.MailAttachRest(g, bag, slot)
	if ns.mail.busy then return end
	if (IsShiftKeyDown and IsShiftKeyDown()) or (IsControlKeyDown and IsControlKeyDown()) or (IsAltKeyDown and IsAltKeyDown()) then return end
	if not g or not g.slots or #g.slots < 2 then return end
	if not SendTabOpen() then
		-- Precies het geval dat vroeger een stapel vastzette: loggen, dan is te zien dat dit het voorkomt.
		if SendMailFrame and SendMailFrame:IsShown() and lastSkip ~= g.itemID then
			lastSkip = g.itemID
			Log("mail: right-click on " .. tostring(g.itemID) .. " not added, mailbox is closed" .. (ns.bankOpen and " (bank open)" or ""))
		end
		return
	end
	local rest = {}
	for _, e in ipairs(g.slots) do
		if not (e.bag == bag and e.slot == slot) then rest[#rest + 1] = { bag = e.bag, slot = e.slot, itemID = e.itemID } end
	end
	-- Even wachten tot WoW zijn eigen stapel heeft toegevoegd.
	C_Timer.After(0.2, function()
		if not SendTabOpen() or CursorHasItem() then return end
		local n = 0
		for _, it in ipairs(rest) do
			if FreeAttachments() <= 0 then break end
			local info = C_Container.GetContainerItemInfo(it.bag, it.slot)
			if info and info.itemID == it.itemID and not info.isLocked and not ns.SetProtected(it, "AutoMail") then
				C_Container.PickupContainerItem(it.bag, it.slot)
				ClickSendMailItemButton()
				if CursorHasItem() then ClearCursor() end
				n = n + 1
			end
		end
		if n > 0 then Log("mail: right-click added " .. n .. " more stack(s) of " .. tostring(rest[1] and rest[1].itemID)) end
	end)
end

-- Rechtsklik op een item terwijl je met een speler handelt: zelfde als bij de mail, alle
-- stapels van dit vakje erbij. Het trade-venster heeft 6 vakjes (het 7e wordt niet geruild).
-- Minder geven = de stapel splitsen (dan heeft elke stapel een eigen vakje).
local function FreeTradeSlots()
	local free = {}
	for i = 1, (MAX_TRADABLE_ITEMS or 6) do
		local ok, name = pcall(GetTradePlayerItemInfo, i)
		if ok and (not name or name == "") then free[#free + 1] = i end
	end
	return free
end

local function InTrade(itemID)
	if not GetTradePlayerItemLink then return false end
	for i = 1, (MAX_TRADABLE_ITEMS or 6) do
		local ok, link = pcall(GetTradePlayerItemLink, i)
		if ok and link and tonumber(link:match("item:(%d+)")) == itemID then return true end
	end
	return false
end

function ns.TradeAddRest(g, bag, slot)
	if not (TradeFrame and TradeFrame:IsShown() and ClickTradeButton and GetTradePlayerItemInfo) then return end
	if (IsShiftKeyDown and IsShiftKeyDown()) or (IsControlKeyDown and IsControlKeyDown()) or (IsAltKeyDown and IsAltKeyDown()) then return end
	if not g or not g.slots or #g.slots < 2 then return end
	local rest = {}
	for _, e in ipairs(g.slots) do
		if not (e.bag == bag and e.slot == slot) then rest[#rest + 1] = { bag = e.bag, slot = e.slot, itemID = e.itemID } end
	end
	local id = rest[1] and rest[1].itemID
	local pad = ns.PadState and ns.PadState() and " (gamepad on)" or ""
	-- Even wachten tot WoW zijn eigen stapel heeft toegevoegd.
	C_Timer.After(0.2, function()
		if not TradeFrame:IsShown() or CursorHasItem() then
			Log("trade: rest of " .. tostring(id) .. " not added: " .. (CursorHasItem() and "item on cursor" or "trade closed") .. pad)
			return
		end
		-- Zette WoW de eerste niet in het venster (soulbound, vol), dan wij de rest ook niet.
		local first = C_Container.GetContainerItemInfo(bag, slot)
		if not ((first and first.itemID == id and first.isLocked) or InTrade(id)) then
			Log("trade: right-click on " .. tostring(id) .. ": WoW did not add it, rest not added" .. pad)
			return
		end
		local free, n, left = FreeTradeSlots(), 0, 0
		-- Stapel op slot maar nog niet zichtbaar in het venster (lag): het eerste vrije vakje is van WoW.
		if not InTrade(id) then table.remove(free, 1) end
		for _, it in ipairs(rest) do
			local info = C_Container.GetContainerItemInfo(it.bag, it.slot)
			if info and info.itemID == it.itemID and not info.isLocked and not ns.SetProtected(it, "AutoTrade") then
				if n >= #free then
					left = left + 1
				else
					C_Container.PickupContainerItem(it.bag, it.slot)
					ClickTradeButton(free[n + 1])
					if CursorHasItem() then
						ClearCursor()
						Log("trade: WoW refused a stack from " .. it.bag .. ":" .. it.slot)
					else
						n = n + 1
					end
				end
			end
		end
		if n > 0 and ns.StatsCount then ns.StatsCount("tr") end
		Log("trade: right-click added " .. n .. " more stack(s) of " .. tostring(id)
			.. (left > 0 and (", " .. left .. " did not fit") or "") .. pad)
	end)
end

function ns.UpdateMailPanel()
	local p = ns.mailPanel
	if not p or p.reporting then return end
	if not ns.mail.busy then p:Hide(); return end
	local c = ns.mail.current
	p.text:SetText(c and T("Busy: mail to %s..."):format(c.to) or T("Busy..."))
	p.send:SetText(ns.mail.step and (c and T("Send this mail") or T("Pack next mail")) or (STOP or T("Cancel")))
	p.send:SetEnabled(not ns.mail.step or not ns.mail.waiting)
	p:SetHeight(math.max(120, p.text:GetStringHeight() + 80))
	p:Show()
end

function ns.BuildMailPanel()
	if not MailFrame then return end
	ns.mailPanel = NewWindow("CarefreeBagMailPanel", T("CarefreeBag mail"), 260, 160)
	ns.mailPanel:SetParent(MailFrame)
	ns.mailPanel:ClearAllPoints()
	ns.mailPanel:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 4, 0)
	ns.mailPanel:SetMovable(false)
	ns.mailPanel.text = ns.mailPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	ns.mailPanel.text:SetPoint("TOPLEFT", ns.mailPanel, "TOPLEFT", ns.PAD, -30)
	ns.mailPanel.text:SetWidth(260 - 2 * ns.PAD)
	ns.mailPanel.text:SetJustifyH("LEFT")
	ns.mailPanel.send = MakeButton(ns.mailPanel, T("Yes, send"), 110)
	ns.mailPanel.send:SetPoint("BOTTOMLEFT", ns.mailPanel, "BOTTOMLEFT", ns.PAD, 16)
	ns.mailPanel.send:SetScript("OnClick", MailButtonClick)
	ns.mailPanel:Hide()
	-- Kruisje tijdens het verslag: netjes afsluiten en weer aan de mailbox vastmaken.
	ns.mailPanel:HookScript("OnHide", function(self)
		if self.reporting then ns.MailReportClose()
		elseif ns.mail.busy then ns.MailStop() end
	end)
end

---------------------------------------------------------------------------
-- Onderwerp vanzelf invullen (issue #20) als je zelf iets in een mail stopt:
-- één soort item = de itemnaam, verschillende items = "Multiple items",
-- geld = het bedrag (met items: "Linen Cloth + 12 Gold"). Rembours telt niet als geld.
-- Heb je zelf iets getypt, dan blijft dat staan (tot de mail weg is).
---------------------------------------------------------------------------

local lastSubject -- wat wij het laatst invulden

local function SendMoney()
	if not (SendMailMoney and MoneyInputFrame_GetCopper) then return 0 end
	if SendMailCODButton and SendMailCODButton.GetChecked and SendMailCODButton:GetChecked() then return 0 end
	local ok, c = pcall(MoneyInputFrame_GetCopper, SendMailMoney)
	return ok and tonumber(c) or 0
end

local function CoinText(copper)
	if GetCoinText then
		local ok, s = pcall(GetCoinText, copper, " ")
		if ok and s and s ~= "" then return s end
	end
	local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local parts = {}
	if g > 0 then parts[#parts + 1] = g .. "g" end
	if s > 0 then parts[#parts + 1] = s .. "s" end
	if c > 0 or #parts == 0 then parts[#parts + 1] = c .. "c" end
	return table.concat(parts, " ")
end

function ns.MailSubjectUpdate()
	local box = SendMailSubjectEditBox
	if not box or not GetSendMailItem or not ns.DB.enabled or ns.DB.mailSubject == false or ns.mail.busy then return end
	-- Per itemnaam het totaal (stapels van hetzelfde item opgeteld), in de volgorde van de mail.
	local names, order = {}, {}
	for i = 1, ATTACHMENTS_MAX_SEND or 12 do
		local ok, name, _, _, n = pcall(GetSendMailItem, i)
		if ok and name then
			if not names[name] then names[name] = 0; order[#order + 1] = name end
			names[name] = names[name] + (tonumber(n) or 1)
		end
	end
	local now = box:GetText() or ""
	-- Alleen overschrijven wat wij (of WoW zelf, met een itemnaam) erin zetten; jouw eigen tekst blijft.
	if now ~= "" and now ~= lastSubject and not names[now] then return end
	-- Geld eerst, dan de items met aantal ("12 Gold + Linen Cloth x20, Copper Ore x10").
	-- Meer dan 3 soorten, of past het niet (max. 64 tekens): "Multiple items".
	local parts = {}
	local money = SendMoney()
	if money > 0 then parts[1] = CoinText(money) end
	if #order > 0 then
		local list = {}
		for _, name in ipairs(order) do list[#list + 1] = name .. (names[name] > 1 and (" x" .. names[name]) or "") end
		local items = table.concat(list, ", ")
		local full = parts[1] and (parts[1] .. " + " .. items) or items
		local letters = select(2, full:gsub("[^\128-\191]", "")) -- letters, niet bytes (UTF-8)
		if #order > 3 or letters > 64 then items = T("Multiple items") end
		parts[#parts + 1] = items
	end
	local subject = table.concat(parts, " + ")
	if subject ~= now then box:SetText(subject) end
	lastSubject = box:GetText() or subject -- WoW kapt lange onderwerpen af: onthoud wat er echt staat
end

-- Na Blizzards eigen bijwerken van het venster (dat zet soms zelf een itemnaam neer).
local function SubjectSoon() C_Timer.After(0, ns.MailSubjectUpdate) end

local subjectHooked = false
local function HookSubject()
	if subjectHooked then return end
	subjectHooked = true
	for _, n in ipairs({ "SendMailMoneyGold", "SendMailMoneySilver", "SendMailMoneyCopper", "SendMailCODButton", "SendMailSendMoneyButton" }) do
		local f = _G[n]
		if f and f.HookScript then
			pcall(f.HookScript, f, (n:find("Button$") and "OnClick" or "OnTextChanged"), SubjectSoon)
		end
	end
end

ns.OnEvent("MAIL_SEND_INFO_UPDATE", "mail", SubjectSoon)

---------------------------------------------------------------------------
-- Events: mailbox
---------------------------------------------------------------------------

ns.OnEvent("MAIL_SHOW", "mail", function()
	ns.mailOpen = true -- geen stapels samenvoegen zolang de mailbox open is (Chores.lua)
	ns.mail.step = false -- nieuw bezoek: eerst weer automatisch proberen
	ns.MailStop()
	ns.MailReportClose()  -- oud verslag nog in beeld: weg, paneel weer aan de mailbox
	ns.mail.report = nil
	if not ns.DB.enabled then return end
	HookSubject()
	if not ns.mailPanel then ns.Try("mail", ns.BuildMailPanel) end
	if not ns.mailPanel then return end
	local visit = {}
	ns.mail.visit = visit
	C_Timer.After(0.5, function()
		if ns.mail.visit ~= visit or not ns.mailOpen or not ns.DB.enabled or ns.viewKey then return end
		if not ns.UniqueCharacter() then Log("mail: ambiguous character, skipped"); return end
		ns.mail.queue = BuildMailPlan()
		Log("mail: " .. #ns.mail.queue .. " groups queued")
		PackNext()
	end)
end)

ns.OnEvent("MAIL_CLOSED", "mail", function()
	if ns.splitPending then ns.Log("split: MAIL_CLOSED from WoW") end -- hoe laat komt hij (Chores.lua)
	ns.mailOpen = false
	ns.mail.visit = nil
	ns.MailStop(ns.mail.busy and T("mailbox closed, stopped.") or nil)
	-- Tijdens het verslag blijft het paneel staan (het telt zelf af).
	if ns.mailPanel and not ns.mailPanel.reporting then ns.mailPanel:Hide() end
end)

ns.OnEvent("MAIL_SEND_SUCCESS", "mail", function()
	lastSubject = nil -- mail is weg: de volgende begint weer leeg
	local c = ns.mail.current
	if not c or (c.mode == "send" and not ns.mail.waiting) then return end
	if c.mode == "send" then ns.MailSent(c) end
	ns.mail.waiting, ns.mail.current = nil, nil
	local queue = ns.mail.queue
	if #queue == 0 then
		ns.MailStop(c.mode == "send" and T("all mail has been sent.") or nil)
		if c.mode == "send" then ns.MailFinish() end
	elseif ns.mail.step and queue[1].mode == "send" then
		ns.UpdateMailPanel()
	else
		C_Timer.After(0.6, function()
			if ns.mail.queue == queue then PackNext() end
		end)
	end
end)

ns.OnEvent("MAIL_FAILED", "mail", function()
	Log("MAIL_FAILED" .. (ns.mail.current and (" (to '" .. ns.mail.current.to .. "')") or ""))
	if ns.mail.busy or ns.mail.current then
		ns.mail.waiting = false
		ns.MailStop(T("sending failed (not enough gold or wrong name?). The items are still in the mail window."))
	end
end)

ns.OnEvent("UI_ERROR_MESSAGE", "mail", function(_, _, msg)
	if ns.mail.busy then Log("game message during mail: " .. tostring(msg)) end
end)

-- WoW staat automatisch versturen niet toe: vanaf nu één klik per stap.
local function MailBlocked(_, addon)
	if addon ~= ADDON or not ns.mail.busy or ns.mail.step then return end
	ns.mail.step = true
	ns.mail.waiting = false
	Print(T("WoW blocks automatic sending. Click the button for each mail this time."))
	ns.UpdateMailPanel()
end
ns.OnEvent("ADDON_ACTION_BLOCKED", "mail", MailBlocked)
ns.OnEvent("ADDON_ACTION_FORBIDDEN", "mail", MailBlocked)
