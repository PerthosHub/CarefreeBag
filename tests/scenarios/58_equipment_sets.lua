-- flavors: classic retail forever
ITEMS[4000] = {name="Moon Ring", quality=0, stack=1, icon=1, price=10, class=4}
BAGS[0] = {n=5, {itemID=4000,count=1}, {itemID=4000,count=1}}
local loc = 101
C_EquipmentSet = {
  GetEquipmentSetIDs=function() return {1,2} end,
  GetEquipmentSetInfo=function(id) return id == 1 and "Tank" or "DPS", 100+id end,
  GetItemLocations=function() if loc then return {[11]=loc, [12]=-1, [1]=0} end end,
}
function EquipmentManager_GetLocationData(n)
  return {isBags=n==101, bag=0, slot=1, isBank=n==201, isPlayer=n==301}
end
function GetInventoryItemLink() return "[Moon Ring]" end
CarefreeBagDB = {lang="en", autoSell=true, autoSellAsked=true, statsShare=false}
local ns = LoadAddon({})
local function event(ev, ...) DRIVER:Fire("OnEvent",ev,...); RunTimers() end
event("ADDON_LOADED","CarefreeBag"); event("PLAYER_LOGIN")
local function warnings()
  local n = 0
  for _, line in ipairs(LOG) do if line:find("No longer equipped") then n=n+1 end end
  return n
