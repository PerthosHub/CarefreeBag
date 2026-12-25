-- CarefreeBag: BlizzBagBar.lua
-- Blizzard, alleen rugzak of recente loot op de bestaande tasposities.
local ADDON, ns = ...
-- uit eerdere bestanden:
local Log = ns.Log

local NUM_BAGS = NUM_BAG_SLOTS or 4 -- gewone tasvakken 1 t/m 4 (0 = rugzak); reagent-tas = 5 telt niet mee
local BAR_ADDONS = { "Bartender4", "Dominos", "ElvUI", "Tukui", "NDui", "RealUI", "SpartanUI", "LUI", "KkthnxUI", "GW2_UI" }

local fill          -- de vulbalk op de rugzakknop
local slotsHidden = false -- nu verborgen door ons (bij het opstarten: zie SetupBagBar)
local pending -- na het gevecht opnieuw bepalen

---------------------------------------------------------------------------
-- Hulpjes
---------------------------------------------------------------------------

local function GetCV(name)
	local get = (C_CVar and C_CVar.GetCVar) or GetCVar
	if not get then return nil end
	local ok, v = pcall(get, name)
	return ok and v or nil
end

local function SetCV(name, v)
	local set = (C_CVar and C_CVar.SetCVar) or SetCVar
	if set then pcall(set, name, v) end
end

local function IsLoaded(name)
	if C_AddOns and C_AddOns.IsAddOnLoaded then
		local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, name)
		return ok and loaded
	end
	return IsAddOnLoaded and IsAddOnLoaded(name)
end

-- Retail heeft een inklap-pijltje naast de rugzak (CVar expandBagBar). Forever kent de CVar en
-- het frame misschien wel, maar toont het pijltje niet (Classic-tassenbalk): alleen een
-- zichtbaar pijltje telt, anders verbergen we de vakjes zelf.
local function HasCollapse()
	local t = BagBarExpandToggle
	return t ~= nil and t.IsVisible ~= nil and t:IsVisible() and GetCV("expandBagBar") ~= nil
end

