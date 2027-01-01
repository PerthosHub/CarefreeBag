-- De Equipment Manager kiest het exemplaar. Nooit alle kopieën van een item-ID markeren.
local ADDON, ns = ...
local T, api = ns.T, C_EquipmentSet
local slots, previous, marked = {}, {}, {}
local dirty, pending, counted, unavailable, picked = true

local function Record(action, item)
	ns.Log("equipment: " .. action .. " " .. item.name .. " / " .. item.sets)
	ns.StatsGear(action, item.name, item.sets)
end

local function Location(loc)
	if EquipmentManager_GetLocationData then return EquipmentManager_GetLocationData(loc) end
	local player, bank, bags, slot, bag, legacyBag = EquipmentManager_UnpackLocation(loc)
	if type(slot) == "boolean" then slot, bag = bag, legacyBag end
	return { isPlayer = player, isBank = bank, isBags = bags, slot = slot, bag = bag }
end

local function Read()
	local bags, current = {}, {}
	for _, id in ipairs(api.GetEquipmentSetIDs()) do
		local name = api.GetEquipmentSetInfo(id)
		local locations = api.GetItemLocations(id)
		if not name or not locations then return end
		if not counted and ns.DB.statsShare then ns.StatsCount("gearActive"); counted = true end
		for slot, loc in pairs(locations) do
			local key = id .. "/" .. slot
			if loc == -1 then
				current[key] = false
			elseif loc > 1 then
				local d = Location(loc)
				if not d then return end
				if d.isBank or d.isAccountBank then
					current[key] = false
				elseif d.isBags then
					local info = C_Container.GetContainerItemInfo(d.bag, d.slot)
					if not info then return end
					local index = d.bag .. "/" .. d.slot
					local item = bags[index] or { id = info.itemID, name = (info.hyperlink or ""):match("%[(.-)%]") or tostring(info.itemID) }
					item.sets = item.sets and (item.sets .. ", " .. name) or name
					bags[index], current[key] = item, item
				elseif d.isPlayer then
					local link = GetInventoryItemLink("player", d.slot)
					if link then current[key] = { name = link:match("%[(.-)%]") or link, sets = name } end
				end
			end
		end
	end
	return bags, current
end

local function Scan()
	if not api or not api.GetEquipmentSetIDs or not (EquipmentManager_GetLocationData or EquipmentManager_UnpackLocation) then
		ns.Note("equipment", "equipment manager unavailable")
		dirty = false
		return
	end
	local ok, bags, current = pcall(Read)
	dirty = false
	if not ok or not bags then
		if not unavailable then ns.StatsCount("gearScanFailed") end
		unavailable = true
		ns.Note("equipment", "scan unavailable: " .. tostring(bags))
		return
	end
	slots, unavailable = bags, false
	return current
end

local function Find(bag, slot, id)
	if dirty then Scan() end
	local item = slots[bag .. "/" .. slot]
	if item and item.id == id then return item end
end

function ns.SetProtected(e, action)
	local item = Find(e.bag, e.slot, e.itemID)
	if item and action then Record(action, item) end
	-- Bij een mislukte scan geen uitrusting automatisch verkopen of verplaatsen.
	if unavailable and (not e.info or (e.equipLoc and e.equipLoc ~= "") or e.classID == 2 or e.classID == 4) then return true end
	return item ~= nil
end

local function Check()
	pending = nil
	if not ns.DB.enabled or CursorHasItem() then return end
	local retry = unavailable
	local current = Scan()
	if not current then return end
	if retry then ns.Refresh(); ns.MiniRefresh() end
	local seen = {}
	for key, item in pairs(previous) do
		if item and current[key] == false and not seen[item] then
			seen[item] = true
			Record("Missing", item)
			if ns.DB.setWarnings ~= false then
				ns.Print(T("No longer equipped or in your bags: %s (%s)"):format(item.name, item.sets))
			end
		end
	end
	previous = current
end

local contexts = { MerchantFrame = "Vendor", BankFrame = "Bank", GuildBankFrame = "GuildBank",
	TradeFrame = "Trade", AuctionHouseFrame = "Auction", AuctionFrame = "Auction", MailFrame = "Mail" }
local function Context()
	if SpellIsTargeting and SpellIsTargeting() then return "Spell" end
	for frame, action in pairs(contexts) do
		if _G[frame] and _G[frame]:IsShown() then return action end
	end
	if ns.bankOpen then return "Bank" end
end

-- WoW voert de oorspronkelijke klik zelf uit. Geen beschermde scripts overschrijven of naspelen.
local function Update(b)
	local action = Context()
	b.setGuard:SetShown(b.setItem ~= nil and ns.DB.setWarnings ~= false and action ~= nil
		and b.setAllowed ~= action and not CursorHasItem() and not (b.overlay and b.overlay:IsShown()))
