-- CarefreeBag: AuctionList.lua
-- Lijstje "Running low" bij het AH (Johans interview 2026-12-16): wat je tekort komt volgens "Keep N" (Stock.lua).
--  * Opent vanzelf naast het AH (ook na wegklikken: bij het volgende bezoek weer), nooit buiten beeld. Staat de
--    boodschappenlijst van CarefreeBuddy al naast het AH, dan daarnaast. Verslepen geldt alleen voor dit bezoek
--    (Johan, 2026-12-20; DB.ahListPos van daarvoor wordt niet meer gebruikt). Dichte achtergrond.
--  * Groep "Enough (N)" onderaan (interview 2026-12-20): genoeg in je tassen of gekocht in de post. Klik op de kop =
--    open/dicht (DB.ahEnoughOpen). Niets tekort maar wel Keep N? Dan opent het lijstje met alleen die groep.
--  * Volgorde (Johan, 2026-12-28): waar je het meest van mist bovenaan; na elke aankoop opnieuw gesorteerd.
--  * Groep "Buy from a vendor (N)" onder de AH-lijst (Johan, 2026-12-28): een vendor verkoopt het onbeperkt voor goud
--    (geleerd bij het vendorbezoek). "Search all" slaat die over; klikken op de regel zoekt nog wel.
--  * Op het icoon het Keep N-getal, zelfde kleuren als in de tas (ns.StockBadge).
--  * Te lang: scrollen met het muiswiel. Hoek rechtsonder = grootte slepen (DB.ahListSize; hoogte = maximum).
--    Korte lijst: het venster krimpt mee, tot minimaal 4 regels (interview 2026-12-28).
--  * Nog geen stashes: korte uitleg over Shift + muiswiel (interview 2026-12-28).
--  * Vinkje "Never show" (per karakter, ch.ahListOff): vanaf het volgende bezoek weg, tot er een nieuwe stash bij komt.
--  * Klik op een item = meteen zoeken: in Auctionator als die er is (ook "Search all"), anders WoW's eigen zoekbalk.
--  * Gekocht maar nog in de post: groene regel (ch.ahMail[itemID] = aantal). Bij het AH tellen we wat je koopt; bij de
--    mailbox telt wat er echt in je post zit. Op als het in je tassen zit.
--  * Shift + muiswiel op een regel (interview 2026-12-18) = Keep N veranderen, zelfde stappen als in de tas.
--    0 of uit: grijs en doorgestreept, blijft staan tot het venster dicht gaat; volgende bezoek weg.
-- Gedeelde namen staan in de addon-tabel `ns` (zie CLAUDE.md).
local ADDON, ns = ...
-- uit eerdere bestanden:
local Log, Scan, T = ns.Log, ns.Scan, ns.T

local W, ROW, HEAD = 290, 30, 22
local TOP = 60                -- kop + twee uitlegregels boven de lijst
local FOOT, FOOT_ALL = 36, 64 -- onder de lijst: vinkje "Never show", met "Search all" erboven
local MIN_H = TOP + 4 * ROW + FOOT_ALL  -- nooit lager dan 4 regels
local MAX_H = TOP + 12 * ROW + FOOT_ALL -- standaard hoogste venster (12 regels), tot je zelf sleept (DB.ahListSize)
local win
local rows = {}
local list = {} -- wat er nu in het lijstje staat
local lastWhy   -- laatste reden in de log (alleen bij verandering)
local touched = {} -- dit bezoek met Shift + muiswiel veranderd: blijft staan tot het venster dicht gaat
local order       -- [itemID] = plek; vast tot je iets koopt, zodat er niets onder je muis wegschuift
local AH, VENDOR, ENOUGH = 1, 2, 3 -- groepen, van boven naar onder
local sect = {}   -- [itemID] = groep; vast voor items die je dit bezoek veranderde
local sizing      -- true terwijl je de hoek rechtsonder sleept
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

