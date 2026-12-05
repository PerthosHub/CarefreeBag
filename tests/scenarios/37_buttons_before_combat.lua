local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end
-- Itemvakjes bestaan al vóór een gevecht: de tas voor het eerst openen in combat maakt er geen bij
-- (anders blokkeerde WoW daarna het gebruiken van quest-items).
ITEMS = { [2589] = { name = "Linen Cloth", quality = 1, stack = 20, bind = 0, icon = 5, price = 10 } }
BAGS[0] = { n = 8, [1] = { itemID = 2589, count = 3 } }
LOADED_ADDONS = {}
local NS = {}
LoadAddon(NS)
local function E(ev, ...) DRIVER:Fire("OnEvent", ev, ...) ; RunTimers() end
local function buttons() local n = 0; for _, f in ipairs(ALLFRAMES) do if f.isCarefreeItem then n = n + 1 end end return n end
CarefreeBagDB = { lang = "en" }
COMBAT = true
E("ADDON_LOADED", "CarefreeBag"); E("PLAYER_LOGIN"); RunTimers()
check(buttons() == 0, "ingelogd in gevecht: nog geen vakjes gemaakt")
COMBAT = nil
E("PLAYER_REGEN_ENABLED")
local made = buttons()
check(made >= 8, "na het gevecht: vakjes klaargezet voor alle tasvakken (" .. made .. ")")
COMBAT = true
SlashCmdList.CAREFREEBAG("show"); RunTimers()
check(buttons() == made, "tas voor het eerst open in gevecht: geen nieuwe vakjes (" .. buttons() .. ")")
check(not table.concat(CarefreeBagDB.events or {}, "\n"):find("made during combat"), "niets in combat gemaakt")
COMBAT = nil
-- grotere tas erbij: buiten gevecht worden de extra vakjes gemaakt
BAGS[1] = { n = 6 }
E("BAG_UPDATE_DELAYED")
check(buttons() == made + 6, "tas erbij: 6 vakjes extra (" .. buttons() .. ")")
-- sleutelring (nummer per versie) telt mee
rawset(_G, "KEYRING_CONTAINER", 6)
BAGS[6] = { n = 12 }
E("PLAYER_REGEN_DISABLED")
check(buttons() == made + 18, "sleutelring erbij: 12 vakjes extra, ook bij het begin van een gevecht (" .. buttons() .. ")")
check(CarefreeBagDB.lastError == nil,"geen fout: " .. tostring(CarefreeBagDB.lastError))
