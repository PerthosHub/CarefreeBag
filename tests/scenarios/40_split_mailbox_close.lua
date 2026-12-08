local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end
-- Johan (2026-12-08): 2× 5 healing potions bij een open mailbox gesplitst in 2 + 3 + 5. Tas dicht
-- en weer open (mailbox nog open): één vakje te zien, maar er lagen nog 3 stapels (rechtsklik
-- voegde er 3 toe). Nu: zolang er niet echt samengevoegd mag worden, blijven ze apart te zien.
ITEMS = {
  [13446] = { name = "Major Healing Potion", quality = 1, stack = 5, bind = 0, icon = 3, class = 0, price = 10 },
}
BAGS[0] = { n = 8 }
LOADED_ADDONS = {}
local NS = {}
LoadAddon(NS)
local function E(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
CarefreeBagDB = { lang = "en", autoBags = false }
E("ADDON_LOADED", "CarefreeBag"); E("PLAYER_LOGIN")
local function stacks(id) local n = 0 for s = 1, BAGS[0].n do local it = BAGS[0][s]; if it and it.itemID == id then n = n + 1 end end; return n end
local function tiles(id) local n = 0 for _, f in ipairs(ALLFRAMES) do if f.isCarefreeItem and f.shown and f.group and f.group.itemID == id then n = n + 1 end end return n end
local function logged(txt) for _, l in ipairs(CarefreeBagDB.log) do if l:find(txt, 1, true) then return true end end end

-- Mailbox open, tas open; de twee stapels zijn zelf gesplitst
MailFrame.shown = true; E("MAIL_SHOW"); RunTimers()
BAGS[0][1] = { itemID = 13446, count = 2 }; BAGS[0][2] = { itemID = 13446, count = 3 }
SlashCmdList.CAREFREEBAG("show"); E("BAG_UPDATE_DELAYED"); RunTimers()
NS.splitKeep[13446] = true; NS.Refresh(); RunTimers()
E("BAG_UPDATE_DELAYED"); RunTimers()
check(tiles(13446) == 2, "gesplitst: 2 vakjes (" .. tiles(13446) .. ")")

-- 1) Tas dicht terwijl de mailbox open is: niet samengevoegd, splitsing onthouden
CarefreeBagFrame:Hide(); RunTimers(); E("BAG_UPDATE_DELAYED"); RunTimers()
check(stacks(13446) == 2, "mailbox open: nog 2 stapels (" .. stacks(13446) .. ")")
check(NS.splitKeep[13446], "splitsing nog onthouden")
check(logged("stay apart until it closes"), "log: wacht op de mailbox")

-- 2) Weer open (mailbox nog open): wat je ziet = wat er ligt
SlashCmdList.CAREFREEBAG("show"); E("BAG_UPDATE_DELAYED"); RunTimers()
check(tiles(13446) == 2, "weer open: nog 2 vakjes (" .. tiles(13446) .. ")")

-- 3) Mailbox dicht terwijl de tas weer open is: toch samenvoegen (Johan, 2026-12-08)
MailFrame:Hide(); E("MAIL_CLOSED"); RunTimers(); E("BAG_UPDATE_DELAYED"); RunTimers(); RunTimers()
check(stacks(13446) == 1, "tas open, mailbox dicht: samengevoegd (" .. stacks(13446) .. ")")
check(tiles(13446) == 1, "tas open: 1 vakje (" .. tiles(13446) .. ")")

-- 4) Late MAIL_CLOSED (log 11:49 in Forever): alleen het venster gaat dicht, toch samenvoegen
CarefreeBagFrame:Hide(); RunTimers()
BAGS[0][1] = { itemID = 13446, count = 2 }; BAGS[0][2] = { itemID = 13446, count = 3 }
for s = 3, BAGS[0].n do BAGS[0][s] = nil end
MailFrame.shown = true; E("MAIL_SHOW"); RunTimers()
SlashCmdList.CAREFREEBAG("show"); E("BAG_UPDATE_DELAYED"); RunTimers()
NS.splitKeep[13446] = true; NS.Refresh(); RunTimers()
CarefreeBagFrame:Hide(); RunTimers(); E("BAG_UPDATE_DELAYED"); RunTimers()
check(stacks(13446) == 2, "late: mailbox open, nog 2 stapels")
MailFrame:Hide(); RunTimers(); E("BAG_UPDATE_DELAYED"); RunTimers()
check(stacks(13446) == 1, "late: venster dicht zonder MAIL_CLOSED, samengevoegd (" .. stacks(13446) .. ")")
check(logged("mailbox window closed (no MAIL_CLOSED yet)"), "log: venster dicht zonder MAIL_CLOSED")
E("MAIL_CLOSED"); RunTimers()

-- 5) Volgorde uit Johans log: tas dicht bij open mailbox, daarna mailbox dicht = samengevoegd
BAGS[0][1] = { itemID = 13446, count = 2 }; BAGS[0][2] = { itemID = 13446, count = 3 }
for s = 3, BAGS[0].n do BAGS[0][s] = nil end
MailFrame.shown = true; E("MAIL_SHOW"); RunTimers()
SlashCmdList.CAREFREEBAG("show"); E("BAG_UPDATE_DELAYED"); RunTimers()
NS.splitKeep[13446] = true; NS.Refresh(); RunTimers()
CarefreeBagFrame:Hide(); RunTimers(); E("BAG_UPDATE_DELAYED"); RunTimers()
check(stacks(13446) == 2, "mailbox open: nog niet samen")
MailFrame:Hide(); E("MAIL_CLOSED"); RunTimers(); E("BAG_UPDATE_DELAYED"); RunTimers()
check(stacks(13446) == 1, "mailbox dicht: samengevoegd (" .. stacks(13446) .. ")")
check(NS.splitKeep[13446] == nil, "splitsing vergeten")
check(logged("split: mailbox closed, stacks may merge again"), "log: mailbox dicht")
check(CarefreeBagDB.lastError == nil, "geen fout: " .. tostring(CarefreeBagDB.lastError))
