local function check(ok, msg) assert(ok, "MISLUKT: " .. msg); print("ok  " .. msg) end
UIParent:SetSize(1280,800)
local job
local clock = 1800000000
function GetServerTime() return clock end
local days = 3 * 86400
function GetProfessions() return job, nil, nil, nil end
function GetProfessionInfo(i) return "Mining",123456,3,300,nil,nil,186 end
function UnitClass() return "Mage","MAGE" end
ITEMS[2770] = { name="Copper Ore", class=7, quality=1, bind=0, stack=20 }
ITEMS[10940] = { name="Strange Dust", class=7, quality=1, bind=0, stack=20 }
ITEMS[9001] = { name="Plate", icon=98765, class=4, sub=4, equip="INVTYPE_HEAD", quality=2, bind=2, stack=1 }
ITEMS[9002] = { name="Cloth", class=4, sub=1, equip="INVTYPE_HEAD", quality=2, bind=2, stack=1 }
BAGS[0] = { n=8, {itemID=2770,count=2}, {itemID=10940,count=3} }
local ns
local function event(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
local function visible() return CarefreeBagMaterials and CarefreeBagMaterials:IsShown() end
local function open() ns.ShowMain(); RunTimers() end
local function login(reload)
  if ns then ns.main:Hide() end
  ns = LoadAddon({})
  event("ADDON_LOADED","CarefreeBag"); event("PLAYER_LOGIN")
  event("PLAYER_ENTERING_WORLD",not reload,reload)
  check(not visible(), "geen vraag bij inloggen")
end
local function click(text)
  for key, b in pairs(CarefreeBagMaterials.rows) do
    if key:match("^button") and b:IsShown() and b:GetText():find(text,1,true) then b:Fire("OnClick"); RunTimers(); return end
  end
  error("missing " .. text)
end
local function item(i) return ns.Scan()[i] end
local function sec(i) return ns.SectionOf(item(i)) end
job = 1
login(false)
open()
check(not visible(), "nieuwe installatie begint zonder vragen")
NOW = NOW + 3600
event("PLAYER_LOGOUT")
clock = clock + days
login(false)
NOW = NOW + 3599
open()
check(not visible() and ns.DB.materialWait == 1, "offline tijd telt niet mee")
ns.main:Hide()
NOW = NOW + 1
ns.ShowMain()
event("BANKFRAME_OPENED")
check(not visible(), "automatisch geopende tassen stellen bij de bank geen beroepsvraag")
event("PLAYER_REGEN_ENABLED")
check(not visible(), "ook na combat geen beroepsvraag bij de bank")
event("BANKFRAME_CLOSED")
ns.main:Hide(); open()
check(visible() and CarefreeBagMaterials.rows.title1:GetText() == "Mining", "bestaand beroep krijgt een neutrale titel")
CarefreeBagMaterials:Fire("OnHide")
check(CarefreeBagMaterials.question == 186 and not ns.CS().materialLater, "verborgen oudervenster wijst Mining niet af")
event("BANKFRAME_OPENED")
check(not visible(), "bank sluit een al geopende beroepsvraag")
event("BANKFRAME_CLOSED")
ns.main:Hide(); open()
check(visible() and CarefreeBagMaterials.question == 186, "bankbezoek stelt de vraag niet uit tot de volgende login")
check(not ns.CatByKey("mining"), "Mining wordt niet vanzelf aangemaakt bij openen en bankbezoek")
click("Decide later")
check(not ns.CatByKey("mining"), "uitstellen maakt geen beroepsgroep aan")
job = nil
for _,action in ipairs({"Decide later","X","Escape"}) do
  ns.CS().materialLater.materialRole = nil -- onafhankelijke keuze per proef
  login(false); open()
  local f = CarefreeBagMaterials
  check(visible() and f.question == "materialRole", "vraag bij openen voor " .. action)
  if action == "X" then
    for _, b in ipairs(ALLFRAMES) do
      if b.parent == f and b.__kind == "Button" and b:GetText() == "" and b:GetScript("OnClick") then b:Fire("OnClick"); break end
    end
  elseif action == "Escape" then
    for _,name in ipairs(UISpecialFrames) do if _G[name] then _G[name]:Hide() end end
  else click(action) end
  check(not visible() and sec(1) == "prof", "uitgesteld zonder indeling")
  ns.main:Hide(); open(); event("PLAYER_ENTERING_WORLD",false,false); event("PLAYER_REGEN_ENABLED")
  check(not visible(), "niet bij opnieuw openen of zonewissel")
  login(true); open(); check(not visible(), "uitstel blijft na reload")
  clock = clock + days - 1
  login(false); open(); check(not visible(), "stil vóór drie dagen na " .. action)
  clock = clock + 1
  login(false); open(); check((not not visible()) == (action == "Decide later"), "na drie dagen: " .. action)
end
ns.CS().materialLater.materialRole = nil
job=1
login(false); open()
local f = CarefreeBagMaterials
check(f.question == 186, "vraag voor het beroep")
check(f.titleIcon.file == 123456 and not f.titleBorder:IsShown(), "beroepsicoon van WoW zonder kwaliteitsrand")
local lines = {}
function GameTooltip:AddLine(text) lines[#lines+1] = text end
local first = f.buttons[1]
check(first:GetWidth() < 300 and first:GetWidth() == f.buttons[4]:GetWidth(), "even brede compacte knoppen")
first:Fire("OnEnter")
check(#lines == 2 and lines[2]:find("Mining") and not lines[2]:find("existing"), "alleen uitleg van de aangewezen knop")
SHIFT=true; event("MODIFIER_STATE_CHANGED","LSHIFT",1)
check(not f.help and #lines == 2, "Shift verandert niets")
SHIFT=false; event("MODIFIER_STATE_CHANGED","LSHIFT",0)
first:Fire("OnLeave")
check(not GameTooltip:IsShown(), "uitleg verdwijnt bij verlaten")
click("Decide later")
ns.main:Hide(); open()
check(f.question == "materialRole" and f.rows.body2:GetText():find("3 tradeable"), "alleen overige materialen tellen mee")
click("Leave uncategorized")
check(sec(2) == "other" and sec(1) == "prof" and not visible(), "uitstel en Other onafhankelijk")
clock = clock + days
login(false); open(); click("Create a new group")
check(sec(2) == "other" and not visible(), "Other blijft na login")
BAGS[0][3]={itemID=9001,count=1}; BAGS[0][4]={itemID=9002,count=1}
ns.DB.boeMail = "Jaina Frostwolf"
ns.main:Hide(); open()
check(not visible() and sec(3) == "boe", "bestaande BoE-postregel gaat voor")
ns.DB.boeMail = ""
ns.main:Hide(); open()
check(visible() and CarefreeBagMaterials.rows.body2:GetText():find("1 green"), "alleen onbruikbare uitrusting")
check(CarefreeBagMaterials.titleIcon.file == 98765 and CarefreeBagMaterials.titleBorder:IsShown(), "groene rand om een echt voorgesteld voorwerp")
click("Decide later")
ns.main:Hide(); open(); check(not visible(), "BoE ook uitstelbaar")
clock = clock + days
login(false); open()
ns.DB.chars["Thrall Stormrage-"] = { snap = { name="Thrall Stormrage" } }
click("Mail to Alt"); CarefreeBagMaterials.pick:Fire("OnClick")
for _, entry in ipairs(MENU) do if entry.text == "Thrall Stormrage" then entry.fn() end end
click("Save")
check(ns.CatByKey(sec(3)).greenRole == "bank" and ns.MailMode(sec(3)) == "manual", "eigen postkeuze voor BoE")
check(sec(4) == "boe" and not ns.MailTarget(item(4)), "mogelijke upgrade beschermd")
local wand = item(3)
wand.classID, wand.subclassID, wand.equipLoc = 2, 19, "INVTYPE_RANGEDRIGHT"
check(ns.SectionOf(wand) == "boe", "toverstaf blijft bij de magiër")
function UnitClass() return "Warrior","WARRIOR" end
check(ns.MailTarget(wand) and sec(3) == "boe", "krijger kan plaat dragen maar geen toverstaf")
function UnitClass() return "Mage","MAGE" end
ns.Assign()[9001] = "other"
check(sec(3) == "other" and not ns.MailTarget(item(3)), "handmatig blijft leidend")
MY_SURNAME="Stormrage"
login(false); open(); click("Leave uncategorized"); click("Sell on the AH"); click("Sell on the AH")
check(sec(1) == "other" and sec(2) == sec(3) and ns.CatByKey(sec(3)).greenRole == "ah", "alt kiest gezamenlijke AH-groep")
check(not ns.MailTarget(item(3)) and not ns.DB.lastError, "geen automatische post en geen fout")
MY_SURNAME="Windrunner"
login(false); open(); click("Leave uncategorized"); click("Leave uncategorized"); click("Leave uncategorized")
login(false); open()
check(not visible() and sec(3) == "other" and sec(4) == "boe", "Other blijft ook voor groene BoE na opnieuw inloggen")

-- Update met eigen indeling en een tweede karakter met dezelfde voornaam.
MY_SURNAME="Frostwolf"
local own = {assign={[2770]="prof"}}
local alt = {materialLater={[186]=true}}
CarefreeBagDB = {lang="en", chars={["Thrall Frostwolf-"]=own, ["Thrall Stormrage-"]=alt}}
login(false); open()
check(ns.CS()==own and not visible() and not alt.materialIntroDone, "eigen indeling blijft stil en alt ongemoeid")
local skin
function GetProfessions() return 186, skin end
function GetProfessionInfo(i) return i==186 and "Mining" or "Skinning",123456,3,300,nil,nil,i end
skin=393
event("SKILL_LINES_CHANGED")
check(visible() and CarefreeBagMaterials.question==393, "nieuw geleerd beroep krijgt wel een voorstel")
ns.main:Hide(); open()
check(visible(), "tas sluiten is geen definitieve afwijzing")
CarefreeBagMaterials:Hide()
clock = clock + days
login(false); open()
check(not visible() and own.assign[2770]=="prof", "afwijzen blijft stil en behoudt indeling")
MY_SURNAME="Stormrage"
skin=nil
login(false); open()
check(ns.CS()==alt and visible() and CarefreeBagMaterials.question=="materialRole", "oude uitgestelde Mining blijft stil zonder andere vragen op alt te blokkeren")
