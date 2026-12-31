-- Eén menu voor de categoriekop en het geminimaliseerde icoon.
local _, ns = ...
local T = ns.T

local function Refresh()
	ns.Refresh()
	ns.RefreshConfig()
end

local function ModeChoices(key, list)
	for _, id in ipairs({ "manual", "attach", "send" }) do
		local mode = id
		list[#list + 1] = {
			text = ns.MailModeLabel(key, mode),
			radio = function() return ns.MailMode(key) == mode end,
			fn = function() ns.SetMailMode(key, mode); Refresh() end,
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
	elseif key == "toBank" then
		list[#list + 1] = { divider = true, text = T("Move automatically"),
			checked = ns.BankAuto, fn = function() ns.SetBankAuto(not ns.BankAuto()); Refresh() end }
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
	list[#list + 1] = { divider = true, text = T("Options"), fn = ns.OpenConfig }
	ns.ChoiceMenu(anchor, sec.title, list)
end
