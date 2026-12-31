local function check(c, msg) if not c then error("MISLUKT: " .. msg, 2) end print("ok  " .. msg) end
-- Quest-items: bij welke quest hoort het (questlog uitlezen), "?" voor items die nergens bij horen,
-- "!" + blauwe gloed + venstertje voor items die een quest starten.
ITEMS = {
  [2589] = { name = "Linen Cloth", quality = 1, stack = 20, bind = 0, icon = 1, price = 10 },
  [5000] = { name = "Kobold Candle", quality = 1, stack = 10, bind = 1, icon = 2, quest = true },
  [5001] = { name = "Scorched Torch", quality = 1, stack = 1, bind = 1, icon = 3, quest = true },
  [5002] = { name = "Old Scrap of Paper", quality = 1, stack = 1, bind = 1, icon = 4, quest = true },
  [5003] = { name = "Dusty Map", quality = 1, stack = 1, bind = 1, icon = 5, starts = 900 },
  [5004] = { name = "Faded Letter", quality = 1, stack = 1, bind = 1, icon = 6, starts = 901 },
  [5005] = { name = "Bloody Note", quality = 1, stack = 1, bind = 1, icon = 7, starts = 902 },
}
BAGS[0] = { n = 16, [1] = { itemID = 2589, count = 5 }, [2] = { itemID = 5000, count = 3 }, [3] = { itemID = 5001, count = 1 },
  [4] = { itemID = 5002, count = 1 }, [5] = { itemID = 5004, count = 1 } }

