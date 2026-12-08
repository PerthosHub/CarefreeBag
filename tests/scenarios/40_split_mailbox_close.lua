local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end
-- Johan (2026-12-08): 2× 5 healing potions bij een open mailbox gesplitst in 2 + 3 + 5. Tas dicht
-- en weer open (mailbox nog open): één vakje te zien, maar er lagen nog 3 stapels (rechtsklik
-- voegde er 3 toe). Nu: gesplitst blijft apart (in beeld én in de tassen) tot je de tas weer
-- opent terwijl er geen mailbox, bank, trade of AH open staat.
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
local function open() SlashCmdList.CAREFREEBAG("show"); E("BAG_UPDATE_DELAYED"); RunTimers(); E("BAG_UPDATE_DELAYED"); RunTimers() end
local function close() CarefreeBagFrame:Hide(); RunTimers(); E("BAG_UPDATE_DELAYED"); RunTimers() end
-- Mailbox open, dan 2 + 3 in de tas, zelf gesplitst, tas open
local function start()
  if CarefreeBagFrame.shown then close() end
  for s = 1, BAGS[0].n do BAGS[0][s] = nil end
  MailFrame.shown = true; E("MAIL_SHOW"); RunTimers()
  BAGS[0][1] = { itemID = 13446, count = 2 }; BAGS[0][2] = { itemID = 13446, count = 3 }
  open()
  NS.splitKeep[13446] = true; NS.Refresh(); RunTimers()
end

start()
check(tiles(13446) == 2, "gesplitst: 2 vakjes (" .. tiles(13446) .. ")")

-- 1) Tas dicht terwijl de mailbox open is: niet samengevoegd, splitsing onthouden
close()
check(stacks(13446) == 2, "mailbox open: nog 2 stapels (" .. stacks(13446) .. ")")
check(NS.splitKeep[13446], "splitsing nog onthouden")
check(logged("stay apart until bags open without it"), "log: wacht")

-- 2) Weer open (mailbox nog open): wat je ziet = wat er ligt
open()
check(tiles(13446) == 2 and stacks(13446) == 2, "weer open bij mailbox: nog 2 vakjes (" .. tiles(13446) .. ")")

-- 3) Mailbox dicht terwijl de tas open is: blijft apart zolang de tas open is (Johan, 2026-12-08)
MailFrame:Hide(); E("MAIL_CLOSED"); RunTimers(); E("BAG_UPDATE_DELAYED"); RunTimers()
check(stacks(13446) == 2 and tiles(13446) == 2, "tas open, mailbox dicht: nog apart")
close(); open()
check(stacks(13446) == 1 and tiles(13446) == 1, "dicht en weer open: samengevoegd (" .. stacks(13446) .. ")")

-- 4) Tas dicht bij open mailbox, mailbox dicht (venster weg, MAIL_CLOSED komt laat): nog apart
start(); close()
MailFrame:Hide(); RunTimers(); E("BAG_UPDATE_DELAYED"); RunTimers()
check(stacks(13446) == 2, "tas dicht, mailbox dicht: nog 2 stapels")
check(NS.splitKeep[13446], "splitsing nog onthouden tot de tas opent")
-- tas open terwijl de mailbox weer open is: nog steeds apart
MailFrame.shown = true; E("MAIL_SHOW"); RunTimers()
open()
check(stacks(13446) == 2 and tiles(13446) == 2, "open bij mailbox: nog apart")
close()
MailFrame:Hide(); E("MAIL_CLOSED"); RunTimers()

-- 5) Tas weer open, niets open: nu samen
open()
check(stacks(13446) == 1, "tas open zonder mailbox: samengevoegd (" .. stacks(13446) .. ")")
check(tiles(13446) == 1, "1 vakje (" .. tiles(13446) .. ")")
check(NS.splitKeep[13446] == nil, "splitsing vergeten")
check(logged("split: bags opened, nothing open: stacks may merge again"), "log: tas open, niets open")
check(CarefreeBagDB.lastError == nil, "geen fout: " .. tostring(CarefreeBagDB.lastError))
