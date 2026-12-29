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

local editor
function ns.EnterRecipient(anchor, value, accept)
	if not editor then
		local p = ns.NewMenu("CarefreeBagRecipient", ns.main)
		editor = p
		p:SetSize(250, 64)
		p.input = ns.NewEdit(p, 214)
		p.input:SetPoint("TOPLEFT", 18, -8)
		local ok = ns.MakeButton(p, OKAY or "OK", 80)
		ok:SetPoint("BOTTOM", 0, 7)
		local function Save()
			local name = p.input:GetText():match("^%s*(.-)%s*$")
			p.accept(name)
			p:Hide()
		end
		p.input:SetScript("OnEnterPressed", Save)
		p.input:SetScript("OnEscapePressed", function() p:Hide() end)
		ok:SetScript("OnClick", Save)
	end
	editor.accept = accept
	editor:ClearAllPoints()
	editor:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT")
	editor.input:SetText(value)
	ns.ShowMenu(editor)
	editor.input:SetFocus()
	editor.input:HighlightText()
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

local function ChooseRecipient(anchor, key)
	local names = ns.RecipientNames()
	local list = {}
	local function Add(name)
		list[#list + 1] = {
			text = name ~= "" and name or T("no mail"),
			radio = function() return ns.SameName(ns.MailRecipient(key), name) end,
			fn = function() ns.SetMailRecipient(key, name) end,
		}
	end
	Add("")
	for _, name in ipairs(names) do Add(name) end
	list[#list + 1] = { text = T("Enter name") .. "...", fn = function()
		ns.EnterRecipient(anchor, ns.MailRecipient(key), function(name) ns.SetMailRecipient(key, name) end)
	end }
	ns.ChoiceMenu(anchor, T("Mail to"), list)
end

function ns.CategoryMenu(anchor, sec)
	local key = sec.key
	local list = { { text = T("Change icon"), fn = function() ns.ShowIconPicker(anchor, key) end } }
	if key ~= "keys" and key ~= "hidden" then
		list[#list + 1] = { text = ns.SortLabel(sec), fn = function() ns.OpenSortMenu(anchor, sec) end }
	end
	if key == "grey" then
		list[#list + 1] = { divider = true, text = T("Sell automatically"),
			checked = function() return ns.DB.autoSell end,
			fn = function() ns.DB.autoSell, ns.DB.autoSellAsked = not ns.DB.autoSell, true; Refresh() end }
	elseif key == "toBank" then
		list[#list + 1] = { divider = true, text = T("Move automatically"),
			checked = ns.BankAuto, fn = function() ns.SetBankAuto(not ns.BankAuto()); Refresh() end }
	elseif key == "boe" or ns.CatByKey(key) then
		local cat = ns.CatByKey(key)
		if cat and (cat.materialRole == "bank" or cat.greenRole == "bank") then
			list[#list + 1] = { text = T("Choose your alt"), fn = function() ns.EditAlt(cat) end }
		end
		local to = ns.MailRecipient(key)
		list[#list + 1] = { divider = true, text = T("Mail to") .. "  " .. (to ~= "" and to or T("no mail")) .. "  >",
			fn = function() C_Timer.After(0, function() ChooseRecipient(anchor, key) end) end }
		if to ~= "" then ModeChoices(key, list) end
	end
	list[#list + 1] = { divider = true, text = T("Options"), fn = ns.OpenConfig }
	ns.ChoiceMenu(anchor, sec.title, list)
end