-- Is er een stash ("Keep N" boven 0)? 0 = alles naar de bank, dat komt niet in de lijst.
local function HasStash()
	for _, n in pairs(ns.Stock()) do if n > 0 then return true end end
	return false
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
-- Per regel: buy = nog kopen, miss = hoeveel nog (post telt mee), done = gekocht en in de post, enough = genoeg in je tassen,
-- off = Keep N uit of 0 (volgende keer weg). Alle items met Keep N > 0 staan erin (groep Enough, interview 2026-12-20).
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
		if (want ~= nil and want > 0) or keep[id] then
			local ok, name, link, _, _, _, _, _, _, _, icon, _, _, _, bind = pcall(C_Item.GetItemInfo, id)
			if not ok then name, link, icon, bind = nil, nil, nil, nil end
			if not name and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
			-- gebonden bij oppakken: staat nooit op het AH
			if bind ~= 1 then
				local m = mail[id] or 0
				local done = low and n + m >= want
				out[#out + 1] = {
					id = id, name = name, link = link, icon = icon, have = n, want = want or 0, mail = m,
					done = done, buy = low and not done, miss = math.max(0, (want or 0) - n - m), off = want == nil or want == 0,
					enough = not low and want ~= nil and want > 0,
					vendor = vendor[id] and true or nil, -- verkoopt een vendor het ook (Stock.lua, LearnVendor)
				}
			end
		end
	end
	-- eerst wat je nog moet kopen (meeste tekort bovenaan), dan wat al in de post zit, dan genoeg, dan uit
	local function rank(it) return it.buy and 1 or it.done and 2 or it.off and 4 or 3 end
	table.sort(out, function(a, b)
		if rank(a) ~= rank(b) then return rank(a) < rank(b) end
		if a.miss ~= b.miss then return a.miss > b.miss end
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

-- Lijst omhoog/omlaag schuiven (gewoon muiswiel). We houden de plek zelf bij.
local function ScrollBy(d)
	if not win then return end
	local max = math.max(0, (win.contentH or 0) - (win.viewH or 0))
	local was = win.offset or 0
	win.offset = math.min(max, math.max(0, was + (d or 0)))
	win.scroll:SetVerticalScroll(win.offset)
	-- één logregel per bezoek: wordt het scrollen gebruikt?
	if win.offset ~= was and not win.scrolled then win.scrolled = true; Log("ah list: scrolled") end
end

-- Na verslepen of groter maken hangt WoW het venster zelf ergens aan vast, soms aan de onderkant.
-- Dan zou elke hoogte-wijziging de bovenkant verschuiven: dus weer vast aan linksboven.
local function Pin()
	local l, t = win:GetLeft(), win:GetTop()
	if not (l and t) then return end
	win:ClearAllPoints()
	win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
end
local function Wheel(_, delta) ScrollBy(-(delta or 0) * ROW) end

local function Row(i)
	if rows[i] then return rows[i] end
	local r = CreateFrame("Button", nil, win.content)
	r:SetHeight(ROW)
	r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(24, 24)
	r.icon:SetPoint("LEFT", r, "LEFT", 2, 0)
	-- Keep N op het icoon, zelfde plek en letter als in de tas (ns.StockBadge)
	r.stock = r:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	r.stock:SetPoint("TOPRIGHT", r.icon, "TOPRIGHT", 0, 0)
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
	-- Zonder Shift: de lijst schuiven.
	r:EnableMouseWheel(true)
	r:SetScript("OnMouseWheel", function(self, delta)
		if not IsShiftKeyDown() then
			Wheel(self, delta)
			-- de tooltip hoort bij de regel die net onder de muis vandaan schoof
			if GameTooltip.IsOwned and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
			return
		end
		if not self.item then return end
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

-- Eén regel invullen.
local function FillRow(r, it)
	r.item = it
	r.icon:SetTexture(it.icon)
	r.icon:SetDesaturated(it.off)
	r.strike:SetShown(it.off)
	local keepN = ns.Stock()[it.id]
	r.stock:SetText(keepN and tostring(keepN) or "")
	r.stock:SetTextColor(ns.StockColor(keepN, it.have))
	local name = it.name or ("item " .. it.id)
	if it.off then r.name:SetText(GREY .. name .. "|r")
	else r.name:SetText(it.link and it.link:gsub("[%[%]]", "") or name) end
	-- rechts: wat je hebt / wilt; uit = "off", 0 = "bank" (alles gaat naar de bank)
	if it.off then r.count:SetText(GREY .. (ns.Stock()[it.id] == 0 and T("bank") or T("off")) .. "|r")
	else r.count:SetText((it.buy and "|cffff9933" or "|cff40ff40") .. it.have .. "/" .. it.want .. "|r") end
	-- tweede regeltje: in de post (groen), anders vendor en waar je het nog hebt liggen (grijs)
	local note
	if it.off then note = T("Not on this list next time.")
	elseif it.mail > 0 then note = "|cff40ff40" .. T("Bought: %d in your mail"):format(it.mail) .. "|r"
	else
		local parts = {}
		if it.vendor and it.sect ~= VENDOR then parts[#parts + 1] = T("Also sold by a vendor") end
		local where = ns.ElsewhereText(it.id)
		if where and where ~= "" then parts[#parts + 1] = where end
		note = #parts > 0 and table.concat(parts, " · ") or nil
	end
	r.note:SetText(note or "")
	r.name:ClearAllPoints()
	if note then r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 6, 1)
	else r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0) end
	r.name:SetPoint("RIGHT", r.count, "LEFT", -6, 0)
end

-- Rand van een venster in de maat van UIParent (vensters kunnen een eigen schaal hebben).
local function Edge(f, side)
	local v = f and f[side] and f[side](f)
	if not v then return nil end
	return v * (f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
end

-- Elk AH-bezoek weer naast het AH (Johan, 2026-12-20): verslepen geldt alleen voor dit bezoek.
local function Place()
	if not win then return end
	win:ClearAllPoints()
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
	local ww = win:GetWidth() or W
	local right, left, screen = Edge(beside, "GetRight"), Edge(ah, "GetLeft"), UIParent:GetWidth() or 0
	if right and left and right + ww + 4 > screen and left >= ww + 4 then
		win:SetPoint("TOPRIGHT", ah, "TOPLEFT", -4, 0) -- rechts geen plek: links van het AH
		return "left of AH"
	end
	win:SetPoint("TOPLEFT", beside, "TOPRIGHT", 4, 0)
	return where
end

local function Build()
	local size = ns.DB.ahListSize
	win = ns.NewWindow("CarefreeBagLowList", T("Running low"), size and size.w or W, 120) -- versleepbaar, blijft binnen beeld
	win:SetFrameStrata("HIGH")
	-- dichte achtergrond: de dialoogachtergrond van WoW is half doorzichtig (Johan: verwarrend bij het AH)
	win.solid = win:CreateTexture(nil, "BACKGROUND", nil, -8)
	win.solid:SetColorTexture(0.05, 0.05, 0.05, 1)
	win.solid:SetPoint("TOPLEFT", win, "TOPLEFT", 11, -12)
	win.solid:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -12, 11)
	win:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		Pin()
		Log("ah list: moved (this visit)")
	end)
	-- dicht terwijl je de hoek sleept (Escape, AH dicht): dan komt er geen OnMouseUp meer
	win:HookScript("OnHide", function(self)
		if sizing then sizing = false; self:StopMovingOrSizing(); Log("ah list: resize stopped (window closed)") end
	end)
	win.hint = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	win.hint:SetPoint("TOPLEFT", win, "TOPLEFT", ns.PAD, -30)
	win.hint:SetText(T("Click an item to search for it."))
	win.hint2 = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	win.hint2:SetPoint("TOPLEFT", win.hint, "BOTTOMLEFT", 0, -2)
	win.hint2:SetText(T("Shift + mouse wheel: change how many you keep."))
	-- lijst in een scrollvak
	win.scroll = CreateFrame("ScrollFrame", nil, win)
	win.content = CreateFrame("Frame", nil, win.scroll)
	win.content:SetSize((size and size.w or W) - 2 * ns.PAD, 1)
	win.scroll:SetScrollChild(win.content)
	win.scroll:EnableMouseWheel(true)
	win.scroll:SetScript("OnMouseWheel", Wheel)
	-- kop van de groep "Buy from a vendor": altijd open
	local v = CreateFrame("Frame", nil, win.content)
	v:SetHeight(HEAD)
	v.text = v:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	v.text:SetPoint("LEFT", v, "LEFT", 6, 0)
	v:EnableMouseWheel(true)
	v:SetScript("OnMouseWheel", Wheel)
	win.vhead = v
	-- kop van de groep Enough: klik = open/dicht (onthouden in DB.ahEnoughOpen)
	local h = CreateFrame("Button", nil, win.content)
	h:SetHeight(HEAD)
	h:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	h.icon = h:CreateTexture(nil, "ARTWORK")
	h.icon:SetSize(14, 14)
	h.icon:SetPoint("LEFT", h, "LEFT", 6, 0)
	h.text = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	h.text:SetPoint("LEFT", h.icon, "RIGHT", 6, 0)
	h:EnableMouseWheel(true)
	h:SetScript("OnMouseWheel", Wheel)
	h:SetScript("OnClick", function()
		ns.DB.ahEnoughOpen = not ns.DB.ahEnoughOpen
		Log("ah list: Enough " .. (ns.DB.ahEnoughOpen and "opened" or "closed"))
		ns.Try("ah list", Fill)
	end)
	win.head = h
	win.all = ns.MakeButton(win, T("Search all"), 130)
	win.all:SetPoint("BOTTOM", win, "BOTTOM", 0, 36)
	win.all:SetScript("OnClick", function()
		local names = {}
		for _, it in ipairs(list) do if it.buy and not it.vendor and it.name then names[#names + 1] = it.name end end
		Search(names)
	end)
	-- uitleg als er nog geen stashes zijn
	win.empty = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	win.empty:SetPoint("TOPLEFT", win, "TOPLEFT", ns.PAD, -36)
	win.empty:SetPoint("RIGHT", win, "RIGHT", -ns.PAD, 0)
	win.empty:SetJustifyH("LEFT")
	win.empty:SetWordWrap(true)
	win.empty:SetText(T("No stashes yet. Hold Shift and scroll the mouse wheel over an item in your bag to set how many you always carry. It then shows up in this list."))
	-- vinkje "Never show": het venster blijft nu nog staan, zodat je het meteen terug kunt zetten
	local c = CreateFrame("CheckButton", nil, win, "UICheckButtonTemplate")
	c:SetSize(20, 20)
	c:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 12, 12)
	c.label = c:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	c.label:SetPoint("LEFT", c, "RIGHT", 2, 0)
	c.label:SetText(T("Never show"))
	c:SetHitRectInsets(0, -((c.label:GetStringWidth() or 60) + 4), 0, 0)
	c:SetScript("OnClick", function(self)
		local ch = ns.CharEntry()
		if not ch then self:SetChecked(false); return end
		ch.ahListOff = self:GetChecked() and true or nil
		Log("ah list: never show " .. (ch.ahListOff and "on" or "off"))
	end)
	ns.Tooltip(c, T("Never show"), T("From your next visit, this list stays closed for this character until you add a new stash."))
	win.never = c
	-- hoek rechtsonder: grootte slepen (onthouden in DB.ahListSize)
	win:SetResizable(true)
	if win.SetResizeBounds then pcall(win.SetResizeBounds, win, W, MIN_H, 700, 1400)
	elseif win.SetMinResize then pcall(win.SetMinResize, win, W, MIN_H); pcall(win.SetMaxResize, win, 700, 1400) end
	win:SetScript("OnSizeChanged", function(self, w) if w then self.content:SetWidth(w - 2 * ns.PAD) end end)
	local grip = CreateFrame("Button", nil, win)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -7, 7)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	grip:SetScript("OnMouseDown", function(_, btn)
		if btn ~= "LeftButton" then return end
		GameTooltip:Hide()
		sizing = true
		win.startH = win:GetHeight()
		win:StartSizing("BOTTOMRIGHT")
	end)
	grip:SetScript("OnMouseUp", function(_, btn)
		if not sizing or (btn and btn ~= "LeftButton") then return end
		sizing = false
		win:StopMovingOrSizing()
		Pin()
		local w, hh = math.floor(win:GetWidth() or W), math.floor(win:GetHeight() or MAX_H)
		-- alleen breder of smaller gesleept: het onthouden maximum blijft, ook als het venster nu gekrompen is
		if math.abs(hh - (win.startH or 0)) < 20 then hh = ns.DB.ahListSize and ns.DB.ahListSize.h or nil end
		ns.DB.ahListSize = { w = w, h = hh }
		Log(("ah list: resized to %dx%s"):format(w, tostring(hh or "auto")))
		ns.Try("ah list", Fill)
	end)
	ns.Tooltip(grip, T("Resize"), T("Drag to change the size of this list."))
	win.grip = grip
