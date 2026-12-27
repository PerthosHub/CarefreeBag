local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end
-- 1.8.1: Keys-groep uit = sleutels niet in het venster (#5), mailpaneel weg als er niets te
-- versturen is (#9), rechtsklik bij de mailbox = alle stapels in de mail (#12), en niet
-- samenvoegen zolang de mailbox open is (#12).
ITEMS = {
  [2589] = { name = "Linen Cloth", quality = 1, stack = 20, bind = 0, icon = 4, price = 10, class = 7 },
  [9000] = { name = "Key to Searing Gorge", quality = 1, stack = 1, bind = 1, icon = 10 },
}
KEYRING_CONTAINER = -2
C_ActionBar = { ShouldShowKeyring = function() return true end }
BAGS[-2] = { n = 6, [1] = { itemID = 9000, count = 1, bound = true } }
BAGS[0] = { n = 16, [1] = { itemID = 2589, count = 20 }, [2] = { itemID = 2589, count = 20 }, [3] = { itemID = 2589, count = 20 } }
LOADED_ADDONS = {}
local NS = {}
LoadAddon(NS)
local function E(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
local function Tile(id) for _, f in ipairs(ALLFRAMES) do if f.isCarefreeItem and f.shown and f.group and f.group.itemID == id then return f end end end
CarefreeBagDB = { lang = "en", autoBags = false }
E("ADDON_LOADED", "CarefreeBag"); E("PLAYER_LOGIN")
SlashCmdList.CAREFREEBAG("show"); E("BAG_UPDATE_DELAYED"); RunTimers()

-- Sleutelring standaard compact, optioneel helemaal uit.
local ring = CarefreeBagCategory1
check(ring.entry.sec.key == "keys" and ring:GetWidth() == 18 and not Tile(9000), "compacte sleutelring zonder WoW-knop")
local ch = NS.CS()
ch.collapsed.prof = true
NS.Refresh(); RunTimers()
check(ch.order[#ch.order] == "keys" and ring.entry.sec.key == "keys" and CarefreeBagCategory2.entry.sec.key == "prof", "sleutels onderaan en uiterst links")
table.remove(ch.order)
table.insert(ch.order, #ch.order, "keys")
NS.Refresh(); RunTimers()
check(ch.order[#ch.order-1] == "keys" and ring.entry.sec.key == "prof", "eigen volgorde blijft bewaard")
ch.collapsed.prof = nil
NS.Refresh(); RunTimers()
KeyRingButton = CreateFrame("Button", "KeyRingButton", UIParent)
KeyRingButton:SetSize(25, 40)
function KeyRingButton:GetEffectiveScale() return 0.8 end
function KeyRingButton:GetNormalTexture() return { GetTexture = function() return 8765 end } end
function ring.icon:SetTexture(tex) self.file = tex end
NS.Refresh(); RunTimers()
check(ring:GetWidth() == 16 and ring:GetHeight() == 25.6 and ring.icon.file == 8765, "WoW-sleutelknop met schaal en afbeelding")
CarefreeBagDB.fixedOn.keys = false; E("BAG_UPDATE_DELAYED")
check(not ring:IsShown(), "Keys uit verbergt ook icoon")
check(not Tile(9000), "Keys uit: sleutel niet zichtbaar in CarefreeBag")
check(BAGS[-2][1] and BAGS[-2][1].itemID == 9000, "sleutel zit gewoon nog in de keyring")
CarefreeBagDB.fixedOn.keys = true; E("BAG_UPDATE_DELAYED"); RunTimers()
ring:Fire("OnClick", "LeftButton"); RunTimers()
check(Tile(9000), "Keys aan: sleutel zichtbaar")
CURSOR = { itemID = 9000, count = 1 }
NS.DropOn("other"); RunTimers()
check(not CURSOR and not ch.assign[9000] and not ch.groupHintSeen and Tile(9000).secKey == "keys", "geen loze bevestiging of regel voor een sleutel uit de sleutelring")

-- #9 Niets te versturen: geen mailpaneel
MailFrame.shown = true; E("MAIL_SHOW"); RunTimers()
check(CarefreeBagMailPanel and not CarefreeBagMailPanel:IsShown(), "niets te versturen: geen paneel")
local said = false; for _, l in ipairs(LOG) do if l:find("othing to send") and l:find("CHAT") then said = true end end
check(not said, "geen chatmelding 'nothing to send'")

-- #12 Niet samenvoegen terwijl de mailbox open is (gesplitste stapel blijft staan)
BAGS[0][4] = { itemID = 2589, count = 6 }; BAGS[0][1].count = 14
E("BAG_UPDATE_DELAYED"); RunTimers()
check(BAGS[0][4] and BAGS[0][4].count == 6 and BAGS[0][1].count == 14, "mailbox open: gesplitste stapel blijft zoals hij is")

-- #12 Rechtsklik op het vakje met alle linnen: de andere stapels gaan er ook in
SendMailFrame.shown = true
ATTACHED = {}
local t = Tile(2589)
check(t and #t.group.slots == 4, "linnen = 1 vakje met 4 stapels")
CURSOR = nil
t:Fire("PreClick", "RightButton"); RunTimers()
check(#ATTACHED == 3, "rechtsklik: de 3 andere stapels erbij in de mail (WoW doet de eerste): " .. #ATTACHED)

-- Mailbox dicht terwijl "Send Mail" het laatste tabblad was: SendMailFrame:IsShown() blijft dan waar.
-- Rechtsklik (bijv. bij de bank) mag dan niets in een onzichtbare mail stoppen (stapel bleef op slot).
BAGS[0][5] = { itemID = 2589, count = 20 }; BAGS[0][6] = { itemID = 2589, count = 20 }
E("BAG_UPDATE_DELAYED"); RunTimers()
MailFrame.shown = false
ATTACHED = {}
t = Tile(2589)
check(t and #t.group.slots >= 2, "linnen: weer meer dan 1 stapel")
t:Fire("PreClick", "RightButton"); RunTimers()
check(#ATTACHED == 0, "mailbox dicht, tabblad Versturen nog 'aan': niets in de mail: " .. #ATTACHED)
t:Fire("PreClick", "RightButton"); RunTimers()
local skips = 0
for _, l in ipairs(CarefreeBagDB.log) do if l:find("not added, mailbox is closed", 1, true) then skips = skips + 1 end end
check(skips == 1, "mailbox dicht: één regel in de log, ook na twee keer klikken: " .. skips)
SendMailFrame.shown = false

-- Mailbox dicht: weer samenvoegen
E("MAIL_CLOSED"); RunTimers()
for _ = 1, 5 do E("BAG_UPDATE_DELAYED"); RunTimers() end
check(CarefreeBagDB.lastError == nil, "geen fout: " .. tostring(CarefreeBagDB.lastError))
