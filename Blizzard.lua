-- CarefreeBag: Blizzard.lua
-- Koppeling met WoW: tassen openen/vervangen, aan/uit, andere tassen-addons herkennen.
-- Gedeelde namen staan in de addon-tabel `ns` (zie CLAUDE.md).
local ADDON, ns = ...
-- uit eerdere bestanden:
local Hidden, Log, Print, ResetOrder, ShowMain, T = ns.Hidden, ns.Log, ns.Print, ns.ResetOrder, ns.ShowMain, ns.T

---------------------------------------------------------------------------
-- Bewerkmenu per item
---------------------------------------------------------------------------

ns.SetHidden = function(id, v) Hidden()[id] = v or nil; Log((v and "hidden: " or "visible: ") .. id); ResetOrder(); ns.Refresh() end
---------------------------------------------------------------------------
-- Standaardtassen vervangen
---------------------------------------------------------------------------

local lastToggle, openedAt, openedBy = -1, -1, nil

local function HideBlizzardBags()
	if ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown() then ContainerFrameCombinedBags:Hide() end
	for i = 1, (NUM_CONTAINER_FRAMES or 13) do
		local f = _G["ContainerFrame" .. i]
		if f and f:IsShown() then f:Hide() end
	end
end

-- Openen door de game (vendor, mailbox, backpack-knop). Als het venster nu door
-- een frame geopend wordt, onthouden we welk frame: dat mag het ook weer sluiten.
local function OpenMain(frame)
	local t = GetTime()
	if not ns.main:IsShown() then
		openedAt = t
		openedBy = nil
		ns.main.why = "opened by " .. (frame and frame.GetName and frame:GetName() or "WoW")
		ShowMain()
	end
	if frame and frame.GetName and openedAt == t then openedBy = frame:GetName() end
end

local function OnToggle()
	if not ns.DB.enabled then return end
	HideBlizzardBags()
	local t = GetTime()
	-- Eén toetsdruk kan meerdere Blizzard-functies aanroepen: maar één keer wisselen.
	if t == openedAt or t == lastToggle then return end
	lastToggle = t
	ns.main.why = "WoW bag toggle"
	if ns.main:IsShown() then
		ns.main:Hide()
	else
		openedAt = t
		openedBy = nil
		ShowMain()
	end
end

local function OnOpenAll(frame)
	if not ns.DB.enabled then return end
	HideBlizzardBags()
	OpenMain(frame)
end

local function OnCloseAll(frame)
	if not ns.DB.enabled then return end
	HideBlizzardBags()
	local name = frame and frame.GetName and frame:GetName()
	if not frame or (openedBy and name == openedBy) then
		openedBy = nil
		ns.main.why = "closed by " .. (name or "WoW")
		ns.main:Hide()
	end
end

-- De tas-toetsen van de speler (alle tassen, rugzak, losse tassen) direct aan CarefreeBag koppelen. Zo hoeft de toets
-- niet via Blizzards eigen tasfuncties, en is het altijd: open <-> dicht.
local toggleBtn;  toggleBtn, ns.binding, ns.bindPending = nil, false, false

local function ToggleFromKey()
	local t = GetTime()
	-- Net met de controller-tasknop gesloten (OnPadButton, bij indrukken): dezelfde druk komt ook hier binnen,
	-- vaak pas bij het loslaten. Die ene keer niet weer openen.
	local closedAt = ns.padClosedAt
	ns.padClosedAt = nil
	if closedAt and t - closedAt < 1 then return end
	lastToggle = t
	ns.main.why = "bag key"
	if ns.main:IsShown() then
		ns.main:Hide()
	else
		openedAt = t
		openedBy = nil
		HideBlizzardBags()
		ShowMain()
	end
end

