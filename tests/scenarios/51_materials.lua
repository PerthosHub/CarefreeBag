local function check(ok, msg) assert(ok, "MISLUKT: " .. msg); print("ok  " .. msg) end
local jobs, rank = nil, 1
local names = { [186]="Mining", [393]="Skinning", [164]="Blacksmithing", [333]="Enchanting" }
function GetProfessions()
  if jobs then return jobs[1], jobs[2], nil, nil, nil end
end
function GetProfessionInfo(i) return names[i], nil, rank, 300, nil, nil, i end
BAGS[0] = { n = 8 }
for i, id in ipairs({2770,2840,2318,10940,6948,9999}) do
  ITEMS[id] = { name = tostring(id), class = 7, quality = 1, bind = 0, stack = 20 }
  BAGS[0][i] = { itemID = id, count = 2 }
end
local function event(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
local ns = LoadAddon({})
event("ADDON_LOADED", "CarefreeBag"); event("PLAYER_LOGIN")
NOW = NOW + 7200
PressKey("B"); RunTimers()
local ch = ns.CS()
local function item(i) return ns.Scan()[i] end
local function sec(i) return ns.SectionOf(item(i)) end
local function choose(a,b)
  jobs = {a,b}
  event("SKILL_LINES_CHANGED")
end
local function visible() return CarefreeBagMaterials and CarefreeBagMaterials:IsShown() end
local function button(text)
  for k, b in pairs(CarefreeBagMaterials.rows) do
    if k:match("^button") and b:IsShown() and b:GetText():find(text,1,true) then b:Fire("OnClick"); RunTimers(); return end
  end
  error("missing " .. text)
end
local function pick(text)
  for _, o in ipairs(MENU) do if o.text == text then o.fn(); RunTimers(); return end end
  error("menu " .. text)
end
check(not visible() and sec(1) == "prof", "lege API geeft geen voorstel")
choose(999)
check(not visible(), "onbekend beroep")
choose()
check(visible(), "bevestigd geen beroepen")
ns.DB.chars["Thrall Stormrage-"] = { snap = { name = "Thrall Stormrage" } }
ns.DB.chars["Jaina Frostwolf-"] = { snap = { name = "Jaina Frostwolf" } }
button("Mail to Alt")
CarefreeBagMaterials.pick:Fire("OnClick"); pick("Thrall Stormrage")
local rows = CarefreeBagMaterials.rows
local a, s = rows.check4, rows.check5
local function toggle(b) b:SetChecked(not b:GetChecked()); b:Fire("OnClick") end
check(not a:GetChecked() and not s:GetChecked(), "nieuw adres handmatig")
toggle(s); toggle(s)
check(a:GetChecked() and not s:GetChecked(), "verzenden uit laat bijvoegen aan")
toggle(s); toggle(a)
check(not s:GetChecked(), "bijvoegen uit stopt verzenden")
toggle(s); button("Save")
local bank = ns.CatByKey(sec(1))
check(bank.materialRole == "bank" and ns.MailMode(bank.key) == "send" and ns.MailTarget(item(1)), "expliciete toestemming voor bankalt")
ns.EditAlt(bank); CarefreeBagMaterials.pick:Fire("OnClick"); pick("Jaina Frostwolf"); button("Cancel")
check(ns.MailRecipient(bank.key) == "Thrall Stormrage" and ns.MailMode(bank.key) == "send", "annuleren behoudt adres en toestemming")
ns.EditAlt(bank); CarefreeBagMaterials.pick:Fire("OnClick"); pick("Jaina Frostwolf"); button("Save")
check(ns.MailMode(bank.key) == "manual", "geen toestemming overgenomen")
check(sec(5) == "prof" and sec(6) == "prof", "Hearthstone en onbekend blijven staan")
function GetNumQuestLogEntries() return 1 end
function GetQuestLogTitle() return "Copper", 5, nil, false, false, false, nil, 99 end
function GetNumQuestLeaderBoards() return 1 end
function GetQuestLogLeaderBoard() return "2770: 2/8", "item", false end
ns.QuestDirty()
check(sec(1) == "prof" and not ns.MailTarget(item(1)), "actief questdoel zonder questvlag")
function GetNumQuestLogEntries() return 0 end
ns.QuestDirty()
for k, v in pairs({ bound=true, quest=true, bindType=2, quality=2, equipLoc="INVTYPE_HEAD", classID=0, bindKnown=false }) do
  local e = item(1); e[k] = v
  check(ns.SectionOf(e) ~= bank.key and not ns.MailTarget(e), "beschermd: " .. k)
end
ns.Assign()[2770] = "other"
check(sec(1) == "other" and not ns.MailTarget(item(1)), "handmatig wint")
ns.Assign()[2770] = nil
local prof = ns.CatByKey("prof")
prof.mailTo = "Thrall Stormrage"
check(sec(1) == "prof" and ns.MailTarget(item(1)), "bestaande postregel wint")
prof.mailTo = nil
local gathering = { key="gathering", name="Gathering", mailTo="Thrall Stormrage", mailMode="send" }
table.insert(ch.cats, gathering)
choose(186,393)
local savedProfessions = GetProfessions
GetProfessions = nil
event("SKILL_LINES_CHANGED")
check(not visible() and sec(1) == "prof", "weggevallen API sluit de vraag en herstelt algemene indeling")
GetProfessions = savedProfessions
event("SKILL_LINES_CHANGED")
check(visible(), "dezelfde beroepen opnieuw beschikbaar")
for i = 1,2 do button("Use an existing group"); button("Gathering") end
check(sec(1) == "gathering" and sec(3) == "gathering" and not ns.MailTarget(item(1)), "gedeelde groep start geen post")
ns.SetMailMode("gathering", "attach")
check(ns.MailTarget(item(1)) and ns.MailTarget(item(3)), "later bewust post voor de hele groep aangezet")
ns.SetMailRecipient("gathering", "Jaina Frostwolf")
check(not ns.MailTarget(item(1)) and ns.MailMode("gathering") == "manual", "geen toestemming naar nieuw adres")
rank = 2; event("SKILL_LINES_CHANGED")
check(not visible(), "geen vraag bij hoger niveau")
choose(186,164); button("Create a new group")
check(sec(1) == "gathering" and ns.CatByKey(sec(2)).name == "Blacksmithing", "erts en staven apart")
choose(333); button("Create a new group")
check(ns.CatByKey(sec(4)).name == "Enchanting", "eigen groep voor Enchanting")
jobs = nil; event("SKILL_LINES_CHANGED")
check(sec(1) == "prof" and not ns.MailTarget(item(1)), "ontbrekende gegevens stoppen voorstellen")
ns.main:Hide()
MY_SURNAME = "Stormrage"
jobs = {}
ns = LoadAddon({})
event("ADDON_LOADED", "CarefreeBag"); event("PLAYER_LOGIN")
PressKey("B"); RunTimers()
button("Sell on the AH")
check(ns.CatByKey(sec(1)).materialRole == "ah" and not ns.MailTarget(item(1)), "alt met dezelfde voornaam kiest AH zonder post")
local ah = sec(1)
ns.SetMailRecipient(ah, "Thrall Frostwolf")
ns.SetMailMode(ah, "attach")
check(ns.MailTarget(item(1)) and ns.MailMode(ah) == "attach", "post na uitdrukkelijke keuze bij de AH-groep")
choose(333); button("Leave uncategorized")
check(sec(4) == "other" and not visible(), "bewust naar Other voor eigen materialen")
check(not ns.DB.lastError, "geen addonfout")
