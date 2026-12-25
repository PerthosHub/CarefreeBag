local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end
ITEMS = {
  [2589] = { name = "Linen Cloth", quality = 1, stack = 20, bind = 0, icon = 4, class = 7, price = 5 },
  [4599] = { name = "Cured Ham Steak", quality = 1, stack = 20, bind = 0, icon = 3, class = 0, sub = 5, price = 10 },
  [1000] = { name = "Green BoE Sword", quality = 2, stack = 1, bind = 2, icon = 5, class = 2, equip = "INVTYPE_WEAPON" },
}
BAGS[0] = { n = 8, [1] = { itemID = 2589, count = 5 }, [2] = { itemID = 4599, count = 5 }, [3] = { itemID = 1000, count = 1 } }
LOADED_ADDONS = {}
local NS = {}
LoadAddon(NS)
local function E(ev, ...) DRIVER:Fire("OnEvent", ev, ...) ; RunTimers() end
CarefreeBagDB = { lang = "en" }
E("ADDON_LOADED", "CarefreeBag"); E("PLAYER_LOGIN")
local prof, cons
for _, c in ipairs(CFC().cats) do if c.key == "prof" then prof = c elseif c.key == "consum" then cons = c end end
-- optievenster: vinkje pas zichtbaar met ontvanger
CarefreeBagConfig:Show(); RunTimers()
local row; for _, f in ipairs(ALLFRAMES) do if f.mailAuto and f.key == "prof" and f.shown then row = f end end
check(row and not row.mailAuto:IsShown(), "zonder ontvanger geen poststand")
row.mail:SetText("Jaina Frostwolf"); row.mail:Fire("OnEnterPressed"); RunTimers()
check(prof.mailTo == "Jaina Frostwolf" and row.mailAuto:IsShown() and row.mailAuto.text == "Manual", "nieuw adres handmatig")
row.mailAuto:Fire("OnClick")
MENU[#MENU].set()
check(NS.MailMode("prof") == "send", "opties kiezen automatisch versturen")
cons.mailTo = "Jaina Frostwolf"; CarefreeBagDB.boeMail = "Jaina Frostwolf"
NS.SetMailMode("consum", "attach")
NS.SetMailMode("boe", "attach")
CarefreeBagConfig:Hide()
MailFrame.shown = true; E("MAIL_SHOW")
check(#SENT == 1 and SENT[1].n == 1, "Professions meteen verstuurd")
E("MAIL_SEND_SUCCESS")
check(#SENT == 1 and #ATTACHED == 1 and ATTACHED[1].itemID == 4599 and SendMailNameEditBox.text == "Jaina-Frostwolf", "alleen eten klaargezet")
SendMail("Jaina-Frostwolf", "test", ""); E("MAIL_SEND_SUCCESS")
check(#SENT == 2 and #ATTACHED == 1 and ATTACHED[1].itemID == 1000, "zelfde adres aparte BoE brief")
SendMail("Jaina-Frostwolf", "test", ""); E("MAIL_SEND_SUCCESS")
E("MAIL_CLOSED")
BAGS[0][1] = { itemID = 2589, count = 4 }
SendMailNameEditBox:SetText("Draft")
MailFrame.shown = true; E("MAIL_SHOW")
check(#SENT == 3 and #ATTACHED == 0 and SendMailNameEditBox.text == "Draft", "concept blijft staan")
E("MAIL_CLOSED")
SendMailNameEditBox:SetText("")
NS.SetMailRecipient("prof", "Thrall Stormrage")
check(NS.MailMode("prof") == "manual", "nieuw adres krijgt geen oude toestemming")
-- groep verwijderen raakt andere karakters niet
CarefreeBagDB.chars["Ander-"] = { assign = { [2589] = "prof" }, cats = { { key = "prof", preset = "prof" } } }
CFC().assign = CFC().assign or {}
local me = CarefreeBagDB.chars["Thrall Frostwolf-"]; me.assign[2589] = "prof"
CarefreeBagConfig:Show(); RunTimers()
local r; for _, f in ipairs(ALLFRAMES) do if f.del and f.key == "prof" and f.shown then r = f end end
r.del:Fire("OnClick"); RunTimers()
-- eerst vragen (issue #21): zonder "ja" gebeurt er niets
check(POPUPS[#POPUPS].which == "CAREFREEBAG_DELCAT" and me.assign[2589] == "prof", "verwijderen: eerst een vraag, nog niets weg")
StaticPopupDialogs.CAREFREEBAG_DELCAT.OnCancel(); RunTimers()
check(me.assign[2589] == "prof", "nee: groep blijft")
r.del:Fire("OnClick"); StaticPopupDialogs.CAREFREEBAG_DELCAT.OnAccept(); RunTimers()
check(me.assign[2589] == nil and CarefreeBagDB.chars["Ander-"].assign[2589] == "prof", "verwijderen: alleen dit karakter vergeet de items")