ns.BindKeys = function()
	if not toggleBtn then return end
	if InCombatLockdown() then ns.bindPending = true; return end
	ns.binding = true
	ClearOverrideBindings(toggleBtn)
	local keys = {}
	if ns.DB.enabled then
		-- Elke toets waarmee jij je tassen opent: alles, rugzak of een losse tas.
		for _, action in ipairs({ "OPENALLBAGS", "TOGGLEBACKPACK", "TOGGLEBAG1", "TOGGLEBAG2", "TOGGLEBAG3", "TOGGLEBAG4" }) do
			for _, k in ipairs({ GetBindingKey(action) }) do
				SetOverrideBindingClick(toggleBtn, true, k, "CarefreeBagToggleButton")
				keys[#keys + 1] = k
			end
		end
	end
	ns.binding = false
	local list = table.concat(keys, ", ")
	if list ~= ns.DB.lastKeys then
		ns.DB.lastKeys = list
		Log("keys for CarefreeBag: " .. (list ~= "" and list or "none"))
	end
end

function ns.HookBags()
	toggleBtn = CreateFrame("Button", "CarefreeBagToggleButton", UIParent)
	toggleBtn:SetScript("OnClick", ToggleFromKey)
	ns.BindKeys()
	if ToggleAllBags then hooksecurefunc("ToggleAllBags", OnToggle) end
	if ToggleBackpack then hooksecurefunc("ToggleBackpack", OnToggle) end
	if ToggleBag then hooksecurefunc("ToggleBag", OnToggle) end -- klik op een tas onderin beeld
	if OpenAllBags then hooksecurefunc("OpenAllBags", OnOpenAll) end
	if OpenBackpack then hooksecurefunc("OpenBackpack", function() OnOpenAll(nil) end) end
	if CloseAllBags then hooksecurefunc("CloseAllBags", OnCloseAll) end
	ns.main:HookScript("OnShow", function(self) ns.NotePad("open", self); ns.PadListen(true) end)
	ns.main:HookScript("OnHide", function(self) ns.NotePad("close", self); ns.PadListen(false) end)
	ns.NotePadState()
end

---------------------------------------------------------------------------
-- Gamepad (#29): alleen loggen, niets nabouwen. Bij een melding "lukt niet met de controller"
-- zien we in DB.events of de gamepad aan stond, of ConsolePort geladen is, welke knoppen de tas
-- openen en hoe het venster open/dicht ging (zonder reden = Escape/menu of iets anders).
---------------------------------------------------------------------------

local function IsLoaded(name)
	if C_AddOns and C_AddOns.IsAddOnLoaded then
		local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, name)
		return ok and loaded
	end
	return IsAddOnLoaded and IsAddOnLoaded(name)
end

local function PadOn()
	if C_GamePad and C_GamePad.IsEnabled then
		local ok, on = pcall(C_GamePad.IsEnabled)
		if ok then return on and true or false end
	end
	return false
end

-- "Aan" zegt weinig: in Forever staat de gamepad bij iedereen standaard aan (stats: gp=1 bij alle spelers).
-- Daarom open/dicht pas loggen als er echt een controller gebruikt wordt (WoW meldt dat met
-- GAME_PAD_ACTIVE_CHANGED, of er komt een controllerknop binnen terwijl de tas open is).
local padActive = false
local function UsesPad() return (PadOn() and padActive) or IsLoaded("ConsolePort") end

local function PadKeys()
	local keys = {}
	for _, action in ipairs({ "OPENALLBAGS", "TOGGLEBACKPACK" }) do
		for _, k in ipairs({ GetBindingKey(action) }) do
			if k:find("PAD", 1, true) then keys[#keys + 1] = k end
		end
	end
	return keys
end

-- Voor de gebruiksstatistieken (Stats.lua): gamepad aan, ConsolePort geladen, aantal controllerknoppen voor de tassen.
function ns.PadState()
	return PadOn(), IsLoaded("ConsolePort") and true or false, #PadKeys()
end

function ns.NotePadState()
	if not UsesPad() then return end
	local keys = PadKeys()
	local state = ("gamepad %s, ConsolePort %s, pad buttons for bags: %s"):format(PadOn() and "on" or "off",
		IsLoaded("ConsolePort") and "loaded" or "no", #keys > 0 and table.concat(keys, ", ") or "none")
	if state ~= ns.DB.lastPad then
		ns.DB.lastPad = state
		ns.Note("pad", state)
	end
end

function ns.NotePad(what, frame)
	local why = frame.why
	frame.why = nil
	if not UsesPad() then return end
	ns.Note("pad", what .. ": " .. (why or "other (Escape/menu?)"))
	-- Tellers voor de statistieken: po = open, pk = dicht met de tasknop, px = kruisje,
	-- pw = door een ander venster, pe = anders (Escape/menu).
	local key = "po"
	if what == "close" then
		key = (why == "bag key" or why == "WoW bag toggle") and "pk" or why == "X button" and "px"
			or why and why:find("^pad button") and "pc" or why and "pw" or "pe"
	end
	if ns.StatsCount then ns.StatsCount(key) end
end

-- De ene gamepad-poging (#29, CurseForge 2026-12-09: Steam Deck, WoW's eigen gamepad-stand, "de tas
-- gaat niet dicht met B zoals andere vensters"). Zolang de tas open is, luistert het venster naar
-- controllerknoppen: B (PAD2) of de controllerknop van "alle tassen" sluit de tas. Andere knoppen gaan
-- gewoon door naar WoW (doorgeven aan). Alleen als WoW deze functies heeft, nooit in combat aanzetten.
-- Niet zelf te testen (Johan heeft geen controller): de log zegt welke knoppen binnenkwamen.
local CLOSE_PAD = { PAD2 = true }
local padSeen = {} -- knoppen die al in de log staan (deze sessie)
local function OnPadButton(self, button)
	button = tostring(button)
	if not padActive then padActive = true; ns.NotePadState() end
	local bagKey = false
	for _, action in ipairs({ "OPENALLBAGS", "TOGGLEBACKPACK" }) do
		for _, k in ipairs({ GetBindingKey(action) }) do if k == button then bagKey = true end end
	end
	local close = bagKey or CLOSE_PAD[button]
	if not padSeen[button] then
		padSeen[button] = true
		ns.Note("pad", "button " .. button .. " while bag open" .. (close and ", closes the bag" or ""))
	end
	if close then
		ns.padClosedAt = bagKey and GetTime() or nil -- alleen de tasknop komt ook via de binding binnen
		self.why = "pad button " .. button
		self:Hide()
	end
end

local listening = false
function ns.PadListen(on)
	local f = ns.main
	if not f or not f.EnableGamePadButton then return end
	if on and not PadOn() then return end
	if on == listening then return end
	if InCombatLockdown() then return end
	if not f.cfbPadSetup then
		f.cfbPadSetup = true
		local ok = pcall(f.SetScript, f, "OnGamePadButtonDown", OnPadButton)
		if not ok then Log("pad: no gamepad buttons on this client"); f.EnableGamePadButton = nil; return end
	end
	-- andere knoppen doorgeven aan WoW (lopen, spells), alleen B en de tasknop doen hier iets
	if f.SetPropagateKeyboardInput then pcall(f.SetPropagateKeyboardInput, f, true) end
	local ok = pcall(f.EnableGamePadButton, f, on)
	if ok then listening = on end
end

---------------------------------------------------------------------------
-- CarefreeBag aan/uit (minimapknop en bovenaan de opties)
---------------------------------------------------------------------------


-- Herladen mag een addon in Forever niet zelf (ReloadUI wordt geblokkeerd).
-- Daarom een los venstertje met een beveiligde knop die de macro /reload uitvoert.
local reloadPrompt
ns.AskReload = function()
	if InCombatLockdown() then Print(T("Type /reload to switch language.")); return end
	if not reloadPrompt then
		local f = CreateFrame("Frame", "CarefreeBagReloadPrompt", UIParent, "BackdropTemplate")
		f:SetSize(280, 96)
		f:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
		f:SetFrameStrata("DIALOG")
		if f.SetBackdrop then
			f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
				edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", edgeSize = 24,
				insets = { left = 6, right = 6, top = 6, bottom = 6 } })
		end
		f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		f.text:SetPoint("TOP", f, "TOP", 0, -18)
		f.text:SetWidth(250)
		local ok, rb = pcall(CreateFrame, "Button", "CarefreeBagReloadButton", f, "SecureActionButtonTemplate, UIPanelButtonTemplate")
		if not ok then rb = CreateFrame("Button", "CarefreeBagReloadButton", f, "UIPanelButtonTemplate") end
		rb:SetSize(110, 22)
		rb:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -4, 16)
		rb:RegisterForClicks("AnyUp", "AnyDown")
		rb:SetAttribute("type", "macro")
		rb:SetAttribute("macrotext", "/reload")
		f.reload = rb
		local later = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		later:SetSize(110, 22)
		later:SetPoint("BOTTOMLEFT", f, "BOTTOM", 4, 16)
		later:SetScript("OnClick", function() f:Hide() end)
		f.later = later
		f:Hide()
		reloadPrompt = f
	end
	reloadPrompt.text:SetText(T("Reload the interface to switch language."))
	reloadPrompt.reload:SetText(T("Reload"))
	reloadPrompt.later:SetText(T("Later"))
	reloadPrompt:Show()
end

function ns.SetEnabled(v)
	ns.DB.enabled = v and true or false
	Log("CarefreeBag " .. (ns.DB.enabled and "on" or "off"))
	if ns.BindKeys then ns.BindKeys() end
	if not ns.DB.enabled then
		if ns.main then ns.main:Hide() end
		if ns.mailPanel then ns.mailPanel:Hide() end
		Print(T("CarefreeBag is off. Your normal bags are back."))
	else
		Print(T("CarefreeBag is on."))
	end
	if ns.UpdateMinimapIcon then ns.UpdateMinimapIcon() end
	if ns.UpdateBagSlots then ns.UpdateBagSlots() end -- CFB uit = de normale tassenbalk terug (BlizzBagBar.lua)
	if ns.RefreshConfig then ns.RefreshConfig() end
	-- weer aan: quest-items die je lootte terwijl CFB uit stond, krijgen nu alsnog hun venster
	-- (Ready, niet Check: stond CFB al uit bij het inloggen, dan was het venster nog niet klaar)
	if ns.DB.enabled and ns.QuestStartReady then pcall(ns.QuestStartReady) end
	-- kleine tas "Recent loot" (MiniBag.lua): uit = verbergen, weer aan = terug als hij open stond
	if ns.MiniEnabledChanged then pcall(ns.MiniEnabledChanged) end
end

---------------------------------------------------------------------------
-- Andere tassen-addons herkennen
---------------------------------------------------------------------------

local OTHER_BAGS = { "Baganator", "Bagnon", "AdiBags", "ArkInventory", "BetterBags", "Combuctor", "GudaBags",
	"OneBag3", "Inventorian", "LiteBag", "BagDaddy", "BazBags", "Bagforge", "HardcoreBags", "BlockBags", "MyBags", "Sorted" }

-- Hoeveel andere tassen-addons staan aan (voor de gebruiksstatistieken, Stats.lua)?
function ns.OtherBagsLoaded()
	local n = 0
	for _, name in ipairs(OTHER_BAGS) do if IsLoaded(name) then n = n + 1 end end
	return n
end

function ns.CheckOtherBags()
	if not ns.DB.enabled or not StaticPopupDialogs or not StaticPopup_Show then return end
	for _, name in ipairs(OTHER_BAGS) do
		if IsLoaded(name) and not ns.DB.conflictOK[name] then
			Log("other bag addon found: " .. name)
			StaticPopupDialogs["CAREFREEBAG_CONFLICT"] = {
				text = T("CarefreeBag and %s both want to replace your bags. Which one do you want to use?"),
				button1 = "CarefreeBag",
				button2 = name,
				OnAccept = function()
					ns.DB.conflictOK[name] = true
					Log("conflict: user chose CarefreeBag, disabling " .. name)
					if C_AddOns and C_AddOns.DisableAddOn then pcall(C_AddOns.DisableAddOn, name)
					elseif DisableAddOn then pcall(DisableAddOn, name) end
					ReloadUI()
				end,
				OnCancel = function(_, _, reason)
					if reason ~= "clicked" then return end
					ns.DB.conflictOK[name] = true
					Log("conflict: user chose " .. name .. ", CarefreeBag turned off")
					ns.SetEnabled(false)
					Print(T("%s keeps your bags. CarefreeBag is turned off; turn it on again with the minimap button."):format(name))
				end,
				timeout = 0, whileDead = true, hideOnEscape = false,
			}
			StaticPopup_Show("CAREFREEBAG_CONFLICT", name)
			return
		end
	end
end

---------------------------------------------------------------------------
-- Events: toetsen (B, Shift-B, ...) opnieuw aan CarefreeBag koppelen
---------------------------------------------------------------------------

ns.OnEvent("UPDATE_BINDINGS", "keys", function()
	if not ns.binding then C_Timer.After(0.1, ns.BindKeys) end
end)
-- Gamepad aan/uit: knoppen opnieuw koppelen en de stand loggen.
ns.OnEvent("GAME_PAD_ACTIVE_CHANGED", "keys", function(_, isActive)
	if isActive then padActive = true end
	if not ns.binding then C_Timer.After(0.1, ns.BindKeys) end
	C_Timer.After(0.2, ns.NotePadState)
end)
ns.OnEvent("PLAYER_REGEN_ENABLED", "keys", function()
	if ns.bindPending then ns.bindPending = false; ns.BindKeys() end
end)
