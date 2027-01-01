-- Eén menu voor de categoriekop en het geminimaliseerde icoon.
local _, ns = ...
local T = ns.T

local function Refresh()
	ns.Refresh()
	ns.RefreshConfig()
end

-- Alleen na bevestiging de andere opdracht en de nieuwe keuze samen wijzigen.
local function ConfirmSwitch(key, message, apply)
	local c = ns.CatByKey(key)
	StaticPopupDialogs["CAREFREEBAG_SWITCH"] = {
		text = message, button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
		OnAccept = function()
			if c and c == ns.CatByKey(key) then apply(); Refresh() end
		end,
	}
	StaticPopup_Show("CAREFREEBAG_SWITCH", c.name)
end

function ns.WithMailMode(key, mode, apply)
	local c = ns.CatByKey(key)
	if c and mode ~= "manual" and ns.BankMode(key) ~= "off" then
		ConfirmSwitch(key, T("Disable bank transfers for %s and enable mailing?"), function()
			c.bankMode = nil
			ns.Log("bank transfer: " .. key .. " off (mail)")
			apply()
		end)
	else apply() end
end

function ns.SetBankMode(key, mode)
	if key == "toBank" then
		ns.SetBankAuto(mode == "auto", mode == "ask")
	else
		local c = ns.CatByKey(key)
		if not c then return end
		if mode ~= "off" and ns.MailMode(key) ~= "manual" then
			ConfirmSwitch(key, T("Disable automatic mailing for %s and enable bank transfers?"), function()
				ns.SetMailMode(key, "manual")
				c.bankMode = mode
				ns.Log("bank transfer: " .. key .. " " .. mode)
			end)
			return
		end
		c.bankMode = mode ~= "off" and mode or nil
		ns.Log("bank transfer: " .. key .. " " .. mode)
	end
	Refresh()
end

function ns.BankLabel(mode)
	if mode == "auto" then return T("Move automatically") end
	return mode == "ask" and T("Ask before transferring") or T("Do nothing")
end

local function BankChoices(key, list)
	for _, id in ipairs({"auto", "ask", "off"}) do
		local mode = id
		list[#list + 1] = { text = ns.BankLabel(mode),
			radio = function() return ns.BankMode(key) == mode end,
			fn = function() ns.SetBankMode(key, mode) end }
	end
	return list
end

function ns.BankMenu(anchor, key)
	ns.ChoiceMenu(anchor, T("Bank transfer"), BankChoices(key, {}))
end

local function ModeChoices(key, list)
	for _, id in ipairs({ "manual", "attach", "send" }) do
		local mode = id
		list[#list + 1] = {
			text = ns.MailModeLabel(key, mode),
			radio = function() return ns.MailMode(key) == mode end,
			fn = function() ns.WithMailMode(key, mode, function() ns.SetMailMode(key, mode); Refresh() end) end,
		}
	end
	return list
end

function ns.ShowMailModes(anchor, key)
	ns.ChoiceMenu(anchor, ns.MailRecipient(key), ModeChoices(key, {}))
end

function ns.RecipientNames()
	local names, seen = {}, {}
	for id, ch in pairs(ns.DB.chars) do
		local name = ch.snap and ch.snap.name or ch.lastName
		if name and name ~= "" and id ~= ns.charKey and not ch.legacy then
			local realm = id:sub(#name + 2)
			if not ns.SurnameSep() and realm ~= "" and realm ~= (GetRealmName and GetRealmName() or "") then
				name = name .. "-" .. realm:gsub("%s", "")
			end
			if not seen[name] and not ns.SameName(name, ns.MyFullName()) then
				names[#names + 1], seen[name] = name, true
			end
		end
	end
	table.sort(names)
	return names
end

function ns.CategoryMenu(anchor, sec)
	local key = sec.key
	local list = {}
	if key == "grey" then
		list[#list + 1] = { divider = true, text = T("Sell automatically"),
			checked = function() return ns.DB.autoSell end,
			fn = function() ns.DB.autoSell, ns.DB.autoSellAsked = not ns.DB.autoSell, true; Refresh() end }
	end
	if key ~= "hidden" then
		list[#list + 1] = { text = T("Hide group"), fn = function()
			local ch = ns.CS()
			ch.hiddenGroups = ch.hiddenGroups or {}
			ch.hiddenGroups[key] = true
			ns.Print((sec.dropName or sec.title) .. " — " .. T("Right-click the eye at the top of the bag to restore the group."))
			ns.Log("category hidden: " .. key)
			ns.CloseCategory()
			ns.Refresh()
		end }
		local onBar = ns.OnQuickBar(key)
		list[#list + 1] = { text = onBar and T("Move back to bag") or T("Move to quick bar"),
			fn = function() ns.MoveCategory(key, not onBar) end }
	end
	if key == "toBank" or ns.CatByKey(key) then
		list[#list + 1] = { divider = true, text = T("Bank transfer") }
		BankChoices(key, list)
	end
	list[#list + 1] = { divider = true, text = T("Options"), fn = ns.OpenConfig }
	ns.ChoiceMenu(anchor, sec.title, list)
end
