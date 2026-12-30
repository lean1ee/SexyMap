
local name, sm = ...
sm.core = {}

sm.compat = {}
do
	local compat = sm.compat
	local unpack = unpack
	local select = select
	local tremove = tremove

	function compat.IsSecret(val)
		local fn = _G.issecretvalue
		if fn then
			return not not fn(val)
		end
		return false
	end

	function compat.IsValueAccessible(val)
		local fn = _G.canaccessvalue
		if fn then
			return not not fn(val)
		end
		return not compat.IsSecret(val)
	end

	function compat.SafeNumber(val, default)
		if compat.IsValueAccessible(val) and type(val) == "number" then
			return val
		end
		return default
	end

	function compat.SafeString(val, default)
		if compat.IsValueAccessible(val) and type(val) == "string" then
			return val
		end
		return default
	end

	local combatFrame = CreateFrame("Frame")
	local combatQueue = {}
	local combatOrder = {}
	local entryPool = {}

	combatFrame:SetScript("OnEvent", function(self)
		self:UnregisterEvent("PLAYER_REGEN_ENABLED")
		local count = #combatOrder
		for i = 1, count do
			local key = combatOrder[i]
			combatOrder[i] = nil
			local entry = combatQueue[key]
			if entry then
				combatQueue[key] = nil
				local fn = entry.func
				local n = entry.n or 0
				if n > 0 then
					fn(unpack(entry, 1, n))
				else
					fn()
				end
				for j = 1, n do
					entry[j] = nil
				end
				entry.func = nil
				entry.n = nil
				entryPool[#entryPool + 1] = entry
			end
		end
	end)

	function compat.RunOutOfCombat(key, func, ...)
		if not func then return end
		if not InCombatLockdown() then
			func(...)
			return
		end
		if key == nil then
			key = func
		end
		local n = select("#", ...)
		local entry = combatQueue[key]
		if not entry then
			entry = tremove(entryPool) or {}
			combatQueue[key] = entry
			combatOrder[#combatOrder + 1] = key
		else
			local prevN = entry.n or 0
			for i = n + 1, prevN do
				entry[i] = nil
			end
		end
		entry.func = func
		entry.n = n
		for i = 1, n do
			entry[i] = select(i, ...)
		end
		combatFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
	end
end

local mod = sm.core
local L = sm.L

sm.backdrop = {
	bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	insets = {left = 4, top = 4, right = 4, bottom = 4}, -- Change the Clock/Coords/ZoneText clamp if this is changed
	edgeSize = 16,
	tile = true,
}

mod.frame = CreateFrame("Frame")
mod.texture = mod.frame:CreateTexture()
mod.button = CreateFrame("Button")
mod.font = mod.button:CreateFontString()
mod.frame:Hide()
mod.button:Hide()
mod.deepCopyHash = function(t)
	local nt = {}
	for k, v in pairs(t) do
		if type(v) == "table" then
			nt[k] = mod.deepCopyHash(v)
		else
			nt[k] = v
		end
	end
	return nt
end
mod.frame:SetScript("OnEvent", function(_, event, ...)
	mod[event](sm, ...)
end)

local temporaryScale
local inHudMode = false

local function getEditModeAnchor()
	if MinimapCluster then
		return MinimapCluster.MinimapContainer or MinimapCluster
	end
	return nil
end

local function applyMinimapPosition()
	if inHudMode or not mod.db then return end
	if mod.db.useEditMode then
		local anchor = getEditModeAnchor()
		if anchor then
			Minimap:SetMovable(false)
			Minimap:SetClampedToScreen(false)
			mod.frame.ClearAllPoints(Minimap)
			mod.frame.SetPoint(Minimap, "CENTER", anchor, "CENTER", 0, 0)
			return
		end
	end
	Minimap:SetMovable(not mod.db.lock)
	Minimap:SetClampedToScreen(mod.db.clamp)
	if mod.db.point then
		mod.frame.ClearAllPoints(Minimap)
		mod.frame.SetPoint(Minimap, mod.db.point, UIParent, mod.db.relpoint, mod.db.x, mod.db.y)
	end
end

local profileName
if RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled() then
	local characterName, characterSurname = UnitNameUnmodified("player")
	characterName = characterName or "Unknown"
	if characterSurname and characterSurname ~= "" then
		profileName = characterName .. " " .. characterSurname
	else
		profileName = characterName
	end
else
	local characterRealm = GetRealmName()
	local characterName = UnitNameUnmodified("player") or "Unknown"
	if characterRealm and characterRealm ~= "" then
		profileName = characterName .. "-" .. characterRealm
	else
		profileName = characterName
	end
end

mod.options = {
	type = "group",
	name = name,
	args = {
		lock = {
			order = 1,
			name = L["Lock Minimap"],
			type = "toggle",
			disabled = function()
				return mod.db.useEditMode
			end,
			get = function()
				return mod.db.lock
			end,
			set = function(info, v)
				mod.db.lock = v
				if not mod.db.useEditMode then
					Minimap:SetMovable(not mod.db.lock)
				end
			end,
		},
		useEditMode = {
			order = 1.5,
			type = "toggle",
			name = L.useEditMode,
			desc = L.useEditModeDesc,
			width = "full",
			hidden = function()
				return not EditModeManagerFrame or not MinimapCluster
			end,
			get = function()
				return mod.db.useEditMode
			end,
			set = function(_, v)
				mod.db.useEditMode = v
				sm.compat.RunOutOfCombat("MinimapPosition", applyMinimapPosition)
			end,
		},
		clamp = {
			order = 2,
			type = "toggle",
			name = L["Clamp to screen"],
			desc = L["Prevent the minimap from being moved off the screen"],
			disabled = function()
				return mod.db.useEditMode
			end,
			get = function()
				return mod.db.clamp
			end,
			set = function(info, v)
				mod.db.clamp = v
				if not mod.db.useEditMode then
					Minimap:SetClampedToScreen(v)
				end
			end,
		},
		rotate = {
			order = 3,
			type = "toggle",
			name = ROTATE_MINIMAP,
			desc = OPTION_TOOLTIP_ROTATE_MINIMAP,
			get = function()
				return mod.db.rotate
			end,
			set = function(_, value)
				if value then
					mod.db.rotate = true
					C_CVar.SetCVar("rotateMinimap", 1)
				else
					mod.db.rotate = nil
					C_CVar.SetCVar("rotateMinimap", 0)
				end
			end,
		},
		rightClickToConfig = {
			order = 4,
			type = "toggle",
			name = L["Right Click Configure"],
			desc = L["Right clicking the map will open the SexyMap options"],
			get = function()
				return mod.db.rightClickToConfig
			end,
			set = function(info, v)
				mod.db.rightClickToConfig = v
			end,
		},
		scale = {
			order = 5,
			type = "range",
			name = L["Scale"],
			min = 0.2,
			max = 3.0,
			step = 0.01,
			bigStep = 0.01,
			width = 2,
			get = function(info)
				return mod.db.scale or (MinimapNorthTag and 1 or 1.1)
			end,
			set = function(info, v)
				mod.db.scale = v
				if not temporaryScale then
					mod.frame.SetScale(Minimap, v)
				end
			end,
		},
		northTag = {
			order = 6,
			type = "toggle",
			name = L["Show North Tag"],
			get = function()
				return mod.db.northTag
			end,
			set = function(info, v)
				if not MinimapNorthTag then return end
				if v then
					MinimapNorthTag.Show = MinimapNorthTag.oldShow
					MinimapNorthTag.oldShow = nil
					MinimapCompassTexture.Show = MinimapCompassTexture.oldShow
					MinimapCompassTexture.oldShow = nil
					if C_CVar.GetCVarBool("rotateMinimap") then
						MinimapCompassTexture:Show()
					else
						MinimapNorthTag:Show()
					end
				else
					MinimapNorthTag:Hide()
					MinimapNorthTag.oldShow = MinimapNorthTag.Show
					MinimapNorthTag.Show = MinimapNorthTag.Hide
					MinimapCompassTexture:Hide()
					MinimapCompassTexture.oldShow = MinimapCompassTexture.Show
					MinimapCompassTexture.Show = MinimapCompassTexture.Hide
				end
				mod.db.northTag = v
			end,
			hidden = not MinimapNorthTag,
		},
		zoom = {
			order = 7,
			type = "range",
			name = L["Auto Zoom-Out Delay"],
			desc = L["If you zoom into the map, this feature will automatically zoom out after the selected period of time (seconds). Using a value of 0 will disable Auto Zoom-Out."],
			width = 2,
			min = 0,
			max = 30,
			step = 1,
			bigStep = 1,
			get = function()
				return mod.db.autoZoom
			end,
			set = function(info, v)
				mod.db.autoZoom = v
			end,
		},
		spacer1 = {
			order = 8,
			type = "description",
			width = "full",
			name = "\n\n",
		},
		presetHeader = {
			order = 9,
			type = "header",
			name = L["Preset"],
		},
		spacer2 = {
			order = 10,
			type = "description",
			width = "full",
			name = L["Quickly change the look of your minimap by using a minimap preset."].."\n",
		},
		spacer3 = {
			order = 12,
			type = "description",
			width = 0.5,
			name = "",
		},
		spacer4 = {
			order = 14,
			type = "description",
			width = "full",
			name = "\n",
		},
		profilesHeader = {
			order = 15,
			type = "header",
			name = L["Profiles"],
		},
		spacer5 = {
			order = 16,
			type = "description",
			width = "full",
			name = L["Use the global profile if you want the same look on every character, or use a character-specific profile for a unique look on each character."].."\n",
		},
		globalProf = {
			order = 17,
			type = "toggle",
			name = L["Use Global Profile"],
			width = "full",
			confirm = function(info, v)
				if v and SexyMap2DB.global then
					return L["A global profile already exists. You will be switched over to it and your UI will be reloaded, are you sure?"]
				elseif v and not SexyMap2DB.global then
					return L["No global profile exists. Your current profile will be copied over and used as the global profile, are you sure? This will also reload your UI."]
				elseif not v then
					return L["Are you sure you want to switch back to using a character specific profile? This will reload your UI."]
				end
			end,
			get = function()
				return type(SexyMap2DB[profileName]) == "string"
			end,
			set = function(info, v)
				if v then
					if not SexyMap2DB.global then
						SexyMap2DB.global = mod.deepCopyHash(SexyMap2DB[profileName])
					end
					SexyMap2DB[profileName] = "global"
					ReloadUI()
				else
					SexyMap2DB[profileName] = nil
					ReloadUI()
				end
			end,
		},
		copy = {
			type = "select",
			name = L["Copy a Profile"],
			order = 18,
			confirm = true,
			confirmText = L["Copying this profile will reload your UI, are you sure?"],
			values = function()
				local tbl = {}
				for k,v in pairs(SexyMap2DB) do
					if k ~= "presets" and k ~= "global" and k ~= profileName and type(v) == "table" then
						tbl[k]=k
					end
				end
				return tbl
			end,
			set = function(info, v)
				SexyMap2DB[profileName] = mod.deepCopyHash(SexyMap2DB[v])
				ReloadUI()
			end,
			disabled = function()
				if type(SexyMap2DB[profileName]) == "string" then
					return true
				end
				for k,v in pairs(SexyMap2DB) do
					if k ~= "presets" and k ~= "global" and k ~= profileName and type(v) == "table" then
						return false
					end
				end
				return true
			end,
		},
		delete = {
			type = "select",
			name = L["Delete a Profile"],
			order = 19,
			confirm = true,
			confirmText = L["Really delete this profile?"],
			values = function()
				local tbl = {}
				for k,v in pairs(SexyMap2DB) do
					if k ~= "presets" and k ~= "global" and k ~= profileName and type(v) == "table" then
						tbl[k]=k
					end
				end
				return tbl
			end,
			set = function(info, v)
				SexyMap2DB[v] = nil
			end,
			disabled = function()
				if type(SexyMap2DB[profileName]) == "string" then
					return true
				end
				for k,v in pairs(SexyMap2DB) do
					if k ~= "presets" and k ~= "global" and k ~= profileName and type(v) == "table" then
						return false
					end
				end
				return true
			end,
		},
		reset = {
			type = "execute",
			name = L["Reset Current Profile"],
			confirm = true,
			confirmText = L["Resetting this profile will reload your UI, are you sure?"],
			order = 20,
			func = function()
				SexyMap2DB[profileName] = nil
				ReloadUI()
			end,
			disabled = function()
				if type(SexyMap2DB[profileName]) == "string" then
					return true
				end
			end,
		},
	}
}

function mod:ADDON_LOADED(addon)
	if addon == "SexyMap" then
		mod.frame:UnregisterEvent("ADDON_LOADED")

		if type(SexyMap2DB) ~= "table" then
			SexyMap2DB = {}
		end

		if not SexyMap2DB[profileName] then
			SexyMap2DB[profileName] = {}
		end

		local dbToDispatch
		if type(SexyMap2DB[profileName]) == "string" then
			if not SexyMap2DB.global then
				SexyMap2DB.global = {}
			end
			dbToDispatch = SexyMap2DB.global
		else
			dbToDispatch = SexyMap2DB[profileName]
		end

		if not dbToDispatch.core then
			dbToDispatch.core = {
				lock = false,
				clamp = true,
				useEditMode = false,
				rightClickToConfig = true,
				autoZoom = 5,
				northTag = true,
				shape = "Interface\\AddOns\\SexyMap\\shapes\\circle.tga",
			}
		end
		mod.db = dbToDispatch.core

		mod.loadModules = {}
		for k,v in pairs(sm) do
			if v.OnInitialize then
				v:OnInitialize(dbToDispatch)
				v.OnInitialize = nil
				tinsert(mod.loadModules, k)
			end
		end

		mod.ADDON_LOADED = nil
	end
end
mod.frame:RegisterEvent("ADDON_LOADED")

-- 12.0.1 minimap clicks workaround
local hijackClicksFrame = CreateFrame("Frame")
hijackClicksFrame:SetParent(Minimap)
hijackClicksFrame:SetPoint("CENTER", Minimap, "CENTER")
hijackClicksFrame:Show()
hijackClicksFrame:EnableMouse(true)
hijackClicksFrame:SetPassThroughButtons("LeftButton")
hijackClicksFrame:SetPropagateMouseMotion(true)
function mod:PLAYER_LOGIN()
	mod.frame:UnregisterEvent("PLAYER_LOGIN")

	-- Setup config
	LibStub("AceConfigRegistry-3.0"):RegisterOptionsTable(name, mod.options, true)
	local _, categoryID = LibStub("AceConfigDialog-3.0"):AddToBlizOptions(name)

	-- Configure slash handler
	SlashCmdList.SexyMap = function()
		sm.compat.RunOutOfCombat("OpenSettings", Settings.OpenToCategory, categoryID)
	end
	SLASH_SexyMap1 = "/minimap"
	SLASH_SexyMap2 = "/sexymap"

	hijackClicksFrame:SetSize(140, 140)
	hijackClicksFrame:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" and mod.db.rightClickToConfig then
			SlashCmdList.SexyMap()
		end
	end)

	mod:SetupMap()

	-- Load the modules in alphabetical order
	table.sort(mod.loadModules)
	for i=1, #mod.loadModules do
		sm[mod.loadModules[i]]:OnEnable()
		sm[mod.loadModules[i]].OnEnable = nil
	end

	mod.PLAYER_LOGIN = nil
end
mod.frame:RegisterEvent("PLAYER_LOGIN")

-- Hopefully temporary workaround for string size functions returning 0 for foreign fonts at PLAYER_LOGIN on a cold boot
function mod:LOADING_SCREEN_DISABLED()
	mod.frame:UnregisterEvent("LOADING_SCREEN_DISABLED")

	if not mod.PLAYER_LOGIN then -- Only if PLAYER_LOGIN has fired before LOADING_SCREEN_DISABLED
		for i=1, #mod.loadModules do
			local module = sm[mod.loadModules[i]]
			if module and module.OnLoadingScreenOver then
				sm[mod.loadModules[i]]:OnLoadingScreenOver()
				sm[mod.loadModules[i]].OnLoadingScreenOver = nil
			end
		end
		mod.loadModules = nil
	end

	mod.LOADING_SCREEN_DISABLED = nil
end
mod.frame:RegisterEvent("LOADING_SCREEN_DISABLED")

if mod.frame.GetFrameStrata(Minimap) ~= "LOW" then
	mod.frame.SetFrameStrata(Minimap, "LOW") -- Blizz Defaults patch 9.0.1 Minimap.xml
end
if mod.frame.GetFrameLevel(Minimap) ~= 2 then
	mod.frame.SetFrameLevel(Minimap, 2) -- Blizz Defaults patch 9.0.1 Minimap.xml
end

-- Prevent the damage caused by automagic fuckery when a frame changes parent by locking the strata/level in place
mod.frame.SetFixedFrameStrata(Minimap, true)
mod.frame.SetFixedFrameLevel(Minimap, true)
mod.frame.SetParent(Minimap, UIParent)
-- Prevent some addons doing dumb things that breaks SexyMap. #175
hooksecurefunc(Minimap, "SetParent", function()
	mod.frame.SetParent(Minimap, UIParent)
end)

-- Make sure the various minimap buttons follow the minimap
-- We do this before login to prevent button placement issues
MinimapBackdrop:ClearAllPoints()
MinimapBackdrop:SetPoint("CENTER", Minimap, "CENTER", -8, -23)

if Minimap.ZoomIn then
	Minimap.ZoomIn:Show()
end
if Minimap.ZoomOut then
	Minimap.ZoomOut:Show()
end

function mod:SetupMap()
	local Minimap = Minimap

	-- Hide the Minimap during a pet battle
	mod.frame:RegisterEvent("PET_BATTLE_OPENING_START")
	mod.PET_BATTLE_OPENING_START = function()
		Minimap:Hide()
	end
	mod.frame:RegisterEvent("PET_BATTLE_CLOSE")
	mod.PET_BATTLE_CLOSE = function()
		Minimap:Show()
	end

	-- Hide the Minimap during combat. Remove the comments (--) to enable.
	--mod.frame:RegisterEvent("PLAYER_REGEN_DISABLED")
	--mod.PLAYER_REGEN_DISABLED = function()
	--	Minimap:Hide()
	--end
	--mod.frame:RegisterEvent("PLAYER_REGEN_ENABLED")
	--mod.PLAYER_REGEN_ENABLED = function()
	--	Minimap:Show()
	--end

	-- This is our method of cancelling timers, we only let the very last scheduled timer actually run the code.
	-- We do this by using a simple counter, which saves us using the more expensive C_Timer.NewTimer API.
	local started, current = 0, 0
	--[[ Auto Zoom Out ]]--
	local zoomOut = function()
		current = current + 1
		if started == current then
			for i = 1, Minimap:GetZoom() or 0 do
				if Minimap_ZoomOutClick then
					Minimap_ZoomOutClick() -- Call it directly so we don't run our own hook
				else
					Minimap.ZoomOut:OnClick()
				end
			end
			started, current = 0, 0
		end
	end

	local zoomBtnFunc = function()
		if mod.db.autoZoom > 0 then
			started = started + 1
			C_Timer.After(mod.db.autoZoom, zoomOut)
		end
	end
	zoomBtnFunc()
	if MinimapZoomIn then
		MinimapZoomIn:HookScript("OnClick", zoomBtnFunc)
		MinimapZoomOut:HookScript("OnClick", zoomBtnFunc)
	else
		Minimap.ZoomIn:HookScript("OnClick", zoomBtnFunc)
		Minimap.ZoomOut:HookScript("OnClick", zoomBtnFunc)
	end

	--[[ MouseWheel Zoom ]]--
	Minimap:EnableMouseWheel(true)
	Minimap:SetScript("OnMouseWheel", function(frame, d)
		if d > 0 then
			(MinimapZoomIn or Minimap.ZoomIn):Click()
		elseif d < 0 then
			(MinimapZoomOut or Minimap.ZoomOut):Click()
		end
	end)

	MinimapCluster:EnableMouse(false) -- Don't leave an invisible dead zone

	-- Removes the circular "waffle-like" texture that shows when using a non-circular minimap in the blue quest objective area.
	Minimap:SetArchBlobRingScalar(0)
	Minimap:SetArchBlobRingAlpha(0)
	Minimap:SetQuestBlobRingScalar(0)
	Minimap:SetQuestBlobRingAlpha(0)

	if MinimapNorthTag and not mod.db.northTag then
		MinimapNorthTag:Hide()
		MinimapNorthTag.oldShow = MinimapNorthTag.Show
		MinimapNorthTag.Show = MinimapNorthTag.Hide
		MinimapCompassTexture:Hide()
		MinimapCompassTexture.oldShow = MinimapCompassTexture.Show
		MinimapCompassTexture.Show = MinimapCompassTexture.Hide
	end

	if MinimapBorderTop then
		MinimapBorderTop:Hide()
	end
	Minimap:RegisterForDrag("LeftButton")
	Minimap:SetClampedToScreen(mod.db.clamp)
	Minimap:SetSize(140, 140)
	Minimap:SetMovable(not mod.db.lock)

	if mod.db.rotate then
		C_CVar.SetCVar("rotateMinimap", 1)
	end
	if MinimapCluster and MinimapCluster.SetRotateMinimap then
		hooksecurefunc(MinimapCluster, "SetRotateMinimap", function()
			if mod.db.rotate then
				C_CVar.SetCVar("rotateMinimap", 1)
			end
		end)
	end

	Minimap:SetScript("OnDragStart", function(f)
		if not mod.db.useEditMode and f:IsMovable() then
			f:StartMoving()
		end
	end)
	Minimap:SetScript("OnDragStop", function(f)
		f:StopMovingOrSizing()
		if mod.db.useEditMode then return end
		local p, _, rp, x, y = Minimap:GetPoint()
		mod.db.point, mod.db.relpoint, mod.db.x, mod.db.y = p, rp, x, y
	end)

	-- Set Scale
	mod.frame.SetScale(Minimap, temporaryScale or mod.db.scale or (MinimapNorthTag and 1 or 1.1))
	hooksecurefunc(Minimap, "SetScale", function() -- Other non-minimap addons like to mess with this, if SexyMap is installed then clearly that's what the user wants to use
		mod.frame.SetScale(Minimap, temporaryScale or mod.db.scale or (MinimapNorthTag and 1 or 1.1))
	end)

	-- Set UI points
	applyMinimapPosition()
	hooksecurefunc(Minimap, "SetPoint", function() -- Edit mode for the minimap has a "header underneath" option which changes Minimap points
		if inHudMode or not mod.db then return end
		if mod.db.useEditMode then
			local anchor = getEditModeAnchor()
			if anchor then
				mod.frame.ClearAllPoints(Minimap)
				mod.frame.SetPoint(Minimap, "CENTER", anchor, "CENTER", 0, 0)
			end
		elseif mod.db.point then
			mod.frame.ClearAllPoints(Minimap)
			mod.frame.SetPoint(Minimap, mod.db.point, UIParent, mod.db.relpoint, mod.db.x, mod.db.y)
		end
	end)

	if EventRegistry and EventRegistry.RegisterCallback then
		EventRegistry:RegisterCallback("EditMode.Exit", function()
			if mod.db and mod.db.useEditMode then
				sm.compat.RunOutOfCombat("MinimapPosition", applyMinimapPosition)
			end
		end, mod)
	end
	self.SetupMap = nil
end

function mod:RegisterModuleOptions(modName, optionTbl, displayName)
	LibStub("AceConfigRegistry-3.0"):RegisterOptionsTable(name..modName, optionTbl, true)
	LibStub("AceConfigDialog-3.0"):AddToBlizOptions(name..modName, displayName, name)
end

--------------------------------------------------------------------------------
-- Public API
--

-- This is purely to allow other addons to move and easily restore the SexyMap position (e.g. HUD minimap addons need to move and enlarge the minimap)
local public = {}

-- SexyMap:SetPoint(...)
function public:SetPoint(point, anchor, relPoint, x, y)
	mod.frame.ClearAllPoints(Minimap)
	mod.frame.SetPoint(Minimap, point, anchor, relPoint, x, y)
end

local preHudPoint, preHudRelativeTo, preHudRelativePoint, preHudX, preHudY

-- SexyMap:EnterHUD() -- Call this when you want to enter HUD mode
function public:EnterHUD()
	inHudMode = true
	if not mod.db.useEditMode and not mod.db.point and not preHudPoint then
		preHudPoint, preHudRelativeTo, preHudRelativePoint, preHudX, preHudY = Minimap:GetPoint()
	end
	hijackClicksFrame:Hide()
end

-- SexyMap:ExitHUD() -- Call this when you want to exit HUD mode
function public:ExitHUD()
	inHudMode = false
	temporaryScale = nil
	if mod.db.useEditMode then
		applyMinimapPosition()
	else
		mod.frame.ClearAllPoints(Minimap)
		if mod.db.point then
			mod.frame.SetPoint(Minimap, mod.db.point, UIParent, mod.db.relpoint, mod.db.x, mod.db.y)
		elseif preHudPoint then
			mod.frame.SetPoint(Minimap, preHudPoint, preHudRelativeTo or UIParent, preHudRelativePoint, preHudX, preHudY)
		else
			mod.frame.SetPoint(Minimap, "TOPRIGHT", UIParent, "TOPRIGHT", -20, -20)
		end
		Minimap:SetClampedToScreen(mod.db.clamp)
		Minimap:SetMovable(not mod.db.lock)
	end
	preHudPoint, preHudRelativeTo, preHudRelativePoint, preHudX, preHudY = nil, nil, nil, nil, nil
	mod.frame.SetScale(Minimap, mod.db.scale or (MinimapNorthTag and 1 or 1.1))
	Minimap:SetAlpha(1)
	Minimap:EnableMouse(true)
	Minimap:SetSize(140, 140)
	hijackClicksFrame:Show()
end

-- SexyMap:ApplyTemporaryScale(scale) -- Call this to temporarily scale the minimap without SexyMap reverting it
function public:ApplyTemporaryScale(scale)
	mod.frame.SetScale(Minimap, scale)
	temporaryScale = scale
end

-- SexyMap:RemoveTemporaryScale() -- Call this to restore SexyMap's configured scale
function public:RemoveTemporaryScale()
	temporaryScale = nil
	mod.frame.SetScale(Minimap, mod.db.scale or (MinimapNorthTag and 1 or 1.1))
end

SexyMap = setmetatable({}, { __index = public, __newindex = function() end, __metatable = false })