-- Nagebootst questlog (Classic-manier). Het kopje is dichtgeklapt: de quests zie je dan niet.
QLOG = {
  { title = "Elwynn Forest", header = true, collapsed = true },
  { title = "Candles for Bob", level = 12, questID = 100, obj = { "Kobold Candle: 3/8" }, desc = "Bring me candles." },
  { title = "Burn the Nest", level = 14, questID = 101, obj = { "Nest burned: 0/1" }, desc = "Use the Scorched Torch on the nest." },
}
ACTIVE, DONE = {}, { [901] = true, [903] = true }
ITEMS[5002].starts = 903
local function Visible()
  local v, hide = {}, false
  for _, q in ipairs(QLOG) do
    if q.header then hide = q.collapsed; v[#v + 1] = q elseif not hide then v[#v + 1] = q end
  end
  return v
end
SEL = 0
function GetNumQuestLogEntries() return #Visible() end
function GetQuestLogTitle(i) local q = Visible()[i]; if not q then return nil end
  return q.title, q.level, nil, q.header, q.collapsed, q.complete and 1 or nil, nil, q.questID end
function ExpandQuestHeader() for _, q in ipairs(QLOG) do if q.header then q.collapsed = false end end end
function CollapseQuestHeader(i) local q = Visible()[i]; if q then q.collapsed = true end end
function GetNumQuestLeaderBoards(i) local q = Visible()[i]; return q and q.obj and #q.obj or 0 end
function GetQuestLogLeaderBoard(j, i) local q = Visible()[i]; return q.obj[j], "item", false end
function GetQuestLogSelection() return SEL end
function SelectQuestLogEntry(i) SEL = i end
function GetQuestLogQuestText() local q = Visible()[SEL]; return q and q.desc or "", "" end
function GetQuestDifficultyColor() return { r = 1, g = 1, b = 0 } end
C_QuestLog = { IsQuestFlaggedCompleted = function(id) return DONE[id] end }
function C_Container.GetContainerItemQuestInfo(b, s)
  local it = BAGS[b] and BAGS[b][s]; local d = it and ITEMS[it.itemID]
  if not d then return { isQuestItem = false } end
  return { isQuestItem = d.quest or false, questID = d.starts, isActive = d.starts and ACTIVE[d.starts] or false }
end
-- Beveiligde knop: attributen onthouden.
local realCF = CreateFrame
function CreateFrame(...) local o = realCF(...); o.attrs = {}; o.SetAttribute = function(self, k, v) self.attrs[k] = v end; return o end

local NS = {}
LoadAddon(NS)
local function E(ev, ...) DRIVER:Fire("OnEvent", ev, ...); RunTimers() end
local function QE(ev, a1) NS.questEvents:Fire("OnEvent", ev, a1); RunTimers() end
CarefreeBagDB = { lang = "en" }
E("ADDON_LOADED", "CarefreeBag"); E("PLAYER_LOGIN"); RunTimers()
QE("PLAYER_ENTERING_WORLD")
PressKey("B"); RunTimers()
check(CarefreeBagFrame:IsShown(), "tassen open")

local function Btn(id)
  for _, f in ipairs(ALLFRAMES) do if f.isCarefreeItem and f.shown and f.group and f.group.itemID == id then return f end end
end
local function Tip(id, short)
  local prev = SHIFT; SHIFT = not short
  local b = Btn(id)
  local lines = {}
  GameTooltip.AddLine = function(_, t) lines[#lines + 1] = t end
  GameTooltip.GetOwner = function() return b end
  GameTooltip.GetItem = function() return nil, "|Hitem:" .. id .. "|h" end
  POSTCALL(GameTooltip)
  SHIFT = prev
  return table.concat(lines, "\n")
end

check(Btn(5000) and Btn(5000).questKind == "active", "Kobold Candle hoort bij een quest (ook onder een dichtgeklapt kopje)")
check(QLOG[1].collapsed == true, "kopje daarna weer dichtgeklapt")
check(SEL == 0, "gekozen quest in het questlog teruggezet")
SHIFT = true
E("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
check(Btn(5000).questClick:IsShown() and not Btn(2589).questClick:IsShown(), "Shift activeert alleen questacties")
Btn(5000).questClick:Fire("OnClick", "RightButton")
check(#MENU == 5 and MENU[2].text:find("Candles for Bob") and MENU[3].text:find("Wowhead") and MENU[5].text == "Always keep", "actief: quest, opzoeken en bewaren")
MENU[2].fn()
check(SEL == 2, "opent de juiste quest onder een ingeklapte kop")
local selected, opened
local originalBuild, originalMap = GetBuildInfo, C_Map
GetBuildInfo = function() return "Forever", "", "", 16001 end
C_QuestLog.SetSelectedQuest = function(q) selected = q end
C_QuestLog.GetQuestUiMapID = function(q) return q + 20 end
C_Map = { OpenWorldMap = function(map) opened, selected = map, 101 end }
do
  local details
  QuestMapFrame_OpenToQuestDetails = function(id) details = id end
  MENU[2].fn()
  check(details == 100 and not opened, "Forever opent direct de gekozen quest, niet alleen de zonekaart")
  Btn(5001).questClick:Fire("OnClick", "RightButton")
  MENU[2].fn()
  check(details == 101 and not opened, "ander item opent zijn eigen quest")
  Btn(5000).questClick:Fire("OnClick", "RightButton")
  QuestMapFrame_OpenToQuestDetails = nil
  QuestMapFrame_ShowQuestDetails = function(id) details = id end
  MENU[2].fn()
  check(details == 100 and selected == 100 and opened == 120, "kaart mag de gekozen quest niet overschrijven")
  QuestMapFrame_ShowQuestDetails = function() error("unsupported") end
  MENU[2].fn()
  check(selected == 100 and table.concat(NS.DB.log, "\n"):find("quest details unavailable: 100", 1, true), "afwijkende kaartfunctie geeft alleen een logregel")
  QuestMapFrame_ShowQuestDetails = nil
end
MENU[2].fn()
check(selected == 100 and opened == 120, "Forever selecteert quest en opent de kaart")
C_QuestLog.SetSelectedQuest, C_QuestLog.GetQuestUiMapID = nil, nil
GetBuildInfo, C_Map = originalBuild, originalMap
SEL = 0; QLOG[1].collapsed = true
Btn(5002).questClick:Fire("OnClick", "RightButton")
check(MENU[2].text:find("Wowhead") and MENU[#MENU].text == "Destroy", "restje heeft dezelfde opties als bij inloggen")
SHIFT = false
E("MODIFIER_STATE_CHANGED", "LSHIFT", 0)
check(not Btn(5000).questClick:IsShown(), "na Shift weer normale bediening")
check(Tip(5000, true):find("Shift + right-click: quest options.", 1, true) and not Tip(5000, true):find("Progress"), "korte hint zonder Shift")
check(Tip(5002, true):find("Shift + right-click", 1, true) and not Tip(5002, true):find("quest chain"), "extra uitleg pas na Shift")
local t = Tip(5000)
check(t:find("For the quest", 1, true) and t:find("[12] Candles for Bob", 1, true), "tooltip: questnaam met level")
check(t:find("Progress: 3/8", 1, true), "tooltip: voortgang 3/8")
-- kleur zoals Blizzards questlog: level zegt geel, Blizzard zegt groen (1) = groen
GetQuestDifficultyColor = function() return { r = 1, g = 0.82, b = 0 } end
C_PlayerInfo = { GetContentDifficultyQuestForPlayer = function(id) return id == 100 and 1 or nil end }
check(Tip(5000):find("|cff3fbf3f[12] Candles for Bob", 1, true), "tooltip: questkleur van Blizzard (groen), niet levelkleur")
GetQuestDifficultyColor, C_PlayerInfo = nil, nil
-- voortgang verandert vlak na het uitlezen: toch bijgewerkt
QLOG[2].obj[1] = "Kobold Candle: 4/8"
QE("UNIT_QUEST_LOG_CHANGED", "target")
check(Tip(5000):find("Progress: 3/8", 1, true), "questlog van een ander: niet opnieuw uitgelezen")
QE("UNIT_QUEST_LOG_CHANGED", "player")
check(Tip(5000):find("Progress: 4/8", 1, true), "eigen questlog veranderd: voortgang 4/8")
check(Btn(5001).questKind == "active" and Tip(5001):find("Burn the Nest", 1, true), "Scorched Torch: gevonden via de questtekst")
check(Btn(5002).questKind == "done", "Old Scrap of Paper: quest al ingeleverd")
check(not Btn(5002).cfbQuest.icon:IsShown() and Btn(5002).cfbQuest.border2:IsShown(), "  ... met dubbele oranje rand, zonder vraagteken")
t = Tip(5002)
check(t:find("already did", 1, true), "tooltip: quest al gedaan")
check(not t:find("Alt-click", 1, true), "tooltip: geen Alt-klik-trucjes meer")
check(Btn(5002).cfbQuest.border:IsShown() and Btn(5002).desat == true, "restje: oranje rand en grijs icoon")
E("ITEM_LOCK_CHANGED", 0, 4)
check(Btn(5002).desat and Btn(5002).cfbQuest.border:IsShown(), "ontgrendelen behoudt grijs icoon en oranje rand")
local miniItem = CreateFrame("ItemButton")
miniItem.isMini = true
NS.QuestMark(miniItem, Btn(5002).group)
check(not miniItem.cfbQuest.border:IsShown() and not miniItem.cfbQuest.border2:IsShown() and not miniItem.desat, "Recent loot: restje zonder oranje randen of grijs icoon")
check(not Btn(5000).cfbQuest.border:IsShown() and not Btn(5000).desat, "lopende quest: geen oranje rand")
-- Alt-klik doet niets meer (geen trucjes om te onthouden)
function IsAltKeyDown() return true end
Btn(5002):Fire("PreClick", "LeftButton"); RunTimers()
check(not (CFC().questKeep and CFC().questKeep[5002]), "Alt-klik: niets")
function IsAltKeyDown() return false end
-- De herinneringen blijven beschikbaar bij het inloggen.
LEVEL = 20
function UnitLevel() return LEVEL end
function GetMaxPlayerLevel() return 60 end
local function QuestHeader()
  for _, f in ipairs(ALLFRAMES) do if f.sort and f.key == "quest" and f.shown then return f end end
end
local function Row(id)
  for _, r in ipairs(NS.QuestReminderRows()) do if r.shown and r.item and r.item.itemID == id then return r end end
end
-- Via de door Blizzard opgebouwde menuknoppen, ook als de rij opnieuw gebruikt is.
local function Click(id, label)
  local r = assert(Row(id), "geen rij voor " .. id)
  MENU = nil
  r.opt:Fire("OnClick")
  for _, c in ipairs(assert(MENU, "menu niet geopend")) do
    if c.kind == "button" and c.text == NS.T(label) then c.fn(); return end
  end
  error("menuoptie ontbreekt: " .. label .. " voor " .. id)
end
local hq = QuestHeader()
check(hq and not hq.quest, "geen knop of teller in de Quest-kop")
NS.ShowQuestReminders(true); RunTimers()
check(CarefreeBagQuestReminder and CarefreeBagQuestReminder:IsShown(), "herinneringen geopend")
check(Row(5002) and Row(5004) and not Row(5000), "lijstje: alleen de restjes")
-- Always keep, en via hetzelfde lijstje weer terug
check(not Row(5002).main and not Row(5002).name:GetText():find("no value"), "alleen menu, geen no value")
Row(5002).opt:Fire("OnClick")
local texts = {}; for _, c in ipairs(MENU) do texts[#texts + 1] = c.text end
texts = table.concat(texts, ", ")
check(texts == "Look up on Wowhead, Ask Google AI, Remind me next login, Remind in 3 days, Always keep, Move to bank, Destroy", "menu: de andere keuzes: " .. texts)
Click(5002, "Always keep"); RunTimers()
check(CFC().questKeep and CFC().questKeep[5002], "Always keep: onthouden (per karakter)")
check(Btn(5002).questKind == "kept" and not Btn(5002).cfbQuest.border:IsShown() and not Btn(5002).desat, "gehouden: geen markering meer")
check(Tip(5002):find("You always keep this item", 1, true), "tooltip: je houdt dit altijd")
check(Row(5002) and Row(5002).opt:IsShown(), "terugdraaien via menu")
Click(5002, "Remind me"); RunTimers()
check(not CFC().questKeep[5002] and Btn(5002).questKind == "done", "Remind me: weer een restje")
-- Next level, en weer terug
NS.QuestSetSnooze(5002, true); NS.QuestReminderFill(); RunTimers()
check(CFC().questSnooze and CFC().questSnooze[5002] == 20 and not CFC().questKeep[5002], "Next level: uitgesteld tot level 21 (per karakter)")
check(Btn(5002).questKind == "snoozed" and not Btn(5002).cfbQuest.border:IsShown(), "uitgesteld: geen oranje rand")
check(Tip(5002):find("level 21", 1, true), "tooltip: herinnering op level 21")
check(Row(5002) and Row(5002).name:GetText():find("from level 21", 1, true), "lijstje: from level 21")
Click(5002, "Remind me"); RunTimers()
check(not CFC().questSnooze[5002] and Btn(5002).questKind == "done", "Remind me: meteen weer herinneren")
NS.QuestSetSnooze(5002, true); NS.QuestReminderFill(); RunTimers()
LEVEL = 21
NS.Refresh(); RunTimers()
check(Btn(5002).questKind == "done" and not CFC().questSnooze[5002], "level hoger: weer een restje")
LEVEL = 60
NS.QuestReminderFill()
Row(5002).opt:Fire("OnClick")
local hasNext = false; for _, c in ipairs(MENU) do if c.text == "Remind me next level" then hasNext = true end end
check(Row(5002) and not hasNext and not CarefreeBagQuestReminder.snoozeAll, "max level: geen Next level")
LEVEL = 20
CarefreeBagQuestReminder:Hide(); RunTimers()
check(Btn(5004).questKind == "done" and Tip(5004):find("already did", 1, true), "Faded Letter: quest al gedaan")
check(not Btn(2589).questKind and not Tip(2589):find("uest"), "Linen Cloth: geen quest-regels (wel de uitleg van Shift + muiswiel)")
check(not (CarefreeBagQuestPopup and CarefreeBagQuestPopup:IsShown()), "geen venstertje bij inloggen")

-- Dusty Map geloot: venstertje + blauwe gloed
BAGS[0][6] = { itemID = 5003, count = 1 }
E("BAG_UPDATE_DELAYED"); QE("BAG_UPDATE_DELAYED")
check(CarefreeBagQuestPopup and CarefreeBagQuestPopup:IsShown(), "venstertje: quest gevonden")
local start = CarefreeBagQuestStartButton
check(start.attrs.type == "item" and start.attrs.item == "item:5003", "knop gebruikt de Dusty Map (op itemID, ook als hij verschuift)")
local b = Btn(5003)
check(b.questKind == "start" and b.cfbQuest.glow:IsShown(), "Dusty Map knippert blauw in de tas")
check(Tip(5003):find("Starts a quest", 1, true), "tooltip: start een quest")
-- Later: venster weg, gloed blijft, niet opnieuw vragen
NS.QuestStartPopup().later:Fire("OnClick"); RunTimers()
check(not CarefreeBagQuestPopup:IsShown(), "Later: venster weg")
QE("BAG_UPDATE_DELAYED")
check(not CarefreeBagQuestPopup:IsShown(), "Later: niet opnieuw gevraagd")
check(Btn(5003).cfbQuest.glow:IsShown(), "Later: blijft knipperen")
-- quest geaccepteerd: gloed weg
ACTIVE[900] = true
table.insert(QLOG, { title = "Treasure Hunt", level = 10, questID = 900, obj = { "Find the chest: 0/1" }, desc = "Follow the map." })
QE("QUEST_ACCEPTED", 900)
check(Btn(5003).questKind == "active" and not Btn(5003).cfbQuest.glow:IsShown(), "quest geaccepteerd: niet meer knipperen")

-- In gevecht geloot: pas na het gevecht het venster
COMBAT = true
BAGS[0][7] = { itemID = 5005, count = 1 }
QE("BAG_UPDATE_DELAYED")
check(not CarefreeBagQuestPopup:IsShown(), "in gevecht: nog geen venster")
COMBAT = nil
QE("PLAYER_REGEN_ENABLED")
check(CarefreeBagQuestPopup:IsShown() and start.attrs.item == "item:5005", "na het gevecht: venster voor Bloody Note")
-- gevecht begint terwijl het venster open is: even weg, daarna terug
QE("PLAYER_REGEN_DISABLED")
check(not CarefreeBagQuestPopup:IsShown(), "gevecht begint: venster weg")
QE("PLAYER_REGEN_ENABLED")
check(CarefreeBagQuestPopup:IsShown(), "gevecht voorbij: venster terug")
-- Start quest: bij indrukken nog niet dicht (anders mist de knop het loslaten), bij loslaten wel
start:Fire("PostClick", "LeftButton", true); RunTimers()
check(CarefreeBagQuestPopup:IsShown(), "Start quest ingedrukt: venster blijft nog even")
start:Fire("PostClick", "LeftButton", false); RunTimers()
check(not CarefreeBagQuestPopup:IsShown(), "Start quest: venster weg")

local calls = {}
NS.StatsQuest = function(action, id, onlyItem)
  local key = tostring(action) .. (onlyItem and tostring(id) or "")
  calls[key] = (calls[key] or 0) + 1
end
-- Bij inloggen: lijstje met restjes (Old Scrap of Paper en Faded Letter)
check(not CarefreeBagQuestReminder:IsShown(), "geen lijstje bij laadscherm/reload")
QE("PLAYER_ENTERING_WORLD", true)
check(CarefreeBagQuestReminder and CarefreeBagQuestReminder:IsShown(), "inloggen: lijstje met restjes")
local rows = NS.QuestReminderRows()
local ids = {}
for _, r in ipairs(rows) do if r.shown and r.item then ids[r.item.itemID] = r end end
check(ids[5002] and ids[5004] and not ids[5000] and not ids[5005], "lijstje: alleen de restjes")
NS.QuestReminderFill()
check(calls.open == 1 and calls["2"] == 1 and calls.shown == 2, "één keer geteld na opnieuw tekenen")
Click(5004, "Always keep"); RunTimers()
check(CFC().questKeep[5004], "Always keep in het lijstje: onthouden")
local left = 0
for _, r in ipairs(rows) do if r.shown and r.item then left = left + 1 end end
check(left == 1 and CarefreeBagQuestReminder:IsShown(), "lijstje: nog 1 over")
CarefreeBagQuestReminder.later:Fire("OnClick")
check(not CarefreeBagQuestReminder:IsShown() and not CFC().questKeep[5002], "Remind me later: dicht, niets onthouden")
-- Alleen zichtbare items negeren, oranje rand behouden, opnieuw vinden herstelt de melding.
NS.QuestReminderLogin(); RunTimers()
CarefreeBagQuestReminder.never:Fire("OnClick")
check(calls.never == 1 and calls.never5002 == 1 and calls.later == 1 and calls.keep == 1, "keuzes per knop en item")
check(CFC().questMuted[5002] and not CFC().questMuted[5004] and #NS.QuestLeftovers() == 0, "alleen getoonde items")
check(Btn(5002).cfbQuest.border:IsShown() and #NS.QuestLeftovers(true) == 2, "oranje en intern bereikbaar")
NS.ShowQuestReminders(true)
CarefreeBagQuestReminder.later:Fire("OnClick")
check(not CFC().questMuted[5002] and CFC().questKeep[5004], "volgende login herstelt alleen restjes, niet Always keep")
NS.QuestReminderLogin(); RunTimers()
CarefreeBagQuestReminder.never:Fire("OnClick")
BAGS[0][4] = nil; E("BAG_UPDATE_DELAYED")
BAGS[0][4] = { itemID = 5002, count = 1 }; E("BAG_UPDATE_DELAYED")
check(#NS.QuestLeftovers() == 1, "opnieuw gevonden")
NS.QuestReminderLogin(); RunTimers()
local reminder = CarefreeBagQuestReminder
Click(5002, "Move to bank")
check(reminder.confirmRoute:IsShown() and reminder.text:GetText():find("Enable To Bank"), "bankvraag in het questvenster")
check(not NS.On("toBank") and not CFC().assign[5002], "bank wacht op toestemming")
reminder.confirmRoute:Fire("OnClick")
check(NS.On("toBank") and NS.BankAuto() and CFC().assign[5002] == "toBank" and not Row(5002), "naar bank")

ITEMS[5006] = { name = "Gnoll Paw", quality = 1, stack = 10, bind = 1, icon = 8, quest = true, price = 7 }
ITEMS[5007] = { name = "Torn Page", quality = 1, stack = 1, bind = 1, icon = 9, quest = true }
ITEMS[5008] = { name = "Odd Rock", quality = 1, stack = 1, bind = 1, icon = 10, quest = true }
for id = 5006, 5008 do ITEMS[id].starts = 903 end
BAGS[0][8] = { itemID = 5006, count = 2 }; BAGS[0][9] = { itemID = 5007, count = 1 }; BAGS[0][10] = { itemID = 5008, count = 1 }
E("BAG_UPDATE_DELAYED"); QE("BAG_UPDATE_DELAYED"); RunTimers()
CarefreeBagQuestReminder:Show(); NS.QuestReminderFill()
check(Row(5006) and Row(5006).name:GetText():find("14c", 1, true), "waarde van de hele stapel")
function GetBuildInfo() return "1.60.1", "1", "", 16001 end
function GetProfessions() return 1, nil, 3 end
function GetProfessionInfo(i) return i == 1 and "Mining" or "Cooking", nil, 123 end
Click(5006, "Look up on Wowhead")
check(CarefreeBagQuestLink.edit:GetText() == "https://www.wowhead.com/forever/item=5006", "Wowhead Forever")
function GetLocale() return "enUS" end
CarefreeBagDB.lang = "nl"
Click(5006, "Ask Google AI")
check(CarefreeBagQuestLink.question:find("In English"), "standaard taal van WoW")
CarefreeBagDB.lang = "en"
SlashCmdList.CAREFREEBAG(""); RunTimers()
check(not CarefreeBagConfig.colsLabel and CarefreeBagConfig.miniLabel, "alleen de kolomregel weg")
CarefreeBagConfig.aiLanguage:Fire("OnClick")
for _, entry in ipairs(MENU) do if entry.text == "Nederlands" then entry.fn() end end
check(CarefreeBagDB.aiLang == "nl" and CarefreeBagDB.lang == "en", "alleen de AI-taal gewijzigd")
CarefreeBagConfig:Hide()
Click(5006, "Ask Google AI")
check(CarefreeBagQuestLink.question:find("maximaal 50 woorden"), "leesbare vraag met limiet")
local link = CarefreeBagQuestLink
local url, compact = link.edit:GetText(), link:GetHeight()
check(link.edit == link.single and not link.scroll:IsShown() and link.toggle:IsShown(), "link op één regel")
local prev, tooltip = GameTooltip.AddLine, {}
GameTooltip.AddLine = function(_, line) tooltip[#tooltip+1] = line end
link.hover:Fire("OnEnter")
link.hover:Fire("OnLeave")
GameTooltip.AddLine = prev
check(tooltip[1] == "AI prompt" and tooltip[2] == link.question, "vraag bij aanwijzen titel")
link.toggle:Fire("OnClick")
check(link.scroll:IsShown() and link:GetHeight() > compact and link.edit:GetText() == url, "volledige link uitgeklapt")
link.toggle:Fire("OnClick")
check(link:GetHeight() == compact and link.edit:GetText() == url, "ingeklapt zelfde adres")
check(url:find("udm=50",1,true) and url:find("Nederlands") and url:find("5006") and url:find("Mining%%20123") and url:find("Cooking") and not url:find("Thrall"), "Nederlandse AI-vraag met beroepen")
CarefreeBagDB.lang = "en"
link.toggle:Fire("OnClick")
link:Hide()
Click(5006, "Sell at vendor")
check(not CarefreeBagDB.autoSell and not CFC().assign[5006], "wacht op verkooptoestemming")
check(reminder.text:GetText():find("Enable Auto Sell") and reminder.cancelRoute:IsShown(), "verkoopvraag zichtbaar")
reminder.cancelRoute:Fire("OnClick")
check(Row(5006) and not CarefreeBagDB.autoSell and not CFC().assign[5006], "verkoop annuleren laat item staan")
Click(5006, "Sell at vendor")
reminder.confirmRoute:Fire("OnClick"); RunTimers()
check(CFC().assign[5006] == "grey" and not Row(5006), "Auto Sell: in de groep Auto Sell, weg uit het lijstje")
DELETED = {}
function DeleteCursorItem() DELETED[#DELETED + 1] = CURSOR and CURSOR.itemID; CURSOR = nil end
Click(5007, "Destroy")
check(POPUPS[#POPUPS].which == "CAREFREEBAG_DESTROY" and #DELETED == 0, "Destroy: eerst een vraag, nog niets weg")
local dialog = StaticPopupDialogs.CAREFREEBAG_DESTROY
check(dialog.button2 == "Cancel", "weggooien kan geannuleerd worden")
if dialog.OnCancel then dialog.OnCancel(nil, POPUPS[#POPUPS].data) end
check(#DELETED == 0 and Row(5007) and BAGS[0][9].itemID == 5007, "annuleren bewaart het item")
Click(5007, "Destroy")
StaticPopupDialogs.CAREFREEBAG_DESTROY.OnAccept(nil, POPUPS[#POPUPS].data); RunTimers()
check(DELETED[1] == 5007 and BAGS[0][9] == nil and not Row(5007), "ja: weggegooid, weg uit het lijstje")
Click(5008, "Remind me next login"); RunTimers()
check(calls.ai == 2 and calls.wow == 1 and calls.bank == 1 and calls.sell == 2 and calls.destroy == 2 and calls.login == 1, "alle keuzes geteld")
check(not Row(5008) and #NS.QuestLeftovers() == 0 and #NS.QuestLeftovers(true) > 0, "volgende login: nu niet meer in het lijstje (intern nog wel)")
NS.ShowQuestReminders(true)
CarefreeBagQuestReminder.why = "X button"; CarefreeBagQuestReminder:Hide()
NS.ShowQuestReminders(true)
CarefreeBagQuestReminder:Hide()
check(calls.close == 1 and calls.escape == 1, "kruisje en Escape apart")
local now = 1800000000
function GetServerTime() return now end
NS.ShowQuestReminders(true)
Click(5008, "Remind in 3 days")
check(not Row(5008) and CFC().questMuted[5008] == now + 259200, "3 dagen uitgesteld")
if CarefreeBagQuestReminder:IsShown() then CarefreeBagQuestReminder:Hide() end
NS.ShowQuestReminders(true)
check(Row(5008).name:GetText():find("Reminder after"), "intern nog zichtbaar")
CarefreeBagQuestReminder:Hide()
now = now + 259199
NS.QuestReminderLogin()
now = now + 6
RunTimers()
check(not CarefreeBagQuestReminder:IsShown(), "vóór 72 uur geen melding")
now = now + 86401
E("BAG_UPDATE_DELAYED")
check(not CarefreeBagQuestReminder:IsShown(), "geen onderbreking tijdens spelen")
NS.QuestReminderLogin(); RunTimers()
check(Row(5008) and CarefreeBagQuestReminder:IsShown() and not CFC().questMuted[5008], "eerste login na 3 dagen")
local message
local oldPrint = NS.Print
NS.Print = function(msg) message = msg end
-- Forever bij inloggen: geen realm, oude lege sleutel en een echte sleutel.
local chars, own, original = NS.DB.chars, NS.CharEntry(), NS.charKey
local prefix = NS.MyFullName() .. "-"
chars[original] = nil
chars[prefix], chars[prefix .. "Realm1"], chars[prefix .. "Realm2"] = {}, own, {}
NS.charKey, NS.charKeyUnsure, NS.charKeyTime = nil, true, nil
NS.DB.lastRealm = "Realm1"
Click(5008, "Move to bank")
check(NS.charKeyUnsure and not own.assign[5008] and message:find("Could not assign"), "geen bankkeuze bij twee mogelijke realms")
chars[prefix .. "Realm2"] = nil
Click(5008, "Move to bank")
check(own.assign[5008] == "toBank" and NS.charKeyUnsure, "bank werkt zonder realm bij één bekende volledige naam")
chars[prefix], chars[prefix .. "Realm1"] = nil, nil
chars[original], NS.charKey, NS.charKeyUnsure, NS.DB.lastRealm = own, original, false, nil
check(CFC().assign[5008] == "toBank" and message:find("when you open the bank"), "actieve bankregel geeft meteen uitleg")
NS.SetBankAuto(false)
NS.ShowQuestReminders(true)
Click(5008, "Move to bank")
reminder.cancelRoute:Fire("OnClick")
check(not NS.BankAuto() and Row(5008) and not reminder.confirmRoute:IsShown(), "annuleren laat de bank uit")
Click(5008, "Move to bank")
CFC().stock[5008] = 1
reminder.confirmRoute:Fire("OnClick")
check(not NS.BankAuto() and message:find("Could not assign"), "nieuwe voorraadregel blokkeert met uitleg")
NS.Print = oldPrint
-- Nieuwe sessie met dezelfde opgeslagen karaktergegevens en het oudere menu.
CFC().stock[5008] = nil
CFC().assign[5008] = nil
NS.QuestReminderFill()
Click(5008, "Remind me next login")
reminder:Hide()
NS = LoadAddon({})
E("ADDON_LOADED", "CarefreeBag"); E("PLAYER_LOGIN")
MenuUtil = nil
QE("PLAYER_ENTERING_WORLD", true)
check(Row(5008) and not Row(5004), "nieuwe sessie: opnieuw herinneren, altijd gehouden item blijft weg")
Row(5008).opt:Fire("OnClick")
for _, b in ipairs(CarefreeBagChoiceMenu.buttons) do
  if b:IsShown() and b.label:GetText() == "Remind in 3 days" then b:Fire("OnClick"); break end
end
check(CFC().questMuted[5008] == now + 259200 and not Row(5008), "ouder menu: drie dagen uitstellen")

-- #35: de terugkeerstap noemt het item nergens.
PressKey("B"); RunTimers()
ITEMS[12813] = { name = "Flask of Mystery Goo", quality = 1, stack = 1, bind = 1, icon = 11, quest = true }
BAGS[0][11] = { itemID = 12813, count = 1 }
table.insert(QLOG, { title = "Mystery Goo", questID = 999, level = 50, complete = true,
  desc = "Report back to Donova Snowden with your findings." })
E("BAG_UPDATE_DELAYED"); QE("QUEST_ACCEPTED", 999)
local flask = Btn(12813)
check(flask.questKind == "unknown" and not flask.desat and not flask.cfbQuest.border:IsShown(), "onbekend blijft in kleur")
check(Tip(12813):find("Quest unknown") and Tip(12813, true):find("Quest unknown"), "twijfel in beide tooltips")
for _, item in ipairs(NS.QuestLeftovers(true)) do check(item.itemID ~= 12813, "geen onbekend item in de lijst") end
for _, option in ipairs(NS.QuestBagChoices(flask.group.rep, { kind = "unknown" })) do
  check(option.text ~= "Destroy" and option.text ~= "Move to bank", "beschermd menu")
end
function GetQuestLogSpecialItemInfo(i)
  if Visible()[i].questID == 999 then return "|Hitem:12813:0|h[Flask of Mystery Goo]|h" end
end
QE("QUEST_WATCH_UPDATE")
check(flask.questKind == "active" and NS.QuestState(0, 11, 12813, nil, true).quest.questID == 999
  and CFC().questLinks[999][12813], "speciaal item op ID gekoppeld")
GetQuestLogSpecialItemInfo = nil
QE("UNIT_QUEST_LOG_CHANGED", "player")
check(flask.questKind == "active", "koppeling behouden bij terugkeer")
NS = LoadAddon({})
E("ADDON_LOADED", "CarefreeBag"); E("PLAYER_LOGIN"); QE("PLAYER_ENTERING_WORLD", true)
local function FlaskState() return NS.QuestState(0, 11, 12813, nil, true) end
check(FlaskState().quest.questID == 999, "ook na opnieuw inloggen gekoppeld")
table.remove(QLOG); QE("QUEST_REMOVED", 999)
check(not CFC().questLinks[999] and FlaskState().kind == "unknown", "koppeling vervalt als quest verdwijnt")
check(CarefreeBagDB.lastError == nil, "geen fout: " .. tostring(CarefreeBagDB.lastError))
