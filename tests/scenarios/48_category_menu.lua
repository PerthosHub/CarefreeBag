local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end
ITEMS = { [2589] = { name = "Linen Cloth", quality = 1, stack = 20, bind = 0, icon = 4, class = 7 } }
BAGS[0] = { n = 8 }
LOADED_ADDONS = {}
local ns = LoadAddon({})
local function E(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
CarefreeBagDB = { lang = "en", mailAlwaysAuto = true, cats = {
  { key = "pots", name = "Mana Pots", mailTo = "Jaina Frostwolf" },
  { key = "mats", name = "Crafting", icon = 12345 },
}, order = { "keys", "mats", "pots", "other" } }
E("ADDON_LOADED", "CarefreeBag"); E("PLAYER_LOGIN")
SlashCmdList.CAREFREEBAG("show"); E("BAG_UPDATE_DELAYED")
local ch = ns.CS()
check(ch.order[#ch.order] == "keys" and ch.order[1] == "mats", "eenmalig naar onderen, rest intact")
check(ns.MailMode("pots") == "send" and ns.MailMode("mats") == "manual", "oude toestemming alleen voor bestaande adressen")
local icon = ns.CategoryIcon("pots")
ns.CatByKey("pots").name = "Enchanting"
check(icon == ns.SuggestIcon("Mana Pots") and ns.CategoryIcon("pots") == icon and ns.CategoryIcon("mats") == 12345, "suggestie blijft na hernoemen, eigen icoon behouden")
local function menu(key)
  ns.CategoryMenu(ns.main, {key = key, title = key})
end
local function opt(prefix)
  for _, o in ipairs(MENU) do if o.text:sub(1,#prefix) == prefix then return o end end
  error(prefix)
end
menu("toBank")
local bank = opt("Move automatically")
bank.set()
check(not bank.get(), "bank via menu uit")
bank.set()
check(bank.get(), "bank weer aan")
CarefreeBagDB.chars["Thrall Stormrage-"] = { snap = { name = "Thrall Stormrage" } }
menu("mats")
opt("Mail to").fn(); RunTimers()
opt("Thrall Stormrage").set()
check(ns.MailRecipient("mats") == "Thrall Stormrage" and ns.MailMode("mats") == "manual", "alt met dezelfde voornaam")
menu("mats")
opt("Auto attach").set()
check(opt("Auto attach").get() and not opt("Auto send").get(), "poststanden sluiten elkaar uit")
opt("Mail to").fn(); RunTimers()
opt("Enter name").fn()
local input = CarefreeBagRecipient.input
input:SetText(" Jaina Frostwolf "); input:Fire("OnEnterPressed")
check(ns.MailRecipient("mats") == "Jaina Frostwolf" and ns.MailMode("mats") == "manual", "adres intypen")
menu("mats")
opt("Mail to").fn(); RunTimers()
opt("no mail").set()
check(ns.MailRecipient("mats") == "", "adres verwijderen")
menu("keys"); opt("Options").fn()
check(CarefreeBagConfig:IsShown(), "normale instellingen openen")
CarefreeBagConfig:Hide()
ATTACHMENTS_MAX_SEND = 2
ch.assign[2589] = "pots"
for i = 1, 3 do BAGS[0][i] = {itemID = 2589, count = 20} end
MailFrame.shown = true
E("MAIL_SHOW")
check(#SENT == 1 and SENT[1].n == 2, "bijlagelimiet gerespecteerd")
E("MAIL_SEND_SUCCESS")
check(#SENT == 2 and SENT[2].n == 1, "vervolg pas na succes")
E("MAIL_SEND_SUCCESS"); E("MAIL_CLOSED")
BAGS[0][1] = {itemID = 2589, count = 20}
SendMailMoney = {}
function MoneyInputFrame_GetCopper() return 100 end
E("MAIL_SHOW")
check(#SENT == 2 and #ATTACHED == 0, "geld in concept blijft onaangeroerd")
E("MAIL_CLOSED")
SendMailMoney = nil
ATTACHED = { {itemID = 2589, count = 4} }
E("MAIL_SHOW")
check(#SENT == 2 and #ATTACHED == 1 and ATTACHED[1].count == 4, "bestaande bijlage blijft staan")
E("MAIL_CLOSED")
ATTACHED = {}
local after, delayed = C_Timer.After
C_Timer.After = function(t, fn) if t == 0.4 then delayed = fn else after(t, fn) end end
MailFrame.shown = true; E("MAIL_SHOW")
SendMailNameEditBox:SetText("Ander")
delayed()
check(#SENT == 2 and not ns.mail.busy and #ATTACHED == 1, "gewijzigd concept nooit versturen")
E("MAIL_CLOSED")
ATTACHED = {}; SendMailNameEditBox:SetText("")
BAGS[0][1] = {itemID = 2589, count = 20}
MailFrame.shown = true; E("MAIL_SHOW"); E("MAIL_CLOSED")
delayed()
check(#SENT == 2, "geen verzending na sluiten")
C_Timer.After = after
ATTACHED = {}; SendMailNameEditBox:SetText("")
SendMailSubjectEditBox = CreateFrame("EditBox")
local send = SendMail
function SendMail(to, subject, body)
  check(SendMailSubjectEditBox:GetText() == subject and subject ~= "", "zichtbaar onderwerp komt overeen met verzending")
  send(to, subject, body)
end
for i = 1, 3 do BAGS[0][i] = {itemID = 2589, count = 20} end
MailFrame.shown = true; E("MAIL_SHOW")
CarefreeBagMailPanel:Hide()
E("MAIL_SEND_SUCCESS")
check(#SENT == 3 and not ns.mail.busy and #ATTACHED == 0, "kruisje stopt vervolg tijdens verzenden")
E("MAIL_CLOSED")
local chars = CarefreeBagDB.chars
chars["Thrall Frostwolf-A"], chars["Thrall Frostwolf-B"] = ch, { cats = {} }
ns.charKey, ns.charKeyUnsure, ns.charKeyTime = "Thrall Frostwolf-A", true, GetTime()
MailFrame.shown = true; E("MAIL_SHOW")
check(#SENT == 3 and #ATTACHED == 0 and not ns.UniqueCharacter(), "geen automatische post bij twee mogelijke realms")
chars["Thrall Frostwolf-B"] = nil
check(ns.UniqueCharacter(), "andere achternaam is geen tweede match")
