-- CarefreeBag: AuctionList.lua
-- Lijstje "Running low" bij het AH (Johans interview 2026-12-16): wat je tekort komt volgens "Keep N" (Stock.lua).
--  * Opent vanzelf naast het AH (ook na wegklikken: bij het volgende bezoek weer), nooit buiten beeld. Staat de
--    boodschappenlijst van CarefreeBuddy al naast het AH, dan daarnaast. Zelf versleept = die plek (DB.ahListPos).
--  * Klik op een item = meteen zoeken: in Auctionator als die er is (ook "Search all"), anders WoW's eigen zoekbalk.
--  * Gekocht maar nog in de post: groene regel (ch.ahMail[itemID] = aantal). Bij het AH tellen we wat je koopt; bij de
--    mailbox telt wat er echt in je post zit. Op als het in je tassen zit.
--  * Shift + muiswiel op een regel (interview 2026-12-18) = Keep N veranderen, zelfde stappen als in de tas.
--    0 of uit: grijs en doorgestreept, blijft staan tot het venster dicht gaat; volgende bezoek weg.
--  * Verkoopt een vendor het ook (geleerd bij het vendorbezoek)? Dan staat het er wel, met "Also sold by a vendor".
-- Gedeelde namen staan in de addon-tabel `ns` (zie CLAUDE.md).
local ADDON, ns = ...
-- uit eerdere bestanden:
local Log, Scan, T = ns.Log, ns.Scan, ns.T

local W, ROW, MAX_ROWS = 290, 30, 12
local win
local rows = {}
local list = {} -- wat er nu in het lijstje staat
local lastWhy   -- laatste reden in de log (alleen bij verandering)
local touched = {} -- dit bezoek met Shift + muiswiel veranderd: blijft staan tot het venster dicht gaat
local order       -- [itemID] = plek; vast zolang het venster open is, zodat er niets onder je muis wegschuift
local GREY = "|cff888888"
local Fill

local function Why(s)
	if s ~= lastWhy then lastWhy = s; Log("ah list: " .. s) end
end

-- Het AH-venster dat open is (Classic: AuctionFrame, Forever/nieuw: AuctionHouseFrame), of nil.
local function AHOpen()
	for _, name in ipairs({ "AuctionHouseFrame", "AuctionFrame" }) do
		local f = rawget(_G, name)
		if f and f.IsShown and f:IsShown() then return f end
	end
end

-- Gekocht en nog in de post, per karakter.
local function InMail()
	local ch = ns.CharEntry()
	if not ch then return {} end
	ch.ahMail = ch.ahMail or {}
	return ch.ahMail
end

---------------------------------------------------------------------------
-- Wat kom je tekort?
---------------------------------------------------------------------------

-- keep = items die je dit bezoek met Shift + muiswiel hebt veranderd: die blijven staan tot het venster dicht
-- gaat, ook als ze niet meer tekort zijn of uit staan (dan grijs en doorgestreept).
-- Per regel: buy = nog kopen, done = gekocht en in de post, off = Keep N uit of 0 (volgende keer weg).
function ns.LowList(keep)
	keep = keep or {}
	local have = {}
	for _, e in ipairs(Scan()) do
		if not e.key then have[e.itemID] = (have[e.itemID] or 0) + (e.count or 1) end
	end
	local stock, out, mail, vendor = ns.Stock(), {}, InMail(), ns.DB.vendorItems or {}
	local ids = {}
	for id in pairs(stock) do ids[id] = true end
	for id in pairs(keep) do ids[id] = true end
	for id in pairs(ids) do
		local want, n = stock[id], have[id] or 0
		local low = want ~= nil and want > 0 and n < want
		if low or keep[id] then
			local ok, name, link, _, _, _, _, _, _, _, icon, _, _, _, bind = pcall(C_Item.GetItemInfo, id)
			if not ok then name, link, icon, bind = nil, nil, nil, nil end
			if not name and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
			-- gebonden bij oppakken: staat nooit op het AH
			if bind ~= 1 then
				local m = mail[id] or 0
				local done = low and n + m >= want
				out[#out + 1] = {
					id = id, name = name, link = link, icon = icon, have = n, want = want or 0, mail = m,
					done = done, buy = low and not done, off = not low and (want == nil or want == 0),
					vendor = vendor[id] and true or nil, -- verkoopt een vendor het ook (Stock.lua, LearnVendor)
				}
			end
		end
	end
	-- eerst wat je nog moet kopen, dan wat al in de post zit, dan genoeg, dan uit
	local function rank(it) return it.buy and 1 or it.done and 2 or it.off and 4 or 3 end
	table.sort(out, function(a, b)
		if rank(a) ~= rank(b) then return rank(a) < rank(b) end
		return (a.name or tostring(a.id)) < (b.name or tostring(b.id))
	end)
	return out