end

local function Reset(b)
	b.setAllowed = nil
	Update(b)
end

local function Pickup(b, button)
	if button == "LeftButton" and not CursorHasItem() then picked = b.setItem end
end

-- WoW heeft hier al een bevestigingsvenster. Toon de set erbij in de chat.
ns.OnEvent("DELETE_ITEM_CONFIRM", "equipment", function(_, name)
	if picked and picked.name == name and ns.DB.enabled and ns.DB.setWarnings ~= false then
		Record("DestroyAsk", picked)
		ns.Print(name .. " — " .. T("Equipment set: %s"):format(picked.sets))
	end
end)

local function Ask(b)
	local item, action = b.setItem, Context()
	if not item or not action then Reset(b); return end
	Record(action .. "Ask", item)
	StaticPopupDialogs.CAREFREEBAG_SET = {
		text = T("%s belongs to %s. Allow the next click on this item?"),
		button1 = T("Continue"), button2 = CANCEL or T("Cancel"), timeout = 0, hideOnEscape = true,
		OnAccept = function()
			if b.setItem ~= item or Context() ~= action then return end
			Record(action .. "Allow", item)
			b.setAllowed = action
			Update(b)
			C_Timer.After(8, function() Reset(b) end)
		end,
		OnCancel = function() Record(action .. "Cancel", item) end,
	}
	StaticPopup_Show("CAREFREEBAG_SET", item.name, item.sets)
end

function ns.SetBadge(b, g)
	local e = g.rep
	local item = Find(e.bag, e.slot, e.itemID)
	if not item and not b.setGuard then return end
	if not b.setGuard then
		local icon = b:CreateTexture(nil, "OVERLAY", nil, 6)
		if not pcall(icon.SetAtlas, icon, "roleicon-tiny-tank") then icon:SetTexture("Interface\\Icons\\INV_Shield_04") end
		icon:SetSize(12, 12)
		icon:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 1, 1)
		icon:SetVertexColor(0.55, 0.88, 1)
		b.setShield = icon
		local guard = CreateFrame("Button", nil, b)
		guard:SetAllPoints(b)
		guard:RegisterForClicks("AnyUp")
		guard:RegisterForDrag("LeftButton")
		if guard.SetMouseMotionEnabled then guard:SetMouseMotionEnabled(false) end
		guard:SetScript("OnClick", function() Ask(b) end)
		guard:SetScript("OnDragStart", function() Ask(b) end)
		b.setGuard = guard
		b:HookScript("PreClick", Pickup)
		b:HookScript("OnDragStart", function() picked = b.setItem end)
		b:HookScript("PostClick", Reset)
		b:HookScript("OnDragStart", Reset)
		b:HookScript("OnHide", Reset)
	end
	if item ~= b.setItem then b.setAllowed = nil end
	b.setItem, marked[b] = item, item and true
	b.setShield:SetShown(item ~= nil)
	Update(b)
end

function ns.SetTooltip(tt, owner)
	if owner.setItem then tt:AddLine(T("Equipment set: %s"):format(owner.setItem.sets), 0.55, 0.88, 1, true) end
end

function ns.UpdateSetGuards()
	for b in pairs(marked) do Update(b) end
end

for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "EQUIPMENT_SETS_CHANGED", "BAG_UPDATE_DELAYED",
	"PLAYER_EQUIPMENT_CHANGED", "EQUIPMENT_SWAP_FINISHED", "CURSOR_CHANGED" }) do
	ns.OnEvent(event, "equipment", function()
		if not api then return end
		if event == "CURSOR_CHANGED" then
			ns.UpdateSetGuards()
			if CursorHasItem() then return end
			picked = nil
		end
		dirty = true
		if event == "EQUIPMENT_SETS_CHANGED" then ns.Refresh(); ns.MiniRefresh() end
		if not pending then pending = true; C_Timer.After(0.45, Check) end
	end)
end
for _, event in ipairs({ "MERCHANT_SHOW", "MERCHANT_CLOSED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
	"GUILDBANKFRAME_OPENED", "GUILDBANKFRAME_CLOSED", "TRADE_SHOW", "TRADE_CLOSED", "MAIL_SHOW", "MAIL_CLOSED",
	"AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "AUCTION_SHOW", "AUCTION_CLOSED", "CURRENT_SPELL_CAST_CHANGED" }) do
	ns.OnEvent(event, "equipment", function() C_Timer.After(0, ns.UpdateSetGuards) end)
end
