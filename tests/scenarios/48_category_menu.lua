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
opt("Do nothing").set()
check(not bank.get(), "bank via menu uit")
bank.set()
check(bank.get(), "bank weer aan")
CarefreeBagDB.chars["Thrall Stormrage-"] = { snap = { name = "Thrall Stormrage" } }
menu("mats")
check(#MENU == 8 and MENU[2].text == "Hide group" and MENU[3].text == "Move to quick bar", "verbergen en snelbalk apart")
local function header(key)
  for _, h in ipairs(ALLFRAMES) do if h.sort and h.key == key and h:IsShown() then return h end end
end
local h = header("mats")
local alpha
function h.mail:SetAlpha(a) alpha = a end
E("BAG_UPDATE_DELAYED")
check(not h.mail:IsShown() and alpha == 1 and h.mail.off:IsShown() == false, "uitgeschakelde post alleen bij aanwijzen")
h:Fire("OnEnter")
check(h.mail:IsShown() and not h.mail.auto:IsShown(), "mailbox bij aanwijzen")
for _, key in ipairs({"other", "grey", "quest", "toBank"}) do
  local fixed = header(key)
  if fixed then fixed:Fire("OnEnter"); check(not fixed.mail:IsShown(), "geen post bij " .. key) end
end
h.mail:Fire("OnClick")
local f = CarefreeBagMaterials
local function save()
  for _, b in ipairs(f.buttons) do if b:GetText() == "Save" then b:Fire("OnClick"); RunTimers(); return end end
  error("Save")
end
local function input(name) f.input:SetText(name); f.input:Fire("OnTextChanged", true) end
local function enable(b) b:SetChecked(true); b:Fire("OnClick") end
f.pick:Fire("OnClick")
opt("Thrall Stormrage").fn()
save()
check(ns.MailRecipient("mats") == "Thrall Stormrage" and ns.MailMode("mats") == "manual", "alt met dezelfde voornaam")
h.mail:Fire("OnClick")
enable(f.rows.check4); save()
check(not h.mail:IsShown(), "klaarzetten verborgen in rust")
h:Fire("OnEnter")
check(ns.MailMode("mats") == "attach" and h.mail:IsShown() and alpha == 1 and not h.mail.auto:IsShown(), "klaarzetten toont volle mailbox")
h.mail:Fire("OnClick")
enable(f.rows.check5); save()
check(not h.mail:IsShown() and not h.mail.auto:IsShown(), "automatisch verborgen in rust")
h:Fire("OnEnter")
check(ns.MailMode("mats") == "send" and h.mail.auto:IsShown() and alpha == 1, "automatisch verzenden toont pijl")
h.mail:Fire("OnClick")
input(" Jaina Frostwolf "); save()
check(ns.MailRecipient("mats") == "Jaina Frostwolf" and ns.MailMode("mats") == "manual", "adres intypen reset toestemming")
h.mail:Fire("OnClick")
input(""); save()
check(ns.MailRecipient("mats") == "" and not ns.CatByKey("mats").materialRole, "adres verwijderen zonder nieuwe materiaalregel")
local boe = header("boe")
boe:Fire("OnEnter"); boe.mail:Fire("OnClick")
input("Jaina Frostwolf"); enable(f.rows.check4); save()
check(ns.MailMode("boe") == "attach" and ns.MailRecipient("boe") == "Jaina Frostwolf", "BoE via de mailbox")
boe.mail:Fire("OnClick"); input(""); save()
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