end

---------------------------------------------------------------------------
-- Zoeken
---------------------------------------------------------------------------

local function Auctionator()
	local A = rawget(_G, "Auctionator")
	local api = type(A) == "table" and type(A.API) == "table" and A.API.v1
	local fn = type(api) == "table" and (api.MultiSearchExact or api.MultiSearch)
	return type(fn) == "function" and fn or nil
end

local function Search(names)
	local ah = AHOpen()
	if not ah or #names == 0 then return end
	local how, ok = "nothing to search with", false
	local multi = Auctionator()
	if multi then
		how, ok = "Auctionator", ns.Try("ah search", multi, "CarefreeBag", names)
	elseif ah.SearchBar and type(ah.SearchBar.SetSearchText) == "function" then
		how = "WoW"
		ok = ns.Try("ah search", function()
			-- op het tabblad Sell is de zoekbalk er niet: eerst naar Buy
			local modes = rawget(_G, "AuctionHouseFrameDisplayMode")
			if modes and modes.Buy and ah.SetDisplayMode and not ah.SearchBar:IsVisible() then ah:SetDisplayMode(modes.Buy) end
			ah.SearchBar:SetSearchText(names[1])
			if ah.SearchBar.StartSearch then ah.SearchBar:StartSearch() end
		end)
	elseif rawget(_G, "BrowseName") then
		how = "WoW (classic)"
		ok = ns.Try("ah search", function()
			if AuctionFrameTab1 and AuctionFrameBrowse and not AuctionFrameBrowse:IsShown() then AuctionFrameTab1:Click() end
			BrowseName:SetText(names[1])
			if AuctionFrameBrowse_Search then AuctionFrameBrowse_Search() end
		end)
	end
	Log(("ah list: search %s in %s%s"):format(#names == 1 and names[1] or (#names .. " items"), how, ok and "" or " FAILED"))
end

---------------------------------------------------------------------------
-- Venster
---------------------------------------------------------------------------

local function Row(i)
	if rows[i] then return rows[i] end
	local r = CreateFrame("Button", nil, win)
	r:SetSize(W - 2 * ns.PAD, ROW)
	r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(24, 24)
	r.icon:SetPoint("LEFT", r, "LEFT", 2, 0)
	r.count = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	r.count:SetPoint("RIGHT", r, "RIGHT", -4, 0)
	r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	r.name:SetJustifyH("LEFT")
	r.name:SetWordWrap(false)
	r.note = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	r.note:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 6, -1)
	r.note:SetPoint("RIGHT", r.count, "LEFT", -6, 0)
	r.note:SetJustifyH("LEFT")
	r.note:SetWordWrap(false)
	-- streep door de regel als Keep N uit staat
	r.strike = r:CreateTexture(nil, "OVERLAY")
	r.strike:SetColorTexture(0.6, 0.6, 0.6, 0.9)
	r.strike:SetHeight(1)
	r.strike:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
	r.strike:SetPoint("RIGHT", r, "RIGHT", -2, 0)
	-- gewone klik en Shift-klik doen hetzelfde
	r:SetScript("OnClick", function(self) if self.item and self.item.name then Search({ self.item.name }) end end)
	r:SetScript("OnEnter", function(self)
		if not self.item then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if not (GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, self.item.id)) then
			pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.item.id)
		end
		GameTooltip:AddLine(T("Shift + mouse wheel: change how many you keep."), 1, 0.82, 0, true)
		if self.item.off then GameTooltip:AddLine(T("Not on this list next time."), 0.6, 0.6, 0.6, true) end
		GameTooltip:Show()
	end)
	-- Shift + muiswiel: Keep N veranderen (zelfde stappen als in de tas, Stock.lua). Regel blijft op zijn plek.
	r:EnableMouseWheel(true)
	r:SetScript("OnMouseWheel", function(self, delta)
		if not (self.item and IsShiftKeyDown()) then return end
		local id = self.item.id
		touched[id] = true
		local n = ns.StockStep(id, (delta or 0) > 0, true)
		Log(("ah list: keep %d = %s"):format(id, n == nil and "off" or tostring(n)))
		ns.Try("ah list", Fill)
		if GameTooltip.IsOwned and GameTooltip:IsOwned(self) then
			local enter = self:GetScript("OnEnter")
			if enter then pcall(enter, self) end
		end
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	rows[i] = r
	return r
end

-- Rand van een venster in de maat van UIParent (vensters kunnen een eigen schaal hebben).
local function Edge(f, side)
	local v = f and f[side] and f[side](f)
	if not v then return nil end
	return v * (f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
end

local function Place()
	if not win then return end
	local pos = ns.DB.ahListPos
	win:ClearAllPoints()
	if pos then
		win:SetPoint(pos.point or "CENTER", UIParent, pos.rel or pos.point or "CENTER", pos.x or 0, pos.y or 0)
		return "own spot"
	end
	local ah = AHOpen()
	if not ah then win:SetPoint("CENTER", UIParent, "CENTER", 0, 0); return "center" end
	-- de boodschappenlijst van CarefreeBuddy staat (als je die hebt) zelf ook rechts van het AH
	local beside, where = ah, "next to AH"
	local buddy = rawget(_G, "CarefreeBuddyShopping")
	if buddy and buddy:IsShown() then
		local l, r = Edge(buddy, "GetLeft"), Edge(ah, "GetRight")
		local br = Edge(buddy, "GetRight")
		-- op een smal scherm schuift die deels over het AH heen: telt ook als "ernaast"
		if not (l and r and br) or (l < r + 30 and br > r) then beside, where = buddy, "next to Buddy" end
	end
	local right, left, screen = Edge(beside, "GetRight"), Edge(ah, "GetLeft"), UIParent:GetWidth() or 0
	if right and left and right + W + 4 > screen and left >= W + 4 then
		win:SetPoint("TOPRIGHT", ah, "TOPLEFT", -4, 0) -- rechts geen plek: links van het AH
		return "left of AH"
	end
	win:SetPoint("TOPLEFT", beside, "TOPRIGHT", 4, 0)
	return where
end

local function Build()
	win = ns.NewWindow("CarefreeBagLowList", T("Running low"), W, 120) -- versleepbaar en blijft binnen beeld
	win:SetFrameStrata("HIGH")
	win:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, rel, x, y = self:GetPoint(1)
		ns.DB.ahListPos = { point = point, rel = rel, x = x, y = y }
		Log("ah list: moved")
	end)
	win.hint = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	win.hint:SetPoint("TOPLEFT", win, "TOPLEFT", ns.PAD, -30)
	win.hint:SetText(T("Click an item to search for it."))
	win.hint2 = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	win.hint2:SetPoint("TOPLEFT", win.hint, "BOTTOMLEFT", 0, -2)
	win.hint2:SetText(T("Shift + mouse wheel: change how many you keep."))
	win.more = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	win.all = ns.MakeButton(win, T("Search all"), 130)
	win.all:SetPoint("BOTTOM", win, "BOTTOM", 0, 14)
	win.all:SetScript("OnClick", function()
		local names = {}
		for _, it in ipairs(list) do if it.buy and it.name then names[#names + 1] = it.name end end
		Search(names)
	end)
end

function Fill()
	list = ns.LowList(touched)
	-- zolang het venster open is blijft elke regel op zijn plek; nieuwe regels komen onderaan
	if order then
		local fresh = {}
		for i, it in ipairs(list) do fresh[it.id] = i end
		table.sort(list, function(a, b)
			local pa, pb = order[a.id], order[b.id]
			if pa and pb then return pa < pb end
			if pa or pb then return pa ~= nil end
			return fresh[a.id] < fresh[b.id]
		end)
	end
	order = {}
	for i, it in ipairs(list) do order[it.id] = i end
	local buy = 0
	for _, it in ipairs(list) do if it.buy then buy = buy + 1 end end
	if #list == 0 then
		if win then win:Hide() end
		return buy
	end
	if not win then Build() end
	local y = -60
	for i = 1, math.max(#rows, math.min(#list, MAX_ROWS)) do
		local it = i <= MAX_ROWS and list[i] or nil
		if it then
			local r = Row(i)
			r.item = it
			r.icon:SetTexture(it.icon)
			r.icon:SetDesaturated(it.off)
			r.strike:SetShown(it.off)
			local name = it.name or ("item " .. it.id)
			if it.off then r.name:SetText(GREY .. name .. "|r")
			else r.name:SetText(it.link and it.link:gsub("[%[%]]", "") or name) end
			-- rechts: wat je hebt / wilt; uit = "off", 0 = "bank" (alles gaat naar de bank)
			if it.off then r.count:SetText(GREY .. (ns.Stock()[it.id] == 0 and T("bank") or T("off")) .. "|r")
			else r.count:SetText(((it.done or not it.buy) and "|cff40ff40" or "|cffff9933") .. it.have .. "/" .. it.want .. "|r") end
			-- tweede regeltje: in de post (groen), anders vendor en waar je het nog hebt liggen (grijs)
			local note
			if it.off then note = T("Not on this list next time.")
			elseif it.mail > 0 then note = "|cff40ff40" .. T("Bought: %d in your mail"):format(it.mail) .. "|r"
			else
				local parts = {}
				if it.vendor then parts[#parts + 1] = T("Also sold by a vendor") end
				local where = ns.ElsewhereText(it.id)
				if where and where ~= "" then parts[#parts + 1] = where end
				note = #parts > 0 and table.concat(parts, " · ") or nil
			end
			r.note:SetText(note or "")
			r.name:ClearAllPoints()
			if note then r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 6, 1)
			else r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0) end
			r.name:SetPoint("RIGHT", r.count, "LEFT", -6, 0)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", win, "TOPLEFT", ns.PAD, y)
			r:Show()
			y = y - ROW
		elseif rows[i] then
			rows[i].item = nil
			rows[i]:Hide()
		end
	end
	win.more:SetShown(#list > MAX_ROWS)
	if #list > MAX_ROWS then
		win.more:SetText("+" .. (#list - MAX_ROWS))
		win.more:ClearAllPoints()
		win.more:SetPoint("TOPLEFT", win, "TOPLEFT", ns.PAD, y - 2)
		y = y - 16
	end
	-- alles in één keer zoeken kan alleen met Auctionator
	local canAll = Auctionator() ~= nil and buy > 1
	win.all:SetShown(canAll)
	win:SetHeight(-y + (canAll and 44 or 16))
	return buy
end

-- Alleen bijwerken als het lijstje open staat (weggeklikt = weg tot het volgende bezoek).
-- Even wachten en dan één keer: bij een scan van Auctionator komen er honderden events tegelijk.
local queued = false
function ns.LowListRefresh()
	if queued or not (win and win:IsShown()) then return end
	queued = true
	C_Timer.After(0.1, function()
		queued = false
		if win:IsShown() then ns.Try("ah list", Fill) end
	end)
end

local watched
local function Open()
	if not ns.DB.enabled then Why("not shown: CarefreeBag is off"); return end
	if not AHOpen() then Why("not shown: no AH window found"); return end
	touched, order = {}, nil -- nieuw bezoek: wat je uitzette is nu echt weg, volgorde opnieuw
	local buy = Fill()
	if #list == 0 then Why("not shown: nothing low"); return end
	local where = Place()
	win:Show()
	Why(("shown: %d to buy, %d in the mail (%s)"):format(buy, #list - buy, where))
	-- Buddy's lijst gaat later open of juist dicht: opnieuw ernaast
	local buddy = rawget(_G, "CarefreeBuddyShopping")
	if buddy and not watched and buddy.HookScript then
		watched = true
		local function again() if win:IsShown() and AHOpen() then Place() end end
		buddy:HookScript("OnShow", again)
		buddy:HookScript("OnHide", again)
	end
end

local function Close()
	if win then win:Hide() end
end

---------------------------------------------------------------------------
-- Gekocht en in de post
---------------------------------------------------------------------------

local function Bought(id, n)
	id, n = tonumber(id), tonumber(n) or 1
	if not id then return end
	local want = ns.Stock()[id]
	if not want or want <= 0 then return end
	local mail = InMail()
	mail[id] = (mail[id] or 0) + n
	Log(("ah list: bought %d x%d, %d in the mail"):format(id, n, mail[id]))
	ns.LowListRefresh()
end

local commodity        -- { id, n }: gekocht, antwoord van de server nog niet binnen
local bids = {}        -- [auctionID] = itemID
local function HookBuying()
	local AH = rawget(_G, "C_AuctionHouse")
	if type(AH) ~= "table" then return end -- oude AH (Classic): alleen de mailbox telt
	if AH.ConfirmCommoditiesPurchase then
		hooksecurefunc(AH, "ConfirmCommoditiesPurchase", function(id, n) commodity = { id = id, n = n } end)
	end
	if AH.PlaceBid and AH.GetAuctionInfoByID then
		hooksecurefunc(AH, "PlaceBid", function(auctionID)
			local ok, info = pcall(AH.GetAuctionInfoByID, auctionID)
			local key = ok and type(info) == "table" and info.itemKey
			if auctionID and key then bids[auctionID] = key.itemID end
		end)
	end
end
ns.OnEvent("PLAYER_LOGIN", "ah list", HookBuying)
ns.OnEvent("COMMODITY_PURCHASE_SUCCEEDED", "ah list", function()
	local c = commodity
	commodity = nil
	if c then Bought(c.id, c.n) end
end)
ns.OnEvent("COMMODITY_PURCHASE_FAILED", "ah list", function() commodity = nil end)
ns.OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", "ah list", function(_, auctionID)
	local id = auctionID and bids[auctionID]
	if id then bids[auctionID] = nil; Bought(id, 1) end
end)

-- Bij de mailbox: wat zit er echt in je post? Dat vervangt onze eigen telling.
local function ReadInbox()
	if not (MailFrame and MailFrame:IsShown() and GetInboxNumItems and GetInboxItem) then return end
	local stock, mail, found = ns.Stock(), InMail(), {}
	local shown, total = GetInboxNumItems()
	for i = 1, shown or 0 do
		for a = 1, ATTACHMENTS_MAX_RECEIVE or 16 do
			local _, id, _, n = GetInboxItem(i, a)
			if id and (stock[id] or 0) > 0 then found[id] = (found[id] or 0) + (n or 1) end
		end
	end
	local more = (total or 0) > (shown or 0) -- WoW toont niet alle post: dan nooit verlagen
	for id, n in pairs(mail) do
		if not found[id] and not more then
			mail[id] = nil
			Log(("ah list: %d no longer in the mail (was %d)"):format(id, n))
		end
	end
	for id, n in pairs(found) do mail[id] = more and math.max(n, mail[id] or 0) or n end
end
ns.OnEvent("MAIL_INBOX_UPDATE", "ah list", ReadInbox)

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

for _, ev in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_SHOW" }) do -- nieuw en oud (Classic)
	ns.OnEvent(ev, "ah list", function() C_Timer.After(0.3, function() ns.Try("ah list", Open) end) end)
end
for _, ev in ipairs({ "AUCTION_HOUSE_CLOSED", "AUCTION_CLOSED" }) do ns.OnEvent(ev, "ah list", Close) end
ns.OnEvent("BAG_UPDATE_DELAYED", "ah list", function() ns.LowListRefresh() end)
ns.OnEvent("GET_ITEM_INFO_RECEIVED", "ah list", function(_, id)
	if id and win and win:IsShown() and (ns.Stock()[id] or touched[id]) then ns.LowListRefresh() end -- alleen items uit het lijstje
end)
