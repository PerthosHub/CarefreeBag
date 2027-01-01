-- De Equipment Manager kiest het exemplaar. Nooit alle kopieën van een item-ID markeren.
local ADDON, ns = ...
local T, api = ns.T, C_EquipmentSet
local slots, previous, marked = {}, {}, {}
local dirty, pending, counted, unavailable, picked = true
local shield = "|A:roleicon-tiny-tank:16:16|a "
local blue = "|cff8ce0ff"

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
		if not (EquipmentManager_GetLocationData or EquipmentManager_UnpackLocation) then return end
		local name, icon = api.GetEquipmentSetInfo(id)
		if issecretvalue and (issecretvalue(name) or issecretvalue(icon)) then return end
		local locations = api.GetItemLocations(id)
		if not name or not locations then return end
		if not counted and ns.DB.statsShare then ns.StatsCount("gearActive"); counted = true end
		for slot, loc in pairs(locations) do
			if issecretvalue and issecretvalue(loc) then return end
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
					if not info or (issecretvalue and issecretvalue(info.hyperlink)) then return end
					local index = d.bag .. "/" .. d.slot
					local item = bags[index] or { id = info.itemID, name = (info.hyperlink or ""):match("%[(.-)%]") or tostring(info.itemID) }
					item.sets = item.sets and (item.sets .. ", " .. name) or name
					local label = (icon and ("|T" .. icon .. ":16:16|t ") or "") .. "|cffffd100" .. name .. "|r"
					item.labels = item.labels and (item.labels .. " · " .. label) or label
					item.bag, item.slot, item.link = d.bag, d.slot, info.hyperlink
					item.copy = ns.EquipmentCopyKey(d.bag, d.slot, info.hyperlink, info.itemID)
					bags[index], current[key] = item, item
				elseif d.isPlayer then
					local link = GetInventoryItemLink("player", d.slot)
					if issecretvalue and issecretvalue(link) then return end
					if link then current[key] = { name = link:match("%[(.-)%]") or link, sets = name } end
				end
			end
		end
	end
	return bags, current
end

local function Scan()
	if not api or not api.GetEquipmentSetIDs then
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

-- De originele WoW-knop blijft intact voor gewone klikken en slepen.
local function Update(b)
	local action = Context()
	if b.setAllowed ~= action then b.setAllowed = nil end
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

local popup
local function Dialog()
	local f = ns.NewWindow("CarefreeBagSetConfirm", nil, 390, 180, 0.9)
	f:SetFrameStrata("DIALOG")
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 100)
	local function Line(parent, font)
		local text = parent:CreateFontString(nil, "OVERLAY", font)
		text:SetWidth(338)
		return text
	end
	f.title = Line(f, "GameFontNormalLarge")
	f.title:SetPoint("TOP", 0, -23)
	f.link = CreateFrame("Button", nil, f)
	f.link:SetPoint("TOP", f.title, "BOTTOM", 0, -12)
	f.link.textLabel = Line(f.link, "GameFontHighlight")
	f.link.textLabel:SetPoint("CENTER")
	f.link:SetScript("OnEnter", function(self)
		local item = self.setItem
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if item.link then GameTooltip:SetHyperlink(item.link) else GameTooltip:SetBagItem(item.bag, item.slot) end
		GameTooltip:Show()
	end)
	f.link:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.link:SetScript("OnClick", function(self)
		if IsShiftKeyDown() and ChatEdit_InsertLink and self.setItem.link then ChatEdit_InsertLink(self.setItem.link) end
	end)
	f.body = Line(f, "GameFontHighlight")
	f.body:SetPoint("TOP", f.link, "BOTTOM", 0, -3)
	f.accept = ns.MakeButton(f, "", 190)
	f.accept:SetPoint("BOTTOMLEFT", 28, 22)
	f.cancel = ns.MakeButton(f, CANCEL or T("Cancel"), 136)
	f.cancel:SetPoint("BOTTOMRIGHT", -28, 22)
	f.cancel:SetScript("OnClick", function() f:Hide() end)
	f:SetScript("OnHide", function()
		if GameTooltip:IsOwned(f.link) then GameTooltip:Hide() end
		if f.action then Record(f.action .. "Cancel", f.link.setItem) end
		f.action = nil
	end)
	return f
end

-- Alleen het gekozen item verplaatsen. Geen post versturen of handel afronden.
local function Execute(action, item)
	if action == "Vendor" then
		C_Container.UseContainerItem(item.bag, item.slot)
		return true
	end
	local put
	if action == "Bank" then
		local spot = ns.BankSpot(item.id)
		if spot then put = function() C_Container.PickupContainerItem(spot.bag, spot.slot) end end
	elseif action == "Mail" and SendMailFrame and SendMailFrame:IsShown() and not ns.mail.busy then
		put = ClickSendMailItemButton
	elseif action == "Trade" and ClickTradeButton and GetTradePlayerItemInfo then
		for i = 1, MAX_TRADABLE_ITEMS or 6 do
			if not GetTradePlayerItemInfo(i) then put = function() ClickTradeButton(i) end; break end
		end
	elseif action == "Auction" and AuctionFrameAuctions and AuctionFrameAuctions:IsShown() then
		put = ClickAuctionSellItemButton
	end
	if not put then return false end
	C_Container.PickupContainerItem(item.bag, item.slot)
	if not CursorHasItem() then return false end
	local ok = pcall(put)
	if CursorHasItem() then ClearCursor(); return false end
	return ok
