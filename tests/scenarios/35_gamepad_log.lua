local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end
-- #29: met een gamepad (WoW's eigen gamepad-stand) moet de tas open en dicht kunnen met de
-- tasknop op de controller, en de log moet laten zien hoe het venster open/dicht ging.
ITEMS = { [118] = { name = "Healing Potion", quality = 1, stack = 5, bind = 0, icon = 1, price = 5 } }
BAGS[0] = { n = 16, [1] = { itemID = 118, count = 5 } }
C_GamePad = { IsEnabled = function() return true end }
rawset(_G, "GetBindingKey", function(a) if a == "OPENALLBAGS" then return "B", "PADBACK" end end)
local NS = {}
LoadAddon(NS)
local function E(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
CarefreeBagDB = { lang = "en", autoBags = false, autoSellAsked = true, autoSell = false }
E("ADDON_LOADED", "CarefreeBag"); E("PLAYER_LOGIN"); RunTimers()
local function Count(pat)
  local n = 0
  for _, l in ipairs(CarefreeBagDB.events or {}) do if l:find(pat, 1, true) then n = n + 1 end end
  return n
end
local main = CarefreeBagFrame

-- Gamepad "aan" maar niet gebruikt (in Forever bij iedereen zo): geen pad-regels (log 11-12 vol ruis)
NOW = NOW + 1; PressKey("PADBACK"); RunTimers()
NOW = NOW + 1; PressKey("PADBACK"); RunTimers()
check(Count("pad: ") == 0, "controller niet gebruikt: geen pad-regels")
-- WoW meldt dat de controller echt gebruikt wordt
E("GAME_PAD_ACTIVE_CHANGED", true); RunTimers()

check(Count("pad: gamepad on, ConsolePort no, pad buttons for bags: PADBACK") == 1, "log: gamepad-stand bij inloggen")
check(OVERRIDES["PADBACK"] == "CarefreeBagToggleButton", "controllerknop opent CarefreeBag")

NOW = NOW + 1; PressKey("PADBACK"); RunTimers()
check(main:IsShown(), "controllerknop: open")
check(Count("pad: open: bag key") == 1, "log: open via de tasknop")
NOW = NOW + 1; PressKey("PADBACK"); RunTimers()
check(not main:IsShown(), "controllerknop: dicht")
check(Count("pad: close: bag key") == 1, "log: dicht via de tasknop")

NOW = NOW + 20; PressKey("PADBACK"); RunTimers()
main:Hide() -- Escape / menuknop
check(Count("pad: close: other (Escape/menu?)") == 1, "log: dicht zonder bekende reden")

-- zelfde stand nog eens: niet opnieuw loggen
E("GAME_PAD_ACTIVE_CHANGED", true); RunTimers()
check(Count("pad: gamepad on") == 1, "stand niet veranderd: niet nog een keer")

-- zonder gamepad: niets over de gamepad in de log
C_GamePad = { IsEnabled = function() return false end }
NOW = NOW + 20; PressKey("PADBACK"); RunTimers()
check(Count("pad: open") == 2, "gamepad uit: open niet gelogd")

-- tellers voor de statistieken (alleen met toestemming; geen nieuwe vraag)
local counted = {}
NS.StatsCount = function(k) counted[k] = (counted[k] or 0) + 1 end
C_GamePad = { IsEnabled = function() return true end }
NOW = NOW + 20; PressKey("PADBACK"); RunTimers() -- dicht (stond open)
NOW = NOW + 20; PressKey("PADBACK"); RunTimers() -- open
main.why = "X button"; main:Hide()
check(counted.pk == 1 and counted.po == 1 and counted.px == 1, "tellers: tasknop, open, kruisje")
local on, cp, n = NS.PadState()
check(on == true and cp == false and n == 1, "stand voor de statistieken")

-- De ene poging (CurseForge, Steam Deck): B op de controller sluit de open tas, andere knoppen niet
NOW = NOW + 20; PressKey("PADBACK"); RunTimers()
check(main:IsShown(), "tas open voor de B-test")
main:Fire("OnGamePadButtonDown", "PAD1"); RunTimers()
check(main:IsShown(), "A (PAD1) sluit de tas niet")
check(Count("pad: button PAD1 while bag open") == 1, "log: welke knop binnenkwam")
main:Fire("OnGamePadButtonDown", "PAD2"); RunTimers()
check(not main:IsShown(), "B (PAD2) sluit de tas")
check(Count("pad: button PAD2 while bag open, closes the bag") == 1, "log: B sluit de tas")
check(counted.pc == 1, "teller: dicht met B")
main:Fire("OnGamePadButtonDown", "PAD1"); RunTimers()
check(Count("pad: button PAD1") == 1, "zelfde knop niet nog een keer in de log")

-- Controller-tasknop: sluit via het venster, en dezelfde druk via de binding mag hem niet weer openen (review 11-12)
NOW = NOW + 20; PressKey("PADBACK"); RunTimers()
check(main:IsShown(), "tas open voor de tasknop-test")
NOW = NOW + 20; main:Fire("OnGamePadButtonDown", "PADBACK"); NOW = NOW + 0.2; PressKey("PADBACK"); RunTimers()
check(not main:IsShown(), "tasknop op de controller: dicht en blijft dicht, ook bij het loslaten")
NOW = NOW + 0.5; PressKey("PADBACK"); RunTimers()
check(main:IsShown(), "volgende druk op de tasknop: weer open")
-- B sluit: daarna moet de tasknop meteen weer openen
NOW = NOW + 20; main:Fire("OnGamePadButtonDown", "PAD2"); NOW = NOW + 0.2; PressKey("PADBACK"); RunTimers()
check(main:IsShown(), "na B opent de tasknop meteen weer")
