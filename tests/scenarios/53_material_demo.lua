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
local before = snapshot(ns.DB)
start()
local f = CarefreeBagMaterials
check(f:IsShown() and f.rows.title1:GetText():find("TEST 1/4") and not ns.main:IsShown(), "test met gesloten tas")
click("Mail to Alt"); click("Select character"); MENU[2].fn()
f.rows.check6:SetChecked(true); f.rows.check6:Fire("OnClick")
click("Save")
check(f.rows.title1:GetText():find("TEST 2/4") and f.rows.title1:GetText():find("Blacksmithing"), "opslaan gaat alleen door")
click("Use an existing group"); MENU[2].fn()
check(f.rows.title1:GetText():find("TEST 3/4"), "voorbeeldgroep")
click("Sell on the AH")
check(f.rows.title1:GetText():find("TEST 4/4"), "groene BoE zonder testitems")
click("Leave uncategorized")
check(not f:IsShown(), "einde na vier vensters")
start(); click("Decide later"); click("Create a new group"); click("Leave uncategorized")
click("Mail to Alt"); click("Cancel"); f:Hide()
check(before == snapshot(ns.DB) and #SENT == 0 and #ATTACHED == 0, "gehele database gelijk, geen post of bijlagen")
ns.ShowMain(); RunTimers()
check(ns.charKeyUnsure and ns.UniqueCharacter() and f:IsShown() and not f.demo, "echte vraag zonder realm bij unieke volledige naam")
local id = f.question
f:Hide()
check(own.materialLater[id] and own.materialLater.greenRole, "echt uitstel werkt nog")
ns.main:Hide(); ns.DB.chars["Thrall Frostwolf-B"] = {cats={}}
ns.ShowMain(); RunTimers()
check(not f:IsShown() and not ns.UniqueCharacter(), "geen echte vraag bij twee mogelijke profielen")
start(); f:Hide()
check(not ns.DB.lastError, "test werkt ook bij onzekere naam")