end

function Fill()
	list = ns.LowList(touched)
	-- groep per regel: AH, VENDOR (nog kopen) of ENOUGH (genoeg, in de post, of uit). Wat je dit bezoek veranderde
	-- blijft in zijn groep tot je het koopt of het venster dicht gaat.
	for _, it in ipairs(list) do
		local s = not it.buy and ENOUGH or it.vendor and VENDOR or AH
		if touched[it.id] and sect[it.id] then s = sect[it.id] end
		sect[it.id], it.sect = s, s
	end
	-- tot je iets koopt blijft elke regel op zijn plek; nieuwe regels komen onderaan hun groep
	local fresh = {}
	for i, it in ipairs(list) do fresh[it.id] = i end
	table.sort(list, function(a, b)
		if a.sect ~= b.sect then return a.sect < b.sect end
		local pa, pb = order and order[a.id], order and order[b.id]
		if pa and pb then return pa < pb end
		if pa or pb then return pa ~= nil end
		return fresh[a.id] < fresh[b.id]
	end)
	order = {}
	for i, it in ipairs(list) do order[it.id] = i end
	local buy, vend = 0, 0 -- nog te kopen op het AH en bij een vendor
	local inSect = { 0, 0, 0 }
	for _, it in ipairs(list) do
		if it.buy then
			if it.vendor then vend = vend + 1 else buy = buy + 1 end
		end
		inSect[it.sect] = inSect[it.sect] + 1
	end
	local empty = #list == 0
	if empty and HasStash() then -- alleen gebonden items: niets voor het AH, en ook geen uitleg nodig
		if win and win:IsShown() then Why("closed: only soulbound items with Keep N"); win:Hide() end
		return buy, vend
	end
	if not win then Build() end
	win.empty:SetShown(empty)
	win.hint:SetShown(not empty)
	win.hint2:SetShown(not empty)
	win.scroll:SetShown(not empty)
	local ch = ns.CharEntry()
	win.never:SetChecked(ch and ch.ahListOff and true or false)
	local y, n = 0, 0
	local function Put(it)
		n = n + 1
		local r = Row(n)
		FillRow(r, it)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, y)
		r:SetPoint("TOPRIGHT", win.content, "TOPRIGHT", 0, y)
		r:Show()
		y = y - ROW
	end
	local function PutSect(s) for _, it in ipairs(list) do if it.sect == s then Put(it) end end end
	local function PutHead(h, text)
		if n > 0 then y = y - 4 end
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", win.content, "TOPLEFT", 0, y)
		h:SetPoint("TOPRIGHT", win.content, "TOPRIGHT", 0, y)
		h.text:SetText(text)
		y = y - HEAD
	end
	PutSect(AH)
	win.vhead:SetShown(inSect[VENDOR] > 0)
	if inSect[VENDOR] > 0 then
		PutHead(win.vhead, T("Buy from a vendor (%d)"):format(inSect[VENDOR]))
		PutSect(VENDOR)
	end
	local open = ns.DB.ahEnoughOpen and true or false
	win.head:SetShown(inSect[ENOUGH] > 0)
	if inSect[ENOUGH] > 0 then
		win.head.icon:SetTexture(open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
		PutHead(win.head, T("Enough (%d)"):format(inSect[ENOUGH]))
		if open then PutSect(ENOUGH) end
	end
	for i = n + 1, #rows do rows[i].item = nil; rows[i]:Hide() end
	win.contentH = -y
	win.content:SetHeight(math.max(win.contentH, 1))
	-- alles in één keer zoeken kan alleen met Auctionator
	local canAll = Auctionator() ~= nil and buy > 1
	win.all:SetShown(canAll)
	local bottom = canAll and FOOT_ALL or FOOT
	win.scroll:ClearAllPoints()
	win.scroll:SetPoint("TOPLEFT", win, "TOPLEFT", ns.PAD, -TOP)
	win.scroll:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -ns.PAD, bottom)
	local size = ns.DB.ahListSize
	-- zo hoog als nodig, tot jouw maximum (niet hoger dan dit scherm: de laptop is kleiner dan de desktop)
	local hh = math.min(TOP + win.contentH + bottom, size and size.h or MAX_H)
	local screen = UIParent:GetHeight() or 0
	if screen > 0 then hh = math.min(hh, screen) end
	hh = math.max(hh, MIN_H)
	if not sizing then win:SetHeight(hh) end
	win.viewH = (sizing and win:GetHeight() or hh) - TOP - bottom
	ScrollBy(0)
	return buy, vend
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
local Open