end
local items = ns.Scan()
assert(ns.SetProtected(items[1]) and not ns.SetProtected(items[2]), "precies het juiste exemplaar")
local b = CreateFrame("Button")
ns.SetBadge(b, {rep=items[1]})
assert(not b.setShield and not b.setGuard:IsShown())
local tt=CreateFrame("Frame","TestTip")
function tt:NumLines() return 3 end
function tt:AddLine() error("dubbele regel") end
TestTipTextLeft2=tt:CreateFontString()
TestTipTextLeft2:SetText("Durability: 42 / 50")
TestTipTextLeft3=tt:CreateFontString()
TestTipTextLeft3:SetText("|cffffd100Equipment Sets:|r Tank, DPS")
ns.SetTooltip(tt,b); ns.SetTooltip(tt,b)
local tip=TestTipTextLeft3:GetText()
assert(tip:find("roleicon%-tiny%-tank") and tip:find("|cff8ce0ffEquipment Sets:") and tip:find("|T101:16:16|t |cffffd100Tank") and tip:find("|T102:16:16|t |cffffd100DPS"),tip)
MerchantFrame:Show(); event("MERCHANT_SHOW")
assert(#SOLD==1 and BAGS[0][1] and not BAGS[0][2], "Auto Sell verkoopt alleen de kopie")
assert(b.setGuard:IsShown())
b.setGuard:Fire("OnClick","RightButton")
local dialog=CarefreeBagSetConfirm
assert(dialog:IsShown() and dialog.accept.text=="Sell anyway" and dialog.body.text:find("belongs to item set:"))
local hover
function GameTooltip:SetHyperlink(link) hover=link end
dialog.link:Fire("OnEnter")
assert(hover==items[1].link and dialog.link.textLabel.text==hover)
dialog.cancel:Fire("OnClick")
assert(#SOLD==1 and not dialog:IsShown())
assert(b.setGuard:IsShown())
b.setGuard:Fire("OnClick","LeftButton")
assert(dialog.accept.text=="Continue")
dialog.accept:Fire("OnClick")
assert(CURSOR and CURSOR.itemID==4000)
C_Container.PickupContainerItem(0,1)
assert(#SOLD==1,"links is geen verkoop")
b.setGuard:Fire("OnClick","RightButton")
local ring=BAGS[0][1]
BAGS[0][1]=nil
dialog.accept:Fire("OnClick")
assert(#SOLD==1,"verplaatst item nooit verkopen")
BAGS[0][1]=ring
b.setGuard:Fire("OnClick","RightButton")
dialog.accept:Fire("OnClick")
assert(#SOLD==2 and not BAGS[0][1] and b.setGuard:IsShown())
BAGS[0][1]=ring
MerchantFrame:Hide(); event("MERCHANT_CLOSED")
MailFrame:Show(); SendMailFrame:Show(); ns.UpdateSetGuards()
b.setGuard:Fire("OnClick","RightButton")
assert(dialog.accept.text=="Attach to mail")
dialog.accept:Fire("OnClick")
assert(ATTACHED[1]==ring and not BAGS[0][1],"alleen bijvoegen")
MailFrame:Hide(); SendMailFrame:Hide()
BAGS[0][1]=ring
BankFrame=CreateFrame("Frame"); BAGS[-1]={n=4}; ns.UpdateSetGuards()
b.setGuard:Fire("OnClick","RightButton")
assert(dialog.accept.text=="Move to bank")
dialog.accept:Fire("OnClick")
assert(BAGS[-1][1]==ring and not BAGS[0][1],"verplaats naar bank")
BankFrame:Hide(); BAGS[0][1]=ring; BAGS[-1][1]=nil
b:Fire("PreClick","LeftButton")
CURSOR=BAGS[0][1]
event("DELETE_ITEM_CONFIRM","Moon Ring")
assert(table.concat(LOG):find("Moon Ring .- Equipment set: Tank, DPS"),"set bij vernietigen")
CURSOR=nil; event("CURSOR_CHANGED")
loc=nil; event("BAG_UPDATE_DELAYED")
assert(ns.SetProtected(items[1]) and warnings()==0, "tijdelijk geen gegevens")
loc=101; event("BAG_UPDATE_DELAYED")
SpellIsTargeting=function() return true end
event("CURRENT_SPELL_CAST_CHANGED")
assert(b.setGuard:IsShown())
SpellIsTargeting=nil
for _, frame in ipairs({"TradeFrame","GuildBankFrame","BankFrame","MailFrame","AuctionHouseFrame"}) do
  _G[frame]=CreateFrame("Frame")
  ns.UpdateSetGuards(); assert(b.setGuard:IsShown(),frame)
  b.setGuard:Fire("OnClick","RightButton")
  assert(dialog:IsShown() and dialog.accept.text~="Sell anyway")
  _G[frame]:Hide()
  ns.UpdateSetGuards(); assert(not dialog:IsShown(),"sluit met bijbehorend venster")
end
TradeFrame:Show()
function GetTradePlayerItemInfo(i) if i==1 then return "occupied" end end
local traded
function ClickTradeButton(i) traded=i; CURSOR=nil end
ns.UpdateSetGuards(); b.setGuard:Fire("OnClick","RightButton")
assert(dialog.accept.text=="Add to trade")
dialog.accept:Fire("OnClick")
assert(traded==2 and not BAGS[0][1])
TradeFrame:Hide(); BAGS[0][1]=ring
GuildBankFrame:Show(); ns.UpdateSetGuards(); b.setGuard:Fire("OnClick","RightButton")
assert(dialog.accept.text=="Move to guild bank")
dialog.accept:Fire("OnClick")
assert(not b.setGuard:IsShown() and BAGS[0][1]==ring,"handmatige vervolgstap")
RunTimers(); assert(b.setGuard:IsShown(),"weer beschermd")
GuildBankFrame:Hide()
loc=301; event("PLAYER_EQUIPMENT_CHANGED")
loc=101; event("BAG_UPDATE_DELAYED")
assert(warnings()==0,"wisselen zonder waarschuwing")
loc=201; event("BAG_UPDATE_DELAYED"); event("BAG_UPDATE_DELAYED")
assert(warnings()==1,"bank eenmalig ondanks twee sets")
loc=101; event("BAG_UPDATE_DELAYED")
loc=-1; event("BAG_UPDATE_DELAYED")
assert(warnings()==2,"opnieuw na terugkeer")
CarefreeBagDB.setWarnings=false
loc=101; event("BAG_UPDATE_DELAYED")
assert(ns.SetProtected(items[1]))
MerchantFrame:Show(); event("MERCHANT_SHOW")
assert(not b.setGuard:IsShown() and BAGS[0][1], "zonder meldingen blijft Auto Sell veilig")
MerchantFrame:Hide()
loc=-1; event("BAG_UPDATE_DELAYED")
assert(warnings()==2 and not CarefreeBagDB.stats)
ns.SetBadge(b,{rep=items[2]})
assert(not b.setShield and not b.setGuard:IsShown())
assert(not CarefreeBagDB.lastError,tostring(CarefreeBagDB.lastError))
loc=101
EquipmentManager_GetLocationData=nil
event("BAG_UPDATE_DELAYED")
assert(ns.SetProtected(items[1]),"geen helper, geen automatische verkoop van uitrusting")
function EquipmentManager_UnpackLocation() return false,false,true,false,1,0 end
event("BAG_UPDATE_DELAYED")
assert(ns.SetProtected(items[1]) and not ns.SetProtected(items[2]),"oude locatiegegevens")
print("ok  equipment sets")
