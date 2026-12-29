local function check(ok, msg) assert(ok, "MISLUKT: " .. msg); print("ok  " .. msg) end
UIParent:SetSize(1280,800)
function GetRealmName() return "" end
function GetProfessions() return 1, 2 end
function GetProfessionInfo(i) return i==1 and "Mining" or "Skinning", nil, 25, 75, nil, nil, i==1 and 186 or 393 end
local own = { cats = {{key="craft", name="My group", mailTo="Other Alt", mailMode="send"}},
  assign = {[2770]="craft"}, materialLater={greenRole=true} }
CarefreeBagDB = {lang="en", lastRealm="A", chars={["Thrall Frostwolf-A"]=own, ["Thrall Stormrage-A"]={}}}
local ns = LoadAddon({})
local function event(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
event("ADDON_LOADED","CarefreeBag"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD",false,true)
local makeButton = ns.MakeButton
function ns.MakeButton(parent, text, width)
  local b = makeButton(parent, text, width)
  local label = b:CreateFontString()
  function b:GetFontString() return label end
  return b
end
local function start() SlashCmdList.CAREFREEBAG("test"); RunTimers() end
local function click(text)
  for key, b in pairs(CarefreeBagMaterials.rows) do
    if key:match("^button") and b:IsShown() and b:GetText():find(text,1,true) then b:Fire("OnClick"); RunTimers(); return end
  end
  error("missing " .. text)
end
local function snapshot(t)
  if type(t) ~= "table" then return tostring(t) end
  local s = {}
  for k,v in pairs(t) do s[#s+1] = tostring(k) .. "=" .. snapshot(v) end
  table.sort(s)
  return "{" .. table.concat(s,",") .. "}"
end
own.cats[1].icon = 987654
table.insert(own.cats, { key="spare", name="Spare", icon="INV_Misc_Bag_10" })
local lines = {}
function GameTooltip:AddLine(text) lines[#lines+1] = text end
BAGS[0] = { n=5 }
for i, id in ipairs({2770,2770,2771,2772,2775}) do
  ITEMS[id] = { name="Ore "..id, icon=id+5, class=7, quality=1, bind=0, stack=20 }
  BAGS[0][i] = { itemID=id, count=2 }
  own.assign[id] = "craft"
end
-- Ook een gewone tasopening vult o.a. seen en de groepsvolgorde aan.
local groupsBefore = snapshot(own.cats)
start()
local f = CarefreeBagMaterials
local function aligned()
  for _, b in ipairs(f.buttons) do
    local icon = b.choiceIcon
    local anchor = icon.points[1]
    local label = b:GetFontString().points[1]
    if not icon:IsShown() or not b.choiceEdge:IsShown() or b:GetText():find("|T",1,true)
        or icon:GetHeight() ~= 16 or icon:GetWidth() ~= 16 or b:GetHeight() ~= 26
        or anchor[1] ~= "LEFT" or anchor[2] ~= b or anchor[4] ~= 12 or anchor[5] ~= 0
        or label[4] ~= 36 or label[5] ~= 0 then return false end
  end
  return true
end
check(aligned(), "vier vaste iconen en dezelfde tekstkolom in de eerste vraag")
local before = snapshot(ns.DB)
check(f:IsShown() and f.rows.title1:GetText():find("TEST 1/4") and ns.main:IsShown(), "test opent de tas")
check(f.points[1][2]==ns.main and f.points[1][1]=="TOPRIGHT", "vast naast de tas aan de linkerkant")
check(not f.buttons[1]:GetText():find("12") and f.rows.body2:GetText():find("profession"), "geen voorbeeldgetal in eerste venster")
f.sideArrow:Fire("OnClick")
check(f.temporarySide == "right" and ns.PanelSide()=="left" and f.points[1][1]=="TOPLEFT", "alleen tijdelijk van kant wisselen")
C_FriendList = {GetNumFriends=function() return 1 end, GetFriendInfoByIndex=function() return {name="Jaina Proudmoore"} end}
click("Mail to Alt")
check(not f.rows.button7.enabled and f.rows.button7:GetWidth()<f:GetWidth(), "kleine opslaanknop zonder ontvanger uit")
lines = {}
f.rows.check5:Fire("OnEnter")
check(lines[1]=="Auto send also enables auto attach.", "extra uitleg bij aanwijzen van verzenden")
f.rows.check5:Fire("OnLeave"); lines = {}
f.input:SetText("jai"); f.input:Fire("OnTextChanged",true)
check(f.suggestions:IsShown() and f.suggestions.rows[1]:GetText()=="Jaina Proudmoore", "vriend als suggestie")
f.suggestions.rows[1]:Fire("OnClick")
check(f.input:GetText()=="Jaina Proudmoore" and f.rows.hint6:GetText():find("Manual"), "gekozen adres begint handmatig")
f.rows.check4:SetChecked(true); f.rows.check4:Fire("OnClick")
check(f.rows.hint6:GetText():find("Mailbox") and not f.rows.hint6:GetText():find("888888"), "voorbeeld bijvoegen")
f.rows.check5:SetChecked(true); f.rows.check5:Fire("OnClick")
check(f.rows.hint6:GetText():find(ns.MailIndicator("send"),1,true), "zelfde Auto en envelop als in de tas")
f.input:SetText("Other Alt"); f.input:Fire("OnTextChanged",true)
check(not f.rows.check4:GetChecked() and not f.rows.check5:GetChecked(), "typen van nieuw adres stopt automatisch versturen")
click("Save")
check(f.rows.title1:GetText():find("TEST 2/4") and f.rows.title1:GetText():find("Blacksmithing"), "opslaan gaat alleen door")
check(f.titleIcon.file:find("Trade_BlackSmithing") and not f.titleBorder:IsShown(), "smidsicoon bij Blacksmithing")
click("Use an existing group")
check(not f.titleIcon:IsShown(), "geen beroepsicoon in de groepskeuze")
click("Back")
check(f.titleIcon:IsShown() and not f.titleBorder:IsShown(), "terug herstelt het smidsicoon")
click("Use an existing group")
check(f.buttons[1].choiceIcon.file == 987654 and f.buttons[2].choiceIcon.file:find("INV_Misc_Bag_10"), "eigen groepsiconen bij nummer en naam")
check(not f.buttons[3].choiceIcon:IsShown() and not f.buttons[3].choiceEdge:IsShown(), "terugknop zonder achtergebleven icoon of rand")
f.buttons[1]:Fire("OnEnter")
check(#lines == 4 and lines[2]:find("Ore 2770") and lines[3]:find("Ore 2771") and lines[4]:find("Ore 2772"), "drie verschillende voorwerpen ondanks dubbele stapels")
f.buttons[1]:Fire("OnLeave"); lines = {}
f.buttons[2]:Fire("OnEnter")
check(#lines == 2 and lines[2] == "Empty", "lege groep toont geen oude inhoud")
f.buttons[2]:Fire("OnLeave")
click("My group")
check(f.rows.title1:GetText():find("TEST 3/4"), "voorbeeldgroep")
check(aligned(), "uitlijning blijft gelijk na hergebruik van de knoppen")
check(f.rows.hint7:GetText():find("Not sure? Don’t worry.",1,true), "vriendelijke voettekst")
click("Sell on the AH")
check(f.rows.title1:GetText():find("TEST 4/4"), "groene BoE zonder testitems")
check(f.titleIcon.file:find("INV_Helmet") and f.titleBorder:IsShown() and f.titleBorder.tint[2] == 1, "voorbeeldhelm met groene rand")
check(f.rows.hint3:GetText():find("Gear you can wear"), "draagbare uitrusting blijft staan")
click("Leave uncategorized")
check(not f:IsShown(), "einde na vier vensters")
start(); click("Decide later"); click("Create a new group"); click("Leave uncategorized")
click("Mail to Alt"); click("Cancel"); f:Hide()
check(groupsBefore == snapshot(own.cats) and before == snapshot(ns.DB) and #SENT == 0 and #ATTACHED == 0, "testkeuzes schrijven niets, geen post of bijlagen")
ns.main:Hide(); ns.ShowMain(); RunTimers()
check(ns.charKeyUnsure and ns.UniqueCharacter() and f:IsShown() and not f.demo, "echte vraag zonder realm bij unieke volledige naam")
local id = f.question
f:Hide()
check(own.materialLater[id] and own.materialLater.greenRole, "echt uitstel werkt nog")
ns.main:Hide(); ns.DB.chars["Thrall Frostwolf-B"] = {cats={}}
ns.ShowMain(); RunTimers()
check(not f:IsShown() and not ns.UniqueCharacter(), "geen echte vraag bij twee mogelijke profielen")
start(); f:Hide()
check(not ns.DB.lastError, "test werkt ook bij onzekere naam")
local old = { key="old", name="Mail to Bank Alt", materialRole="bank" }
table.insert(own.cats, old)
local deferred = own.materialLater
ns = LoadAddon({})
event("ADDON_LOADED","CarefreeBag"); event("PLAYER_LOGIN"); event("PLAYER_ENTERING_WORLD",true,false)
check(not ns.UniqueCharacter() and own.materialLater == deferred and old.name == "Mail to Bank Alt", "login zonder eenduidige realm laat profiel intact")