-- Er kwam een nieuwe stash bij (Stock.lua): "Never show" vervalt. Sta je bij het AH, dan opent de lijst meteen.
function ns.LowListNew(id)
	local ch = ns.CharEntry()
	if not (ch and ch.ahListOff) then return end
	ch.ahListOff = nil
	Log("ah list: never show off (new stash " .. tostring(id) .. ")")
	if AHOpen() and not (win and win:IsShown()) then C_Timer.After(0.1, function() ns.Try("ah list", Open) end) end
end

function Open()
	if not ns.DB.enabled then Why("not shown: CarefreeBag is off"); return end
	if not AHOpen() then Why("not shown: no AH window found"); return end
	local ch = ns.CharEntry()
	if ch and ch.ahListOff then Why("not shown: never show is on"); return end
	touched, order, sect = {}, nil, {} -- nieuw bezoek: wat je uitzette is nu echt weg, volgorde opnieuw
	if win then win.offset, win.scrolled = 0, nil end
	local buy, vend = Fill()
	if #list == 0 and HasStash() then Why("not shown: only soulbound items with Keep N"); return end
	win.offset = 0
	local where = Place()
	win:Show()
	ScrollBy(0)
	if #list == 0 then Why("shown: explanation, no stashes yet (" .. where .. ")")
	else Why(("shown: %d to buy, %d from vendor, %d enough (%s, Enough %s)"):format(buy, vend, #list - buy - vend, where, ns.DB.ahEnoughOpen and "open" or "closed")) end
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
	order, sect[id] = nil, nil -- opnieuw sorteren; genoeg gekocht = naar Enough, ook als je het getal net veranderde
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
