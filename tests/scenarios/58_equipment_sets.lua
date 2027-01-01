-- flavors: classic retail forever
ITEMS[4000] = {name="Moon Ring", quality=0, stack=1, icon=1, price=10}
BAGS[0] = {n=5, {itemID=4000,count=1}, {itemID=4000,count=1}}
local loc = 101
C_EquipmentSet = {
  GetEquipmentSetIDs=function() return {1,2} end,
  GetEquipmentSetInfo=function(id) return id == 1 and "Tank" or "DPS" end,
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
assert(b.setShield:IsShown() and not b.setGuard:IsShown())
local tip
ns.SetTooltip({AddLine=function(_,text) tip=text end}, b)
assert(tip=="Equipment set: Tank, DPS",tostring(tip))
MerchantFrame:Show(); event("MERCHANT_SHOW")
assert(#SOLD==1 and BAGS[0][1] and not BAGS[0][2], "Auto Sell verkoopt alleen de kopie")
assert(b.setGuard:IsShown())
b.setGuard:Fire("OnClick")
StaticPopupDialogs.CAREFREEBAG_SET.OnCancel()
assert(b.setGuard:IsShown())
b.setGuard:Fire("OnClick")
StaticPopupDialogs.CAREFREEBAG_SET.OnAccept()
assert(not b.setGuard:IsShown())
b:Fire("PostClick")
assert(b.setGuard:IsShown())
MerchantFrame:Hide(); event("MERCHANT_CLOSED")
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
  _G[frame]:Hide()
end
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
assert(not b.setShield:IsShown() and not b.setGuard:IsShown())
assert(not CarefreeBagDB.lastError,tostring(CarefreeBagDB.lastError))
print("ok  equipment sets")