end

local function Ask(b, button)
	local item, action = b.setItem, Context()
	if not item or not action then Reset(b); return end
	local labels = {
		Vendor = { T("Sell this item?"), T("Sell anyway") },
		Bank = { T("Move this item to your bank?"), T("Move to bank") },
		GuildBank = { T("Move this item to the guild bank?"), T("Move to guild bank") },
		Mail = { T("Attach this item to your mail?"), T("Attach to mail") },
		Trade = { T("Add this item to the trade?"), T("Add to trade") },
		Auction = { T("Select this item for auction?"), T("Select for auction") },
		Spell = { T("Use this spell on the item?"), T("Continue") },
	}
	-- Links en slepen kiezen nog geen bestemming. Nooit daardoor een verkoop starten.
	local direct = button == "RightButton" or action == "Spell"
	local label = direct and labels[action] or { T("Pick up this item?"), T("Continue") }
	popup = popup or Dialog()
	local f = popup
	f:Hide()
	Record(action .. "Ask", item)
	f.action, f.link.setItem = action, item
	f.title:SetText(shield .. blue .. T("Equipment Set Protection") .. "|r")
	f.link.textLabel:SetText(item.link or ("[" .. item.name .. "]"))
	f.link:SetSize(338, f.link.textLabel:GetStringHeight() + 4)
	f.body:SetText(T("belongs to item set:") .. "\n" .. item.labels .. "\n\n" .. label[1])
	f:SetHeight(108 + f.title:GetStringHeight() + f.link:GetHeight() + f.body:GetStringHeight())
	f.accept:SetText(label[2])
	f.accept:SetScript("OnClick", function()
		f.action = nil
		f:Hide()
		local info = C_Container.GetContainerItemInfo(item.bag, item.slot)
		local current = Scan() and Find(item.bag, item.slot, item.id)
		if not current or current.sets ~= item.sets or current.copy ~= item.copy
			or Context() ~= action or CursorHasItem() or not info or info.isLocked or info.itemID ~= item.id
			or (issecretvalue and issecretvalue(info.hyperlink)) or info.hyperlink ~= item.link
			or not b.setItem or b.setItem.bag ~= item.bag or b.setItem.slot ~= item.slot then
			Record(action .. "Changed", item)
			return
		end
		Record(action .. "Allow", item)
		if not direct then
			picked = item
			C_Container.PickupContainerItem(item.bag, item.slot)
			return
		end
		local ok, done = pcall(Execute, action, item)
		if ok and done then return end
		Record(action .. "Retry", item)
		ns.Print(T("Click or drag the item again within 8 seconds."))
		b.setAllowed = action
		Update(b)
		C_Timer.After(8, function() Reset(b) end)
	end)
	f:Show()
end

function ns.SetBadge(b, g)
	local e = g.rep
	local item = Find(e.bag, e.slot, e.itemID)
	if not item and not b.setGuard then return end
	if not b.setGuard then
		local guard = CreateFrame("Button", nil, b)
		guard:SetAllPoints(b)
		guard:RegisterForClicks("AnyUp")
		guard:RegisterForDrag("LeftButton")
		if guard.SetMouseMotionEnabled then guard:SetMouseMotionEnabled(false) end
		guard:SetScript("OnClick", function(_, button) Ask(b, button) end)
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
	Update(b)
end

function ns.SetTooltip(tt, owner)
	local item = owner.setItem
	if not item then return end
	local label = T("Equipment Sets:")
	local text = shield .. blue .. label .. "|r " .. item.labels
	-- Blizzard schrijft deze regel in de clienttaal, ook als CarefreeBag een andere taal heeft.
	local prefix = (EQUIPMENT_SETS or ""):match("^[^:%%]+")
	for i = 2, tt:NumLines() do
		local line = _G[tt:GetName() .. "TextLeft" .. i]
		local s = line and line:GetText()
		if not (issecretvalue and issecretvalue(s)) and s then
			local plain = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
			if s:find(shield, 1, true) == 1 or plain:find("Equipment Sets:", 1, true) == 1
				or (prefix and plain:find(prefix, 1, true) == 1) then
				line:SetText(text)
				return
			end
		end
	end
	tt:AddLine(text, 1, 1, 1, true)
end

function ns.UpdateSetGuards()
	if popup and popup.action and popup.action ~= Context() then popup:Hide() end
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
