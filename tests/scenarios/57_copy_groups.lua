-- flavors: classic retail forever
local id = 16735
ITEMS[id] = {name="Bracers of Valor", quality=3, stack=1, icon=1, class=4}
BAGS[0] = {n=5, {itemID=id,count=1,guid="A"}, {itemID=id,count=1,guid="B"}}
ItemLocation = {CreateFromBagAndSlot=function(_,bag,slot) return BAGS[bag][slot] end}
function C_Item.GetItemGUID(location) return location.guid end
local info = C_Container.GetContainerItemInfo
function C_Container.GetContainerItemInfo(bag,slot)
  local item = info(bag,slot)
  if item then item.isLocked = CURSOR == BAGS[bag][slot] end
  return item
end
CarefreeBagDB = {lang="en", fixedOn={toBank=true,grey=true}}
local ns = LoadAddon({})
local function event(ev, ...) DRIVER:Fire("OnEvent",ev,...); RunTimers() end
event("ADDON_LOADED","CarefreeBag"); event("PLAYER_LOGIN")
ns.Assign()[id] = "other"
ns.ShowMain(); RunTimers()
local function drop(slot, group)
  CURSOR = BAGS[0][slot]
  ns.DropOn(group); RunTimers()
  assert(not CURSOR)
end
local function groups(a,b)
  local items = ns.Scan()
  assert(ns.SectionOf(items[1]) == a and ns.SectionOf(items[2]) == b, a.." / "..b)
end
drop(2,"toBank")
groups("other","toBank")
ITEMS[99] = {name="Test",quality=1,stack=1,icon=2}
BAGS[0][3] = {itemID=99,count=1,guid="C"}
ns.Assign()[99] = "toBank"
event("BAG_UPDATE_DELAYED")
for _,f in ipairs(ALLFRAMES) do
  if f.isCarefreeItem and f.shown and f.group and f.group.itemID == 99 then
    CURSOR = BAGS[0][2]
    f:Fire("OnReceiveDrag"); RunTimers()
    break
  end
end
assert(ns.CS().sort.toBank == "manual" and not CURSOR)
print("ok  reorder uses the dragged copy")
CURSOR,BAGS[0][2] = BAGS[0][2],nil
event("BAG_UPDATE_DELAYED")
ns.DropOn("grey"); RunTimers()
groups("other","grey")
assert(ns.Assign()[id] == "other")
print("ok  return from bank updates only the stored copy")
drop(2,"toBank")
drop(1,"grey")
groups("grey","toBank")
BAGS[0][1],BAGS[0][2] = BAGS[0][2],BAGS[0][1]
event("BAG_UPDATE_DELAYED")
groups("toBank","grey")
MY_SURNAME = "Bankalt"; ns.charKey = nil
assert(not ns.AssignedGroup(ns.Scan()[1]))
MY_SURNAME = nil; ns.charKey = nil
groups("toBank","grey")
print("ok  identical gear keeps separate groups across bag slots and characters")
ITEMS[id].price=100
MerchantFrame:Show()
ns.SellStart(true)
assert(ns.SellBusy())
local queued=ns.Scan()[2]
BAGS[0][1],BAGS[0][2]=BAGS[0][2],BAGS[0][1]
assert(not ns.CurrentEntry(queued))
RunTimers()
assert(#SOLD==0 and BAGS[0][2].guid=="B")
BAGS[0][1],BAGS[0][2]=BAGS[0][2],BAGS[0][1]
MerchantFrame:Hide()
print("ok  queued sale skips an identical replacement")

-- De twee polsbanden uit de log, op een client zonder GUID.
ns.Assign()[id] = "grey"
C_Item.GetItemGUID = function() error("unavailable") end
event("BAG_UPDATE_DELAYED")
groups("other","other")
drop(2,"toBank")
assert(ns.Assign()[id] == "grey")
print("ok  missing GUID does not activate old sell rule or move both copies")
ns.Assign()[id] = "other"
C_Item.GetItemGUID = nil
local original = C_Container.GetContainerItemInfo
function C_Container.GetContainerItemInfo(bag,slot)
  local item = original(bag,slot)
  if item and slot == 1 then item.hyperlink = item.hyperlink:gsub("16735", "16735:8734") end
  return item
end
event("BAG_UPDATE_DELAYED")
drop(2,"toBank")
groups("other","toBank")
print("ok  different enchants without GUID")
ns.Assign()[id]="grey"
function C_Item.GetItemGUID(location) return "restored-"..location.guid end
groups("grey","toBank")
print("ok  link rule survives restored GUID")
