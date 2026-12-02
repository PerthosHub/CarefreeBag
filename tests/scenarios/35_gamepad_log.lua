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
