local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end
-- Logging voor #30: hetzelfde karakter staat ook als "Naam-" (zonder realm) opgeslagen en WoW
-- geeft geen realm. Dan moet de log dat laten zien, zonder gegevens te veranderen.
ITEMS = { [118] = { name = "Healing Potion", quality = 1, stack = 5, bind = 0, icon = 1, price = 5 } }
ITEMS[119] = { name = "Mana Potion", quality = 1, stack = 5, bind = 0, icon = 2, price = 5 }
BAGS[0] = { n = 16, [1] = { itemID = 118, count = 5 }, [2] = { itemID = 119, count = 2 } }
LOADED_ADDONS = {}
function GetRealmName() return "" end
function UnitName() return "Thrall" end
UnitNameUnmodified = nil
local NS = {}
LoadAddon(NS)
local function E(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
local function Entry(n, t) return { assign = {}, snap = { name = "Thrall", bagsTime = t, bags = { { id = 118, n = n }, { id = 119, n = 1 } } } } end
CarefreeBagDB = { lang = "en", autoBags = false, autoSellAsked = true, autoSell = false, lastRealm = "Firemaw",
  chars = { ["Thrall-"] = Entry(4, 1000), ["Thrall-Firemaw"] = Entry(5, 2000) } }
E("ADDON_LOADED", "CarefreeBag"); E("PLAYER_LOGIN"); RunTimers()
local function Count(pat)
  local n = 0
  for _, l in ipairs(CarefreeBagDB.events or {}) do if l:find(pat, 1, true) then n = n + 1 end end
  return n
end

-- niets zelf aanroepen: dit moet uit de timer na het inloggen komen
check(Count("this character is saved 2 times (realm from WoW: '', last known: 'Firemaw')") == 1, "log: dubbel opgeslagen, één keer")
check(Count("'Thrall-' (bags") >= 1 and Count(", current)") >= 1, "log: beide sleutels, met welke de huidige is")
check(CarefreeBagDB.chars["Thrall-"] and CarefreeBagDB.chars["Thrall-"].snap.bags[1].n == 4, "gegevens niet veranderd")
NOW = NOW + 60
NS.NoteOwnEntries()
check(Count("this character is saved") == 1, "niets veranderd: niet nog een keer")

-- tooltip met twee keer dezelfde naam
SlashCmdList.CAREFREEBAG("show"); E("BAG_UPDATE_DELAYED"); RunTimers()
local tile
for _, f in ipairs(ALLFRAMES) do if f.isCarefreeItem and f.shown and f.group and f.group.itemID == 118 then tile = f end end
GameTooltip.GetOwner = function() return tile end
GameTooltip.GetItem = function() return "Healing Potion", "|cff|Hitem:118|h[Healing Potion]|h|r" end
GameTooltip.AddLine = function() end
GameTooltip.AddDoubleLine = function() end
local data = { id = 118 }
POSTCALL(GameTooltip, data)
NOW = NOW + 60
POSTCALL(GameTooltip, data)
check(Count("shows the same name twice") == 0, "tooltip: oude kopie telt niet mee, dus geen dubbele naam")

-- tweede gedeeld item bij dezelfde twee sleutels: geen extra regel
GameTooltip.GetItem = function() return "Mana Potion", "|cff|Hitem:119|h[Mana Potion]|h|r" end
NOW = NOW + 60
POSTCALL(GameTooltip, data)
check(Count("shows the same name twice") == 0, "tooltip: ook bij het tweede item geen dubbele naam")

-- #30: de oude kopie "Thrall-" is ouder dan "Thrall-Firemaw" en wordt niet meer getoond, wel bewaard
check(NS.StaleKey("Thrall-") == true, "oude kopie wordt niet getoond")
check(NS.StaleKey("Thrall-Firemaw") == false, "sleutel met realm blijft zichtbaar")
check(CarefreeBagDB.chars["Thrall-"] ~= nil, "oude kopie niet gewist")
check(Count("old copy not shown: 'Thrall-'") == 1, "log: oude kopie verborgen, één keer")

-- heeft de kopie iets nieuwers (bank), dan blijft hij zichtbaar
CarefreeBagDB.chars["Thrall-"].snap.bankTime = 3000
check(NS.StaleKey("Thrall-") == false, "kopie met nieuwere bank blijft zichtbaar")
-- alleen een sleutel zonder realm (ander karakter, zelfde voornaam): altijd zichtbaar
CarefreeBagDB.chars["Thrall Stormrage-"] = Entry(1, 10)
check(NS.StaleKey("Thrall Stormrage-") == false, "karakter met alleen 'Naam-' blijft zichtbaar")
