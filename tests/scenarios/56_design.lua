-- flavors: classic retail forever
local function check(ok,msg) assert(ok,"MISLUKT: "..msg); print("ok  "..msg) end
UIParent:SetSize(1280,800)
CarefreeBagDB = {lang="en",merge=true}
function C_AddOns.GetAddOnMetadata() return "1.30.0-dev" end
ITEMS[2589]={name="Linen Cloth",quality=1,stack=20,icon=4,class=7,price=1}
BANK_CONTAINER=-1
BAGS[0]={n=6,[1]={itemID=2589,count=20},[2]={itemID=2589,count=20}}
BAGS[-1]={n=6}
local ns=LoadAddon({})
local function event(ev,...) DRIVER:Fire("OnEvent",ev,...); RunTimers() end
event("ADDON_LOADED","CarefreeBag"); event("PLAYER_LOGIN")
ns.ShowMain(); RunTimers()
local function header(key)
  for _,f in ipairs(ns.DragSections()) do if f.sec.key==key then return f.header end end
end
local h=header("prof")
check(h.num:GetText()=="(2)" and header("gear").num:GetText()=="(0)", "40 in twee stacks en lege groep")
h.title:Fire("OnClick","LeftButton"); RunTimers()
check(h.folded and h.num:GetText()=="(2)" and not h.toggle:IsShown(),"titel klapt dicht en behoudt aantal")
h.title:Fire("OnMouseDown","LeftButton")
h.title.holdTimer:Fire("OnUpdate",0.149)
check(not ns.dragKey,"geen sleep voor 150 ms")
h.title.holdTimer:Fire("OnUpdate",0.002)
check(ns.dragKey=="prof" and not h:IsShown(),"opgepakt uit de lijst")
h.title:Fire("OnMouseUp","LeftButton")
h.title:Fire("OnClick","LeftButton")
check(not ns.dragKey and h.folded and h:IsShown(),"vasthouden zonder beweging laat de groep staan")
h.down:Fire("OnClick"); RunTimers()
check(header("prof").up.enabled,"één positie omlaag")
header("prof").up:Fire("OnClick"); RunTimers()
ns.SetMailRecipient("prof","Jaina")
ns.SetMailMode("prof","attach")
ns.SetBankMode("prof","ask")
check(ns.BankMode("prof")=="off" and ns.MailMode("prof")=="attach","geen wijziging voor toestemming")
StaticPopupDialogs.CAREFREEBAG_SWITCH.OnAccept()
check(ns.BankMode("prof")=="ask" and ns.MailMode("prof")=="manual","bevestiging schakelt mail uit")
ns.WithMailMode("prof","send",function() ns.SetMailMode("prof","send") end)
check(ns.BankMode("prof")=="ask" and ns.MailMode("prof")=="manual","annuleren behoudt bank")
event("BANKFRAME_OPENED")
check(StaticPopupDialogs.CAREFREEBAG_TRANSFER and not BAGS[-1][1],"vraagt voor overzetten")
StaticPopupDialogs.CAREFREEBAG_TRANSFER.OnCancel(); RunTimers()
check(not BAGS[-1][1],"weigeren laat alle stacks staan")
event("BANKFRAME_CLOSED"); event("BANKFRAME_OPENED")
StaticPopupDialogs.CAREFREEBAG_TRANSFER.OnAccept()
for i=1,10 do RunTimers() end
check(BAGS[-1][1] and BAGS[-1][2] and not BAGS[0][1],"beide stacks na toestemming")
event("BANKFRAME_CLOSED")
-- Twee exemplaren met hetzelfde ID, alleen de gebonden helm hoort bij Gear.
ITEMS[9001]={name="Helmet",quality=2,stack=1,bind=2,equip="INVTYPE_HEAD",class=4,icon=2}
ns.DB.fixedOn.boe=true
BAGS[0][1]={itemID=9001,count=1}
BAGS[0][2]={itemID=9001,count=1,bound=true}
ns.SetBankMode("gear","ask")
event("BANKFRAME_OPENED")
StaticPopupDialogs.CAREFREEBAG_TRANSFER.OnAccept()
for i=1,10 do RunTimers() end
check(BAGS[0][1] and not BAGS[0][2] and BAGS[-1][3] and BAGS[-1][3].bound,"toestemming voor Gear laat hetzelfde BoE-item in de tas")
event("BANKFRAME_CLOSED")
ns.OpenDev(); RunTimers()
local p=ns.devPanel
check(p and p:IsShown() and CarefreeBagConfig.devButton,"los ontwikkelpaneel")
p.rows[2].slider:Fire("OnValueChanged",170); RunTimers()
check(ns.style.search==170 and ns.DB.devStyle.search==170 and not ns.DB.devRelease,"live zonder release")
p.rows[2].reset:Fire("OnClick"); RunTimers()
check(ns.style.search==220 and not ns.DB.lastError,"herstellen zonder addonfout")