-- De tasvakjes naast de rugzak, plus het reagent-vak en de sleutelring
-- (sleutels zie je in CFB als de groep Keys aan staat).
local function ClassicSlots()
	local list = {}
	for i = 0, NUM_BAGS - 1 do
		local f = _G["CharacterBag" .. i .. "Slot"]
		if f then list[#list + 1] = f end
	end
	if CharacterReagentBag0Slot then list[#list + 1] = CharacterReagentBag0Slot end
	if KeyRingButton then list[#list + 1] = KeyRingButton end
	return list
end

-- Ook als de knoppen transparant zijn, zijn hun schermposities nog bruikbaar.
function ns.PreviewBagSlots()
	local bag, slots, dx = MainMenuBarBackpackButton, {}, {}
	local x = bag and bag:GetCenter()
	if not x then return slots, -1 end
	for _, slot in ipairs(ClassicSlots()) do
		local a = slot:GetCenter()
		if a and slot:GetWidth() > 0 and (slot:IsVisible() or slotsHidden) then
			local delta = a * slot:GetEffectiveScale() - x * bag:GetEffectiveScale()
			if math.abs(delta) > 1 then
				dx[slot] = delta
				slots[#slots+1] = slot
			end
		end
	end
	table.sort(slots, function(a, b) return math.abs(dx[a]) > math.abs(dx[b]) end)
	return slots, slots[1] and dx[slots[1]] > 0 and 1 or -1
end

function ns.BagBarMode()
	local ch = ns.CharEntry()
	if ch and ch.bagBarMode then return ch.bagBarMode end
	if ch and ch.hideBagSlots ~= nil then return ch.hideBagSlots and "backpack" or "blizzard" end
	return ns.DB.defaultBagBar or "blizzard"
end

---------------------------------------------------------------------------
-- Vulbalk op de rugzak
---------------------------------------------------------------------------

-- Vrije en totale vakjes in gewone tassen (rugzak + 4 tasvakken, zonder beroepstassen).
local function Count()
	local free, total = 0, 0
	local numSlots = C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
	local numFree = C_Container and C_Container.GetContainerNumFreeSlots or GetContainerNumFreeSlots
	if not numSlots or not numFree then return 0, 0 end
	for bag = 0, NUM_BAGS do
		local okN, n = pcall(numSlots, bag)
		n = okN and n or 0
		if n > 0 then
			local ok, f, family = pcall(numFree, bag)
			if ok and (family or 0) == 0 then
				total = total + n
				free = free + (f or 0)
			end
		end
	end
	return free, total
end

local function BuildFill()
	local btn = MainMenuBarBackpackButton
	if fill or not btn then return fill end
	-- Liggende balk (7 px) onderin het icoon, binnen de rand, met daarboven "gebruikt/totaal"
	-- zoals in het CFB-venster; zelfde stijl als die balk (Blizzard-textuur, donkere baan voor
	-- het lege deel). Johans keuze 2026-11-20 (4 px was te klein en slecht leesbaar).
	local icon = btn.icon or _G["MainMenuBarBackpackButtonIconTexture"] or btn
	local bar = CreateFrame("StatusBar", "CarefreeBagBackpackFill", btn)
	bar:SetPoint("BOTTOMLEFT", icon, "BOTTOMLEFT", 3, 3)
	bar:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -3, 3)
	bar:SetHeight(7)
	bar.text = bar:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	bar.text:SetPoint("BOTTOM", bar, "TOP", 0, 1)
	bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(0)
	-- donkere baan, 1 px groter: werkt meteen als dunne rand
	bar.bg = bar:CreateTexture(nil, "BACKGROUND")
	bar.bg:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
	bar.bg:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
	bar.bg:SetColorTexture(0, 0, 0, 0.7)
	bar:EnableMouse(false) -- klikken en tooltip blijven van de rugzakknop
	if btn.GetFrameLevel and btn:GetFrameLevel() then bar:SetFrameLevel(btn:GetFrameLevel() + 1) end
	fill = bar
	return fill
end

-- WoW's eigen tekst "(43)" vrije vakjes op de rugzak: uit zolang onze balk aan staat.
-- Eerst WoW's eigen optie (CVar displayFreeBagSlots, "Show free bag space"); alleen als de tekst
-- dan nog te zien is, verbergen we hem zelf (en dat staat dan één keer in de log).
local countNoted = false
local function FreeSlotsText(show)
	local cur = GetCV("displayFreeBagSlots")
	if cur ~= nil then
		if not show and cur == "1" then
			SetCV("displayFreeBagSlots", "0")
			ns.DB.freeSlotsOffByUs = true
		elseif show and ns.DB.freeSlotsOffByUs then
			SetCV("displayFreeBagSlots", "1")
			ns.DB.freeSlotsOffByUs = nil
		end
		local btn = MainMenuBarBackpackButton
		if MainMenuBarBackpackButton_UpdateFreeSlots then pcall(MainMenuBarBackpackButton_UpdateFreeSlots)
		elseif btn and btn.UpdateFreeSlots then pcall(btn.UpdateFreeSlots, btn) end
	end
	local count = MainMenuBarBackpackButtonCount or (MainMenuBarBackpackButton and MainMenuBarBackpackButton.Count)
	if not count or not count.SetAlpha then return end
	if show then count:SetAlpha(1); return end
	local visible = count:IsShown() and (count:GetText() or "") ~= ""
	count:SetAlpha(visible and 0 or 1)
	if visible and not countNoted then
		countNoted = true
		Log("free bag space text: WoW option did not hide it, hidden by CarefreeBag")
	end
end

function ns.UpdateBackpackFill()
	local bar = BuildFill()
	if not bar then return end
	if not ns.DB.bagFill then bar:Hide(); FreeSlotsText(true); return end
	local free, total = Count()
	local frac = total > 0 and (total - free) / total or 0
	bar.frac, bar.free, bar.total = frac, free, total
	bar:SetValue(frac)
	bar:SetStatusBarColor(ns.FillColor(frac))
	bar.text:SetText((total - free) .. "/" .. total) -- zoals in het CFB-venster: gebruikt/totaal
	bar:Show()
	FreeSlotsText(false)
end

---------------------------------------------------------------------------
-- Andere tasvakjes verbergen
---------------------------------------------------------------------------

-- Wat wij verborgen hebben, en hoe: alleen dat zetten we terug (nooit iets wat WoW of een
-- andere addon zelf verborg, bijv. een lege sleutelring of ElvUI's tassen).
local mode = nil         -- nil = niets verborgen, "cvar" = met het pijltje, "frames" = zelf
local hiddenByUs = {}    -- [frame] = true: door ons verborgen
local hooked = {}        -- [frame] = true: OnShow-hook gezet

-- Forever: de vakjes zitten in BagsBar, die zelf de randen tekent (plaatje UI-HUD-ActionBar-Frame)
-- en per vakje een naamloos kind-frame met de zwarte achtergrond heeft (gezien in Johans log,
-- 2026-11-20). Die maken we onzichtbaar met alpha (niet Hide), zodat Edit Mode en de layout
-- van WoW er niet van in de war raken. Alleen kind-frames zonder naam, zichtbaar en zo groot als
-- een vakje: het Edit Mode-selectiekader (verborgen) en de rugzak blijven met rust.
local NONE = {}
local function BarArt()
	local bar = BagsBar
	if not bar or not CharacterBag0Slot or not CharacterBag0Slot.GetParent then return NONE end
	-- alleen als de vakjes echt in deze balk zitten (direct of via BagSlotCluster)
	local p, inBar = CharacterBag0Slot:GetParent(), false
	for _ = 1, 3 do
		if p == bar then inBar = true end
		p = p and p.GetParent and p:GetParent()
	end
	if not inBar then return NONE end
	local list = {}
	for _, r in ipairs({ bar:GetRegions() }) do list[#list + 1] = r end
	-- WoW kan de vakachtergronden pas na de eerste layout toevoegen.
	local function Backgrounds(parent)
		for _, c in ipairs({ parent:GetChildren() }) do
			local named = c.GetName and c:GetName()
			local w = c.GetWidth and c:GetWidth() or 0
			if not named and c:IsShown() and w > 0 and w <= 64 then list[#list + 1] = c end
		end
	end
	Backgrounds(bar)
	local parent = CharacterBag0Slot:GetParent()
	if parent and parent ~= bar and parent.GetChildren then Backgrounds(parent) end
	return list
end

-- De eigen rand en achtergrond van de rugzak blijven staan. Een doorlopende
-- balkrand hoort bij de tasvakjes en verdwijnt samen met die vakjes.
local function BackpackArt(o)
	local bag = MainMenuBarBackpackButton
	if not bag or not o.GetCenter or not o.GetWidth then return false end
	local x, y = o:GetCenter()
	local bx, by = bag:GetCenter()
	if not x or not bx then return false end
	local scale = o.GetEffectiveScale and o:GetEffectiveScale() or 1
	local k = bag:GetEffectiveScale()
	return o:GetWidth()*scale <= bag:GetWidth()*k + 8
		and math.abs(x*scale - bx*k) <= 3 and math.abs(y*scale - by*k) <= 3
end

local savedArt = {}
local function SetBarArt(show, keepBackpack)
	if show then
		local count = 0
		for o, alpha in pairs(savedArt) do
			o:SetAlpha(alpha)
			count = count + 1
		end
		wipe(savedArt)
		return count
	end
	local list = BarArt()
	for _, o in ipairs(list) do
		if o.SetAlpha and not (keepBackpack and BackpackArt(o)) then
			if savedArt[o] == nil then savedArt[o] = o.GetAlpha and o:GetAlpha() or 1 end
			o:SetAlpha(0)
		end
	end
	return #list
end

local function SetSlotsHidden(hide, quiet)
	if hide == slotsHidden then return end
	slotsHidden = hide
	-- Terugzetten gaat altijd op dezelfde manier als het verbergen.
	local how = hide and (HasCollapse() and "cvar" or "frames") or mode
	if how == "cvar" then
		if not quiet then Log("bag slots " .. (hide and "collapsed" or "expanded") .. " with the arrow") end
		local want = hide and "0" or "1"
		if GetCV("expandBagBar") ~= want then
			-- Eerst WoW's eigen pijltje: precies wat er gebeurt als jij erop klikt.
			if BagBarExpandToggle and BagBarExpandToggle.Click then pcall(BagBarExpandToggle.Click, BagBarExpandToggle) end
			if GetCV("expandBagBar") ~= want then
				SetCV("expandBagBar", want)
				if BagBarExpandToggle and BagBarExpandToggle.UpdateOrientation then pcall(BagBarExpandToggle.UpdateOrientation, BagBarExpandToggle) end
				if BagsBar and BagsBar.Layout then pcall(BagsBar.Layout, BagsBar) end
			end
		end
		-- De CVar blijft bewaard (ook voor andere karakters): onthouden dat wíj hem inklapten.
		ns.DB.bagBarCollapsedByUs = hide or nil
	elseif how == "frames" then
		-- Forever/Classic: geen werkend pijltje, dus de vakjes zelf (en weer verbergen als WoW ze toont).
		local n = 0
		if hide then
			for _, f in ipairs(ClassicSlots()) do
				if f:IsShown() then
					if not hooked[f] and f.HookScript then
						hooked[f] = true
						f:HookScript("OnShow", function(self) if hiddenByUs[self] then self:Hide() end end)
					end
					hiddenByUs[f] = true
					f:Hide()
					n = n + 1
				end
			end
		else
			local list = {}
			for f in pairs(hiddenByUs) do list[#list + 1] = f end
			wipe(hiddenByUs)
			for _, f in ipairs(list) do f:Show(); n = n + 1 end
		end
		local nArt = SetBarArt(not hide)
		if not quiet then Log("bag slots " .. (hide and "hidden" or "shown") .. " (" .. n .. " frames, " .. nArt .. " art)") end
	end
	mode = hide and how or nil
end

-- Laat Blizzard de layout beheren. Transparante knoppen vangen geen klikken op.
local covered = {}
local function Restore()
	if not next(covered) then return end
	ns.ShowLootBar(nil)
	SetBarArt(true)
	for slot, saved in pairs(covered) do
		slot:SetAlpha(saved.alpha)
		slot:EnableMouse(saved.mouse)
	end
	wipe(covered)
end

local function Positions()
	local bag = MainMenuBarBackpackButton
	if not bag or not bag:IsVisible() or (HasCollapse() and GetCV("expandBagBar") == "0") then return end
	for _, name in ipairs(BAR_ADDONS) do
		if IsLoaded(name) then return end
	end
	local x, y = bag:GetCenter()
	if not x then return end
	local scale = bag:GetEffectiveScale()
	local slots, distance = {}, {}
	for _, slot in ipairs(ClassicSlots()) do
		if slot:IsVisible() and slot:GetAlpha() ~= 0 and slot:GetWidth() > 0 and slot:GetHeight() > 0 then
			local a, b = slot:GetCenter()
			if not a then return end
			local k = slot:GetEffectiveScale()
			distance[slot] = (a*k - x*scale)^2 + (b*k - y*scale)^2
			slots[#slots + 1] = slot
		end
	end
	if #slots == 0 then return end
	table.sort(slots, function(a, b) return distance[a] > distance[b] end)
	return slots
end

local function Cover(slots)
	for _, slot in ipairs(slots) do
		covered[slot] = { alpha = slot:GetAlpha() or 1, mouse = slot:IsMouseEnabled() ~= false }
		slot:EnableMouse(false)
		slot:SetAlpha(0)
	end
	SetBarArt(false, true)
	return ns.ShowLootBar(slots)
end

-- Per karakter en per stand. Zonder voorkeur komen de Blizzard-tassen terug.
function ns.ShowBagsOnOpen(choice)
	local ch = ns.CharEntry()
	return not ch or not ch.bagsOnOpen or ch.bagsOnOpen[choice] ~= false
end

function ns.SetShowBagsOnOpen(choice, show)
	local ch = ns.CharEntry()
	if not ch or (choice ~= "backpack" and choice ~= "recent") then return end
	ch.bagsOnOpen = ch.bagsOnOpen or {}
	ch.bagsOnOpen[choice] = show
	if ns.BagBarMode() == choice then ns.UpdateBagSlots(true) end
end

function ns.UpdateBagSlots(quiet)
	if InCombatLockdown() then pending = true; return end
	local choice = ns.DB.enabled and ns.BagBarMode() or "blizzard"
	Restore()
	local showBags = ns.main and ns.main:IsShown() and ns.ShowBagsOnOpen(choice)
	SetSlotsHidden(choice == "backpack" and not showBags, quiet)
	local slots = choice == "recent" and Positions()
	-- Bij de handelaar blijven de recent verkochte items bereikbaar.
	if slots and (not showBags or (MerchantFrame and MerchantFrame:IsShown())) then
		local ok, shown = pcall(Cover, slots)
		if not ok or not shown then
			Restore()
			if not ok then Log("recent loot bar: " .. tostring(shown)) end
			slots = nil
		end
	end
	ns.MiniFallback(choice == "recent" and not slots)
end

function ns.SetBagBarMode(choice)
	local ch = ns.CharEntry()
	if not ch then return end
	ch.bagBarMode, ch.hideBagSlots, ch.dismissLootFallback = choice, nil, nil
	Log("bag bar: " .. choice)
	ns.UpdateBagSlots()
end

---------------------------------------------------------------------------
-- Opstarten en events
---------------------------------------------------------------------------

function ns.SetupBagBar()
	ns.UpdateBackpackFill()
	-- Retail: de CVar blijft na uitloggen staan. Klapten wij hem in (ook bij een ander karakter),
	-- dan begint deze sessie als "verborgen door ons", zodat we hem weer uitklappen als het moet.
	if ns.DB.bagBarCollapsedByUs then
		if HasCollapse() and GetCV("expandBagBar") == "0" then
			slotsHidden, mode = true, "cvar"
		else
			ns.DB.bagBarCollapsedByUs = nil
		end
	end
	ns.UpdateBagSlots()
	-- Wisselen zodra de tas opent of sluit.
	if ns.main and ns.main.HookScript then
		ns.main:HookScript("OnShow", function() ns.UpdateBagSlots(true) end)
		ns.main:HookScript("OnHide", function() ns.UpdateBagSlots(true) end)
	end
end

ns.OnEvent("BAG_UPDATE_DELAYED", "backpack fill", function() ns.UpdateBackpackFill() end)
ns.OnEvent("PLAYER_REGEN_ENABLED", "bag slots", function()
	if pending then pending = nil; ns.UpdateBagSlots(true) end -- stand van nu, niet van tijdens het gevecht
end)

-- Na Blizzards eigen layout- en merchant-updates de uiteindelijke stand lezen.
local queued
local function ScheduleBar()
	if queued or ns.BagBarMode() ~= "recent" then return end
	queued = true
	C_Timer.After(0, function()
		queued = nil
		ns.Try("bag bar layout", ns.UpdateBagSlots, true)
	end)
end
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "MERCHANT_SHOW", "MERCHANT_CLOSED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
	ns.OnEvent(event, "bag bar", ScheduleBar)
end
ns.OnEvent("PLAYER_LOGIN", "bag layout", function()
	if BagBarExpandToggle and BagBarExpandToggle.HookScript then BagBarExpandToggle:HookScript("OnClick", ScheduleBar) end
	for _, slot in ipairs(ClassicSlots()) do
		slot:HookScript("OnShow", ScheduleBar)
		slot:HookScript("OnHide", ScheduleBar)
	end
end)
