
local _, sm = ...
sm.buttons = {}

local mod = sm.buttons
local L = sm.L
local ldbi = LibStub("LibDBIcon-1.0", true)

local moving, ButtonFadeOut
local bagButton, bagFrame, bagCountText

local animFrames = {}
local fadeOutAnims = setmetatable({}, { __mode = "k" })
local baggedFrames = setmetatable({}, { __mode = "k" })
local seenFrames = setmetatable({}, { __mode = "k" })
local framesByName = setmetatable({}, { __mode = "v" })
local addonButtons = {}
local blizzButtons = {
	GameTimeFrame = L["Calendar"],
	MiniMapTracking = L["Tracking Button"],
	SexyMapZoneTextButton = L["Zone Text"],
	MinimapZoomIn = L["Zoom In Button"],
	MinimapZoomOut = L["Zoom Out Button"],
	MiniMapWorldMapButton = L["Map Button"],
	TimeManagerClockButton = L["Clock"],
	AddonCompartmentFrame = L.addonCompartment,
	DayNight = not sm.API.isRetail and L.dayNightButton or nil,
	SexyMapButtonBagButton = L.buttonBag or "Button Bag",
}
local dynamicButtons = {
	GuildInstanceDifficulty = sm.API.isRetail and L["Guild Dungeon Difficulty Indicator (When Available)"] or nil,
	MiniMapChallengeMode = sm.API.isRetail and L["Challenge Mode Button (When Available)"] or nil,
	MiniMapInstanceDifficulty = sm.API.isRetail and L["Dungeon Difficulty Indicator (When Available)"] or nil,
	MiniMapMailFrame = L["New Mail Indicator (When Available)"],
	CraftingOrder = sm.API.isRetail and L.craftingOrder or nil,
	ExpansionLandingPageMinimapButton = sm.API.isRetail and L.omniumFolioButton or nil,
}

local buttonNicknames = {}
local function addNickname(frame, nickname)
	if frame then
		buttonNicknames[frame] = nickname
	end
end

addNickname(Minimap and Minimap.ZoomIn, "MinimapZoomIn")
addNickname(Minimap and Minimap.ZoomOut, "MinimapZoomOut")
addNickname(MinimapCluster and MinimapCluster.Tracking, "MiniMapTracking")
addNickname(MinimapCluster and MinimapCluster.IndicatorFrame and MinimapCluster.IndicatorFrame.MailFrame, "MiniMapMailFrame")
addNickname(GameTimeFrame, "GameTimeFrame") -- Just here to change parent to Minimap in :NewFrame
addNickname(MinimapCluster and MinimapCluster.Tracking and MinimapCluster.Tracking.Button, "none") -- Prevent error when being passed to :NewFrame

if sm.API.isRetail then
	addNickname(MinimapCluster and MinimapCluster.InstanceDifficulty, "MiniMapInstanceDifficulty")
	addNickname(MinimapCluster and MinimapCluster.IndicatorFrame and MinimapCluster.IndicatorFrame.CraftingOrderFrame, "CraftingOrder")
else
	addNickname(MinimapCluster and MinimapCluster.DielFrame, "DayNight")
end

local function isAddonButtonName(name)
	return name and not blizzButtons[name] and not dynamicButtons[name] and name ~= "SexyMapButtonBagButton"
end

local function GetEffectiveVisibility(name, frame)
	if not name then return "hover" end
	local vis = mod.db and mod.db.visibilitySettings and mod.db.visibilitySettings[name]
	if name == "SexyMapButtonBagButton" then
		if vis == "bag" or vis == nil then
			return "always"
		end
		return vis
	end
	local bagEnabled = mod.db and mod.db.bag and mod.db.bag.enabled
	if vis == nil then
		if bagEnabled and mod.db.bag.autoCollectAddons and isAddonButtonName(name) then
			if not (frame and frame.IsProtected and frame:IsProtected()) then
				return "bag"
			end
		end
		return "hover"
	end
	if vis == "bag" and not bagEnabled then
		return "hover"
	end
	return vis
end

local options = {
	type = "group",
	name = L["Buttons"],
	childGroups = "tab",
	args = {
		bag = {
			type = "group",
			name = L.buttonBag or "Button Bag",
			disabled = function()
				return not mod.db.controlVisibility
			end,
			order = 4,
			args = {
				enabled = {
					type = "toggle",
					name = L.enableButtonBag or "Enable Button Bag",
					width = "full",
					order = 1,
					get = function()
						return mod.db.bag.enabled
					end,
					set = function(_, v)
						mod.db.bag.enabled = v
						mod:RefreshAllBagStates()
					end,
				},
				autoCollectAddons = {
					type = "toggle",
					name = L.autoCollectAddons or "Auto-collect addon buttons",
					desc = L.autoCollectAddonsDesc or "Automatically place addon minimap buttons into the button bag unless manually configured.",
					width = "full",
					order = 2,
					disabled = function()
						return not mod.db.bag.enabled
					end,
					get = function()
						return mod.db.bag.autoCollectAddons
					end,
					set = function(_, v)
						mod.db.bag.autoCollectAddons = v
						mod:RefreshAllBagStates()
					end,
				},
				columns = {
					type = "range",
					name = L.bagColumns or "Columns",
					min = 1,
					max = 12,
					step = 1,
					order = 3,
					disabled = function()
						return not mod.db.bag.enabled
					end,
					get = function()
						return mod.db.bag.columns
					end,
					set = function(_, v)
						mod.db.bag.columns = v
						mod:UpdateBagLayout()
					end,
				},
				direction = {
					type = "select",
					name = L.bagDirection or "Expand Direction",
					order = 4,
					disabled = function()
						return not mod.db.bag.enabled
					end,
					values = {
						AUTO = L.bagDirAuto or "Auto",
						LEFT = L.bagDirLeft or "Left",
						RIGHT = L.bagDirRight or "Right",
						UP = L.bagDirUp or "Up",
						DOWN = L.bagDirDown or "Down",
					},
					get = function()
						return mod.db.bag.direction
					end,
					set = function(_, v)
						mod.db.bag.direction = v
						mod:UpdateBagLayout()
					end,
				},
				autoClose = {
					type = "toggle",
					name = L.bagAutoClose or "Auto-close on click",
					width = "full",
					order = 5,
					disabled = function()
						return not mod.db.bag.enabled
					end,
					get = function()
						return mod.db.bag.autoClose
					end,
					set = function(_, v)
						mod.db.bag.autoClose = v
					end,
				},
				showCount = {
					type = "toggle",
					name = L.bagShowCount or "Show button count",
					width = "full",
					order = 6,
					disabled = function()
						return not mod.db.bag.enabled
					end,
					get = function()
						return mod.db.bag.showCount
					end,
					set = function(_, v)
						mod.db.bag.showCount = v
						mod:UpdateBagLayout()
					end,
				},
			},
		},
		custom = {
			type = "group",
			name = L["Addon Buttons"],
			disabled = function()
				return not mod.db.controlVisibility
			end,
			args = {},
			order = 3,
		},
		dynamic = {
			type = "group",
			name = L["Dynamic Buttons"],
			disabled = function()
				return not mod.db.controlVisibility
			end,
			args = {},
			order = 2,
		},
		stock = {
			type = "group",
			disabled = function()
				return not mod.db.controlVisibility
			end,
			name = L["Standard Buttons"],
			args = {},
			order = 1,
		},
		enableDragging = {
			type = "toggle",
			name = L["Let SexyMap handle button dragging"],
			desc = L["Allow SexyMap to assume drag ownership for buttons attached to the minimap. Turn this off if you have another mod that you want to use to position your minimap buttons."],
			width = 2,
			order = 101,
			get = function()
				return mod.db.allowDragging
			end,
			set = function(info, v)
				mod.db.allowDragging = v
				if v then mod:UpdateDraggables() end
			end
		},
		lockDragging = {
			type = "toggle",
			name = L["Lock Button Dragging"],
			order = 102,
			disabled = function()
				return not mod.db.allowDragging
			end,
			get = function()
				return mod.db.lockDragging
			end,
			set = function(info, v)
				mod.db.lockDragging = v
			end
		},
		dragRadius = {
			type = "range",
			name = L["Drag Radius"],
			min = -30,
			max = 100,
			step = 1,
			order = 103,
			disabled = function()
				return not mod.db.allowDragging
			end,
			get = function()
				return mod.db.radius
			end,
			set = function(info, v)
				mod.db.radius = v
				mod:UpdateDraggables()
			end
		},
		scale = {
			order = 104,
			type = "range",
			name = L["Scale"],
			min = 0.5,
			max = 1,
			step = 0.01,
			disabled = function()
				return not mod.db.allowDragging
			end,
			get = function(info)
				return mod.db.scale
			end,
			set = function(info, v)
				mod.db.scale = v
				mod:UpdateDraggables()
			end,
		},
		visSpacer = {
			order = 105,
			type = "header",
			name = L["Visibility"],
		},
		controlVisibility = {
			type = "toggle",
			name = L["Let SexyMap control button visibility"],
			desc = L["Turn this off if you want another mod to handle which buttons are visible on the minimap."],
			width = "full",
			order = 106,
			get = function()
				return mod.db.controlVisibility
			end,
			set = function(info, v)
				mod.db.controlVisibility = v
				for i = 1, #animFrames do
					local f = animFrames[i]
					if not v then
						mod:ChangeFrameVisibility(f, "always")
					else
						local name = buttonNicknames[f] or sm.compat.SafeString(f:GetName())
						mod:ChangeFrameVisibility(f, GetEffectiveVisibility(name, f))
					end
				end
				mod:UpdateBagLayout()
			end
		},
	}
}

do
	local hideValues = {
		["always"] = L["Always"],
		["never"] = L["Never"],
		["hover"] = L["On Hover"],
		["bag"] = L.inBag or "In Bag",
	}

	local bagButtonHideValues = {
		["always"] = L["Always"],
		["never"] = L["Never"],
		["hover"] = L["On Hover"],
	}

	local function getFrameByName(name)
		if framesByName[name] then
			return framesByName[name]
		end
		for k, v in next, buttonNicknames do
			if v == name then
				return k
			end
		end
		return _G[name]
	end

	local function hideGet(info, v)
		local name = info[#info]
		return GetEffectiveVisibility(name, getFrameByName(name)) == v
	end

	local function hideSet(info, value)
		local name = info[#info]
		if name == "SexyMapButtonBagButton" and value == "bag" then
			value = "always"
		end
		mod.db.visibilitySettings[name] = value
		local frame = getFrameByName(name)
		if frame then
			mod:ChangeFrameVisibility(frame, GetEffectiveVisibility(name, frame))
		end
	end

	function mod:AddButtonOptions(name)
		local p
		if blizzButtons[name] then
			p = options.args.stock.args -- Blizz icon = stock section
		elseif dynamicButtons[name] then
			p = options.args.dynamic.args -- Blizz dynamic (off by default) icon = dynamic section
		else
			p = options.args.custom.args -- Addon icon = custom section
		end
		p[name] = {
			type = "multiselect",
			name = blizzButtons[name] or dynamicButtons[name] or name:gsub("LibDBIcon10_", "") or "???",
			values = (name == "SexyMapButtonBagButton") and bagButtonHideValues or hideValues,
			get = hideGet,
			set = hideSet,
		}
	end
end

function mod:OnInitialize(profile)
	if type(profile.buttons) ~= "table" then
		profile.buttons = {
			radius = 10,
			scale = 1,
			dragPositions = {
				DayNight = 45,
				MiniMapTracking = -16,
				GameTimeFrame = 22,
				MiniMapMailFrame = 2,
				AddonCompartmentFrame = 126,
				MinimapZoomIn = -55,
				MinimapZoomOut = -36,
				SexyMapButtonBagButton = -135,
			},
			visibilitySettings = {
				MinimapZoomIn = "never",
				MinimapZoomOut = "never",
				MiniMapWorldMapButton = "never",
				SexyMapZoneTextButton = "always",
				TimeManagerClockButton = "always",
				MiniMapMailFrame = "always",
				CraftingOrder = "always",
				ExpansionLandingPageMinimapButton = "hover",
				AddonCompartmentFrame = "never",
				DayNight = "hover",
				SexyMapButtonBagButton = "always",
			},
			bag = {
				enabled = true,
				autoCollectAddons = true,
				columns = 4,
				autoClose = true,
				showCount = true,
				direction = "AUTO",
			},
			allowDragging = true,
			lockDragging = false,
			controlVisibility = true
		}
	else
		if profile.buttons.radius == nil then
			profile.buttons.radius = 10
		end
		if profile.buttons.scale == nil then
			profile.buttons.scale = 1
		end
		if type(profile.buttons.dragPositions) ~= "table" then
			profile.buttons.dragPositions = {}
		end
		if profile.buttons.dragPositions.SexyMapButtonBagButton == nil then
			profile.buttons.dragPositions.SexyMapButtonBagButton = -135
		end
		if type(profile.buttons.visibilitySettings) ~= "table" then
			profile.buttons.visibilitySettings = {}
		end
		if profile.buttons.visibilitySettings.SexyMapButtonBagButton == nil then
			profile.buttons.visibilitySettings.SexyMapButtonBagButton = "always"
		end
		if profile.buttons.visibilitySettings.AddonCompartmentFrame == nil then
			profile.buttons.visibilitySettings.AddonCompartmentFrame = "never"
		end
		if type(profile.buttons.bag) ~= "table" then
			profile.buttons.bag = {
				enabled = true,
				autoCollectAddons = true,
				columns = 4,
				autoClose = true,
				showCount = true,
				direction = "AUTO",
			}
		else
			local bag = profile.buttons.bag
			if bag.enabled == nil then bag.enabled = true end
			if bag.autoCollectAddons == nil then bag.autoCollectAddons = true end
			if bag.columns == nil then bag.columns = 4 end
			if bag.autoClose == nil then bag.autoClose = true end
			if bag.showCount == nil then bag.showCount = true end
			if bag.direction == nil then bag.direction = "AUTO" end
		end
	end

	self.db = profile.buttons
end

function mod:OnEnable()
	-- Customize the world map: Defaults!
	-- Interface\\minimap\\UI-Minimap-WorldMapSquare
	-- MiniMapWorldMapButton:GetRegions():SetTexCoord(0,0,0,0.5,1,0,1,0.5) -- Normal
	-- MiniMapWorldMapButton:GetRegions():SetTexCoord(0,0.5,0,1,1,0.5,1,1) -- Pushed

	if MiniMapWorldMapButton then
		local overlay = MiniMapWorldMapButton:CreateTexture(nil, "OVERLAY")
		overlay:SetSize(53,53)
		overlay:SetTexture(136430) -- 136430 = Interface\\Minimap\\MiniMap-TrackingBorder
		overlay:SetPoint("TOPLEFT")
		local background = MiniMapWorldMapButton:CreateTexture(nil, "BACKGROUND")
		background:SetSize(25,25)
		background:SetTexture(136467) -- 136467 = Interface\\Minimap\\UI-Minimap-Background
		background:SetPoint("TOPLEFT", MiniMapWorldMapButton, "TOPLEFT", 4, -2)

		local icon, pushedIcon, highlight = MiniMapWorldMapButton:GetRegions()
		icon:SetTexCoord(0.32,0,0.32,0.5,1,0,1,0.5)
		icon:ClearAllPoints()
		icon:SetPoint("BOTTOMRIGHT", MiniMapWorldMapButton, "BOTTOMRIGHT", -4, 2)
		icon:SetSize(20,30)
		pushedIcon:SetTexCoord(0.32,0.5,0.32,1,1,0.5,1,1)
		pushedIcon:ClearAllPoints()
		pushedIcon:SetPoint("BOTTOMRIGHT", MiniMapWorldMapButton, "BOTTOMRIGHT", -4, 2)
		pushedIcon:SetSize(20,30)

		MiniMapWorldMapButton:SetHighlightTexture(136477) -- 136477 = Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight
		highlight:ClearAllPoints()
		highlight:SetPoint("TOPLEFT", MiniMapWorldMapButton, "TOPLEFT", 2, -2)
	else
		-- Mail Button
		if MinimapCluster and MinimapCluster.IndicatorFrame and MinimapCluster.IndicatorFrame.MailFrame then
			local mailFrame = MinimapCluster.IndicatorFrame.MailFrame
			local overlay = mailFrame:CreateTexture(nil, "OVERLAY")
			overlay:SetSize(53,53)
			overlay:SetTexture(136430) -- 136430 = Interface\\Minimap\\MiniMap-TrackingBorder
			overlay:SetPoint("CENTER", mailFrame, "CENTER", 10, -10)
			local background = mailFrame:CreateTexture(nil, "BACKGROUND")
			background:SetSize(25,25)
			background:SetTexture(136467) -- 136467 = Interface\\Minimap\\UI-Minimap-Background
			background:SetPoint("CENTER", mailFrame, "CENTER")
			if MiniMapMailIcon then
				if not sm.API.isRetail then
					MiniMapMailIcon:SetScale(0.7)
				end
				MiniMapMailIcon:ClearAllPoints()
				MiniMapMailIcon:SetPoint("CENTER")
			end
		end

		-- Tracking Button
		if MinimapCluster and MinimapCluster.Tracking and MinimapCluster.Tracking.Button then
			local trackingBtn = MinimapCluster.Tracking.Button
			local overlay = trackingBtn:CreateTexture(nil, "OVERLAY")
			overlay:SetSize(53,53)
			overlay:SetTexture(136430) -- 136430 = Interface\\Minimap\\MiniMap-TrackingBorder
			overlay:SetPoint("CENTER", trackingBtn, "CENTER", 10, -10)
			local background = trackingBtn:CreateTexture(nil, "BACKGROUND")
			background:SetSize(25,25)
			background:SetTexture(136467) -- 136467 = Interface\\Minimap\\UI-Minimap-Background
			background:SetPoint("CENTER", trackingBtn, "CENTER")
			-- Hide the border
			if trackingBtn.AddTexture then
				sm.core.button.SetParent(trackingBtn.AddTexture, sm.core.button)
			end
		end

		-- Crafting Order Button
		if sm.API.isRetail and MinimapCluster and MinimapCluster.IndicatorFrame and MinimapCluster.IndicatorFrame.CraftingOrderFrame then
			local overlay = MinimapCluster.IndicatorFrame.CraftingOrderFrame:CreateTexture(nil, "OVERLAY")
			overlay:SetSize(53,53)
			overlay:SetTexture(136430) -- 136430 = Interface\\Minimap\\MiniMap-TrackingBorder
			overlay:SetPoint("CENTER", MiniMapCraftingOrderIcon, "CENTER", 10, -10)
			local background = MinimapCluster.IndicatorFrame.CraftingOrderFrame:CreateTexture(nil, "BACKGROUND")
			background:SetSize(25,25)
			background:SetTexture(136467) -- 136467 = Interface\\Minimap\\UI-Minimap-Background
			background:SetPoint("CENTER", MiniMapCraftingOrderIcon, "CENTER")
		end

		-- Calendar Button
		if GameTimeFrame then
			local overlay = GameTimeFrame:CreateTexture(nil, "OVERLAY")
			overlay:SetSize(53,53)
			overlay:SetTexture(136430) -- 136430 = Interface\\Minimap\\MiniMap-TrackingBorder
			overlay:SetPoint("CENTER", GameTimeFrame, "CENTER", 10, -10)
			local background = GameTimeFrame:CreateTexture(nil, "BACKGROUND")
			background:SetSize(25,25)
			background:SetTexture(136467) -- 136467 = Interface\\Minimap\\UI-Minimap-Background
			background:SetPoint("CENTER", GameTimeFrame, "CENTER")
			-- Hide the border
			if GameTimeFrame.AddTexture then
				sm.core.button.SetParent(GameTimeFrame.AddTexture, sm.core.button)
			end
		end

		-- Addon compartment Button
		if AddonCompartmentFrame then
			local overlay = AddonCompartmentFrame:CreateTexture(nil, "OVERLAY")
			overlay:SetSize(53,53)
			overlay:SetTexture(136430) -- 136430 = Interface\\Minimap\\MiniMap-TrackingBorder
			overlay:SetPoint("CENTER", AddonCompartmentFrame, "CENTER", 10, -10)
			local background = AddonCompartmentFrame:CreateTexture(nil, "BACKGROUND")
			background:SetSize(25,25)
			background:SetTexture(136467) -- 136467 = Interface\\Minimap\\UI-Minimap-Background
			background:SetPoint("CENTER", AddonCompartmentFrame, "CENTER")
			-- Hide the border
			if AddonCompartmentFrame.StateTexture then
				sm.core.button.SetParent(AddonCompartmentFrame.StateTexture, sm.core.button)
			end
			if AddonCompartmentFrame.AddTexture then
				sm.core.button.SetParent(AddonCompartmentFrame.AddTexture, sm.core.button)
			end
		end

		-- Zoom in Button
		if Minimap and Minimap.ZoomIn then
			local overlay = Minimap.ZoomIn:CreateTexture(nil, "OVERLAY")
			overlay:SetSize(53,53)
			overlay:SetTexture(136430) -- 136430 = Interface\\Minimap\\MiniMap-TrackingBorder
			overlay:SetPoint("CENTER", Minimap.ZoomIn, "CENTER", 10, -10)
			local background = Minimap.ZoomIn:CreateTexture(nil, "BACKGROUND")
			background:SetSize(25,25)
			background:SetTexture(136467) -- 136467 = Interface\\Minimap\\UI-Minimap-Background
			background:SetPoint("CENTER", Minimap.ZoomIn, "CENTER")
		end

		-- Zoom out Button
		if Minimap and Minimap.ZoomOut then
			local overlay = Minimap.ZoomOut:CreateTexture(nil, "OVERLAY")
			overlay:SetSize(53,53)
			overlay:SetTexture(136430) -- 136430 = Interface\\Minimap\\MiniMap-TrackingBorder
			overlay:SetPoint("CENTER", Minimap.ZoomOut, "CENTER", 10, -10)
			local background = Minimap.ZoomOut:CreateTexture(nil, "BACKGROUND")
			background:SetSize(25,25)
			background:SetTexture(136467) -- 136467 = Interface\\Minimap\\UI-Minimap-Background
			background:SetPoint("CENTER", Minimap.ZoomOut, "CENTER")
		end
	end

	if sm.API.isRetail then
		sm.core.button.SetParent(ExpansionLandingPageMinimapButton, Minimap)
		-- Set parent again to compensate for garbage addons (Edit Mode Expanded) thinking it's a good idea to have wide ranging changes on by default, instead of having everything opt-in like Edit Mode itself...
		hooksecurefunc(ExpansionLandingPageMinimapButton, "SetParent", function()
			if not baggedFrames[ExpansionLandingPageMinimapButton] then
				sm.core.button.SetParent(ExpansionLandingPageMinimapButton, Minimap)
				mod:UpdateDraggables(ExpansionLandingPageMinimapButton)
			end
		end)

		sm.core.button.SetSize(ExpansionLandingPageMinimapButton, 36, 36) -- Shrink the missions button
		-- Stop Blizz changing the icon size || Minimap.lua ExpansionLandingPageMinimapButtonMixin:UpdateIcon() >> SetLandingPageIconFromAtlases() >> self:SetSize()
		hooksecurefunc(ExpansionLandingPageMinimapButton, "SetSize", function()
			sm.core.button.SetSize(ExpansionLandingPageMinimapButton, 36, 36)
		end)
		-- Stop Blizz moving the icon || Minimap.lua ExpansionLandingPageMinimapButtonMixin:UpdateIcon()>> self:UpdateIconForGarrison() >> ApplyGarrisonTypeAnchor() >> anchor:SetPoint()
		hooksecurefunc(ExpansionLandingPageMinimapButton, "UpdateIconForGarrison", function()
			mod:UpdateDraggables(ExpansionLandingPageMinimapButton)
		end)
		-- Stop Blizz moving the icon || Minimap.lua ExpansionLandingPageMinimapButtonMixin:SetLandingPageIconOffset() >> anchor:SetPoint()
		hooksecurefunc(ExpansionLandingPageMinimapButton, "SetLandingPageIconOffset", function()
			mod:UpdateDraggables(ExpansionLandingPageMinimapButton)
		end)
	else
		if MinimapCluster and MinimapCluster.SetEditModeScale then
			hooksecurefunc(MinimapCluster, "SetEditModeScale", function()
				if MinimapCluster.DielFrame then
					sm.core.button.SetScale(MinimapCluster.DielFrame, 1)
					sm.core.button.ClearAllPoints(MinimapCluster.DielFrame)
					mod:UpdateDraggables(MinimapCluster.DielFrame)
				end
			end)
		end
	end

	self:CreateBagUI()

	sm.core:RegisterModuleOptions("Buttons", options, L["Buttons"])

	-- Frame grab is only meant to happen after LOADING_SCREEN_DISABLED
	-- This part is just a fallback in case PLAYER_LOGIN (OnEnable) somehow happens after LOADING_SCREEN_DISABLED
	if not sm.core.LOADING_SCREEN_DISABLED then -- If nil, LOADING_SCREEN_DISABLED already triggered
		self:StartFrameGrab()
	end
end

function mod:OnLoadingScreenOver()
	self:StartFrameGrab() -- This will only run if PLAYER_LOGIN (OnEnable) happens before LOADING_SCREEN_DISABLED
end

--------------------------------------------------------------------------------
-- Button Bag (Drawer)
--

local OnBaggedButtonClick, OnButtonMouseUp

do
	local bagList = {}
	local math_min, math_ceil, math_floor = math.min, math.ceil, math.floor
	local table_sort = table.sort

	local function getButtonSortName(f)
		local n = buttonNicknames[f] or sm.compat.SafeString(f:GetName()) or ""
		local label = blizzButtons[n] or dynamicButtons[n] or n:gsub("^LibDBIcon10_", "")
		return label:lower()
	end

	local function sortBagFrames(a, b)
		return getButtonSortName(a) < getButtonSortName(b)
	end

	local function isMouseOverFrame(frame)
		if not frame or not frame:IsShown() then return false end
		if MouseIsOver then
			return MouseIsOver(frame)
		end
		return frame:IsMouseOver()
	end

	local function bagFrameOnEvent(self, event)
		if event == "GLOBAL_MOUSE_DOWN" and self:IsShown() then
			if not isMouseOverFrame(self) and not isMouseOverFrame(bagButton) then
				self:Hide()
			end
		end
	end

	local function bagFrameOnShow(self)
		self:RegisterEvent("GLOBAL_MOUSE_DOWN")
		mod:UpdateBagLayout()
	end

	local function bagFrameOnHide(self)
		self:UnregisterEvent("GLOBAL_MOUSE_DOWN")
	end

	local function bagButtonOnClick(_, button)
		if button ~= "LeftButton" or not bagFrame then return end
		if bagFrame:IsShown() then
			bagFrame:Hide()
		else
			mod:UpdateBagLayout()
			if #bagList > 0 and mod.db and mod.db.bag and mod.db.bag.enabled then
				bagFrame:Show()
			end
		end
	end

	local function bagButtonOnEnter(self)
		if GameTooltip then
			GameTooltip:SetOwner(self, "ANCHOR_LEFT")
			GameTooltip:SetText(L.buttonBag or "Button Bag", 1, 1, 1)
			GameTooltip:AddLine(L.bagTooltipHint or "Click to toggle minimap button bag", 0.8, 0.8, 0.8, true)
			GameTooltip:AddLine(L.bagAltClickHint or "Alt + Right-Click any minimap button to toggle it in or out of the bag", 0.7, 0.7, 0.7, true)
			GameTooltip:Show()
		end
	end

	local function bagButtonOnLeave()
		if GameTooltip then
			GameTooltip:Hide()
		end
	end

	OnBaggedButtonClick = function(self, button)
		if baggedFrames[self] and mod.db and mod.db.bag and mod.db.bag.autoClose and bagFrame and bagFrame:IsShown() then
			if not (button == "RightButton" and IsAltKeyDown()) then
				bagFrame:Hide()
			end
		end
	end

	OnButtonMouseUp = function(self, button)
		if button ~= "RightButton" or not IsAltKeyDown() then return end
		if not mod.db or not mod.db.controlVisibility or not mod.db.bag or not mod.db.bag.enabled then return end
		local n = buttonNicknames[self] or sm.compat.SafeString(self:GetName())
		if not n or n == "SexyMapButtonBagButton" or n == "SexyMapZoneTextButton" or n == "TimeManagerClockButton" then return end

		local curVis = GetEffectiveVisibility(n, self)
		local newVis
		if curVis == "bag" then
			newVis = (blizzButtons[n] or dynamicButtons[n]) and "always" or "hover"
		else
			newVis = "bag"
		end
		mod.db.visibilitySettings[n] = newVis
		mod:ChangeFrameVisibility(self, newVis)
	end

	function mod:CreateBagUI()
		if bagFrame and bagButton then return end

		-- Drawer panel
		bagFrame = CreateFrame("Frame", "SexyMapButtonBagFrame", UIParent, "BackdropTemplate")
		bagFrame:SetFrameStrata("HIGH")
		bagFrame:SetFrameLevel(20)
		bagFrame:SetClampedToScreen(true)
		bagFrame:EnableMouse(true)
		bagFrame:SetBackdrop({
			bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true,
			tileSize = 16,
			edgeSize = 12,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		bagFrame:SetBackdropColor(0.06, 0.06, 0.08, 0.92)
		bagFrame:SetBackdropBorderColor(0.45, 0.45, 0.5, 0.9)
		bagFrame:SetScript("OnEvent", bagFrameOnEvent)
		bagFrame:SetScript("OnShow", bagFrameOnShow)
		bagFrame:SetScript("OnHide", bagFrameOnHide)
		bagFrame:Hide()

		if UISpecialFrames then
			local found = false
			for i = 1, #UISpecialFrames do
				if UISpecialFrames[i] == "SexyMapButtonBagFrame" then
					found = true
					break
				end
			end
			if not found then
				UISpecialFrames[#UISpecialFrames + 1] = "SexyMapButtonBagFrame"
			end
		end

		-- Minimap bag button
		bagButton = CreateFrame("Button", "SexyMapButtonBagButton", Minimap)
		bagButton:SetSize(31, 31)
		bagButton:SetFrameStrata("MEDIUM")
		bagButton:RegisterForClicks("LeftButtonUp")

		local overlay = bagButton:CreateTexture(nil, "OVERLAY")
		overlay:SetSize(53, 53)
		overlay:SetTexture(136430) -- Interface\\Minimap\\MiniMap-TrackingBorder
		overlay:SetPoint("CENTER", bagButton, "CENTER", 10, -10)

		local background = bagButton:CreateTexture(nil, "BACKGROUND")
		background:SetSize(25, 25)
		background:SetTexture(136467) -- Interface\\Minimap\\UI-Minimap-Background
		background:SetPoint("CENTER", bagButton, "CENTER")

		local icon = bagButton:CreateTexture(nil, "ARTWORK")
		icon:SetSize(18, 18)
		icon:SetTexture(133633) -- Interface\\Icons\\INV_Misc_Bag_08
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		icon:SetPoint("CENTER", bagButton, "CENTER")

		bagButton:SetHighlightTexture(136477) -- Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight

		bagCountText = bagButton:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
		bagCountText:SetPoint("BOTTOMRIGHT", bagButton, "BOTTOMRIGHT", -2, 2)
		bagCountText:Hide()

		bagButton:SetScript("OnClick", bagButtonOnClick)
		bagButton:SetScript("OnEnter", bagButtonOnEnter)
		bagButton:SetScript("OnLeave", bagButtonOnLeave)
		bagButton:Hide()
	end

	function mod:UpdateBagLayout()
		if not bagFrame or not bagButton then return end

		local count = 0
		for i = 1, #animFrames do
			local f = animFrames[i]
			if baggedFrames[f] then
				count = count + 1
				bagList[count] = f
			end
		end
		for i = count + 1, #bagList do
			bagList[i] = nil
		end

		local bagDb = mod.db and mod.db.bag
		local enabled = bagDb and bagDb.enabled

		if bagCountText then
			if enabled and bagDb.showCount and count > 0 then
				bagCountText:SetText(count)
				bagCountText:Show()
			else
				bagCountText:Hide()
			end
		end

		if not enabled or count == 0 then
			if bagFrame:IsShown() then
				bagFrame:Hide()
			end
			bagButton:Hide()
			return
		end

		bagButton:Show()

		table_sort(bagList, sortBagFrames)

		local maxCols = bagDb.columns or 4
		if maxCols < 1 then
			maxCols = 1
		elseif maxCols > 12 then
			maxCols = 12
		end
		local cols = math_min(maxCols, count)
		local rows = math_ceil(count / cols)
		local btnSize = 32
		local spacing = 4
		local cellSize = btnSize + spacing
		local padding = 8

		local width = padding * 2 + cols * cellSize - spacing
		local height = padding * 2 + rows * cellSize - spacing
		bagFrame:SetSize(width, height)

		local bagStrata = bagFrame:GetFrameStrata()
		local bagLevel = bagFrame:GetFrameLevel() + 5
		local deferred = false
		for i = 1, count do
			local f = bagList[i]
			local col = (i - 1) % cols
			local row = math_floor((i - 1) / cols)
			local x = padding + col * cellSize + (btnSize / 2)
			local y = -(padding + row * cellSize + (btnSize / 2))

			if InCombatLockdown() and f.IsProtected and f:IsProtected() then
				deferred = true
			else
				sm.core.button.ClearAllPoints(f)
				sm.core.button.SetPoint(f, "CENTER", bagFrame, "TOPLEFT", x, y)
				sm.core.button.SetScale(f, 1)
				if f.SetFixedFrameStrata then
					f:SetFixedFrameStrata(false)
				end
				if f.SetFixedFrameLevel then
					f:SetFixedFrameLevel(false)
				end
				sm.core.button.SetFrameStrata(f, bagStrata)
				sm.core.button.SetFrameLevel(f, bagLevel)
				f:EnableMouse(true)
				f:SetAlpha(1)
				f:Show()
			end
		end
		if deferred then
			sm.compat.RunOutOfCombat("BagLayout", mod.UpdateBagLayout, mod)
		end

		local dir = bagDb.direction or "AUTO"
		if dir == "AUTO" then
			local bx = sm.compat.SafeNumber((bagButton:GetCenter()))
			local ux = UIParent and sm.compat.SafeNumber((UIParent:GetCenter()))
			if bx and ux and bx < ux then
				dir = "RIGHT"
			else
				dir = "LEFT"
			end
		end

		bagFrame:ClearAllPoints()
		if dir == "RIGHT" then
			bagFrame:SetPoint("LEFT", bagButton, "RIGHT", 6, 0)
		elseif dir == "LEFT" then
			bagFrame:SetPoint("RIGHT", bagButton, "LEFT", -6, 0)
		elseif dir == "UP" then
			bagFrame:SetPoint("BOTTOM", bagButton, "TOP", 0, 6)
		elseif dir == "DOWN" then
			bagFrame:SetPoint("TOP", bagButton, "BOTTOM", 0, -6)
		else
			bagFrame:SetPoint("RIGHT", bagButton, "LEFT", -6, 0)
		end
	end

	function mod:RefreshAllBagStates()
		if mod.db and mod.db.controlVisibility then
			for i = 1, #animFrames do
				local f = animFrames[i]
				local n = buttonNicknames[f] or sm.compat.SafeString(f:GetName())
				if n and n ~= "TimeManagerClockButton" then
					mod:ChangeFrameVisibility(f, GetEffectiveVisibility(n, f))
				end
			end
		end
		mod:UpdateBagLayout()
	end
end

--------------------------------------------------------------------------------
-- Fading
--

local OnFinished, KillAnimation
local fadeStop = false -- Use a variable to prevent fadeout/in when moving the mouse around minimap/icons
do
	local restoreGarrisonButtonAnimation = false

	OnFinished = function(anim)
		-- Work around issues with buttons that have a pulse/fade ring animation.
		if restoreGarrisonButtonAnimation and anim:GetParent():GetName() == "ExpansionLandingPageMinimapButton" then
			anim:GetParent().MinimapLoopPulseAnim:Play()
			restoreGarrisonButtonAnimation = false
		end
	end

	KillAnimation = function(n, f)
		-- Work around issues with buttons that have a pulse/fade ring animation.
		if n == "ExpansionLandingPageMinimapButton" and (f.MinimapLoopPulseAnim:IsPlaying() or restoreGarrisonButtonAnimation) then
			restoreGarrisonButtonAnimation = true
			f.MinimapLoopPulseAnim:Stop()
			return f.MinimapLoopPulseAnim
		end
	end

	function mod:ShowAllButtons()
		if not mod.db.controlVisibility or fadeStop or moving then return end

		for i = 1, #animFrames do
			local f = animFrames[i]
			if not baggedFrames[f] then
				local n = buttonNicknames[f] or sm.compat.SafeString(f:GetName())
				if GetEffectiveVisibility(n, f) == "hover" then
					local fadeOut = fadeOutAnims[f]
					if fadeOut then
						fadeOut:Stop()
					end

					local anim = KillAnimation(n, f)

					f:SetAlpha(1)
					if anim then
						OnFinished(anim)
					end
				end
			end
		end
	end

	function mod:HideAllButtons()
		if not mod.db.controlVisibility or moving then return end
		local focus = GetMouseFocus and GetMouseFocus() or GetMouseFoci and GetMouseFoci()[1] -- Minimap or Minimap icons including nil checks to compensate for other addons
		if focus and not focus:IsForbidden() then
			local focusName = sm.compat.SafeString(focus:GetName())
			local parent = focus:GetParent()
			local parentValid = parent and not parent:IsForbidden()
			local parentName = parentValid and sm.compat.SafeString(parent:GetName()) or nil
			local grandParent = parentValid and parent:GetParent() or nil
			if focus == Minimap
				or parent == Minimap
				or grandParent == Minimap
				or buttonNicknames[focus]
				or (parent and buttonNicknames[parent])
				or focusName == "Minimap"
				or (parentName and parentName:find("Mini[Mm]ap"))
			then
				fadeStop = true
				return
			end
		end
		fadeStop = false

		for i = 1, #animFrames do
			local f = animFrames[i]
			if not baggedFrames[f] then
				local n = buttonNicknames[f] or sm.compat.SafeString(f:GetName())

				if GetEffectiveVisibility(n, f) == "hover" then
					if n ~= "GameTimeFrame" or (n == "GameTimeFrame" and (C_Calendar and C_Calendar.GetNumPendingInvites and C_Calendar.GetNumPendingInvites() or 0) < 1) then
						local fadeOut = fadeOutAnims[f]
						if fadeOut then
							fadeOut:Play()
						end

						KillAnimation(n, f)
					end
				end
			end
		end
	end

	local OnEnter = function(self)
		if baggedFrames[self] then return end
		mod:ShowAllButtons()
	end

	local OnLeave = function(self)
		if baggedFrames[self] then return end
		mod:HideAllButtons()
	end

	local hideFrame = CreateFrame("Frame") -- Dummy frame we use for hiding buttons to prevent other addons re-showing them
	hideFrame:Hide()
	-- XXX hopefuly temporary workaround for line 376 of Minimap.lua
	hideFrame.Layout = function() end
	local layoutHost = CreateFrame("Frame", nil, Minimap)
	layoutHost:SetAllPoints(Minimap)
	layoutHost.Layout = hideFrame.Layout

	function mod:NewFrame(f, isThirdParty)
		if not f or seenFrames[f] then return end
		if f.IsForbidden and f:IsForbidden() then return end
		seenFrames[f] = true
		local n = buttonNicknames[f] or sm.compat.SafeString(f:GetName())
		if isThirdParty and n then
			addonButtons[n] = true
		end
		-- Add Blizz buttons, LibDBIcon buttons, and scanned third-party minimap buttons
		if n and (blizzButtons[n] or dynamicButtons[n] or n:find("LibDBIcon") or addonButtons[n]) then
			framesByName[n] = f

			-- Create the animation
			local fadeOut = f:CreateAnimationGroup()
			fadeOutAnims[f] = fadeOut
			local smAlphaAnimOut = fadeOut:CreateAnimation("Alpha")
			smAlphaAnimOut:SetOrder(1)
			smAlphaAnimOut:SetDuration(0.2)
			smAlphaAnimOut:SetFromAlpha(1)
			smAlphaAnimOut:SetToAlpha(0)
			smAlphaAnimOut:SetStartDelay(1)
			fadeOut:SetToFinalAlpha(true)

			-- Work around issues with buttons that have a pulse/fade ring animation.
			if n == "ExpansionLandingPageMinimapButton" then
				fadeOut:SetScript("OnFinished", OnFinished)
			end
			-- These frames are parented to MinimapCluster, if the map scale is changed they won't drag properly, so we parent to Minimap
			if n == "MiniMapInstanceDifficulty" or n == "GuildInstanceDifficulty" or n == "MiniMapChallengeMode" then
				f:ClearAllPoints()
				f:SetParent(Minimap)
				f:SetPoint("CENTER", Minimap, "CENTER", -60, 55)
			elseif n == "MiniMapMailFrame" or n == "CraftingOrder" or f.layoutIndex then
				f:SetParent(layoutHost)
			elseif buttonNicknames[f] or n == "AddonCompartmentFrame" then
				f:SetParent(Minimap)
			end

			animFrames[#animFrames+1] = f

			-- Hook bag auto-close and Alt+Right-Click quick toggle
			if n ~= "SexyMapButtonBagButton" and n ~= "SexyMapZoneTextButton" and n ~= "TimeManagerClockButton" then
				if f.HasScript and f:HasScript("OnClick") then
					f:HookScript("OnClick", OnBaggedButtonClick)
				end
				if f.HasScript and f:HasScript("OnMouseUp") then
					f:HookScript("OnMouseUp", OnButtonMouseUp)
				end
			end

			-- Configure fading
			if n == "TimeManagerClockButton" then -- This is disgusting but have to work around other addons messing with it
				hooksecurefunc(f, "SetParent", function(self)
					local vis = mod.db.visibilitySettings[n] or "hover"
					if vis == "always" then
						sm.core.button.SetParent(self, Minimap)
						self:SetAlpha(1)
					elseif vis == "never" then
						sm.core.button.SetParent(self, hideFrame)
					else
						sm.core.button.SetParent(self, Minimap)
						self:SetAlpha(0)
					end
				end)
				f:SetParent(Minimap) -- Run the hook
			elseif mod.db.controlVisibility then
				self:ChangeFrameVisibility(f, GetEffectiveVisibility(n, f))
			end

			-- Don't add config or moving capability to the Zone Text and Clock buttons, handled in their own modules
			if n ~= "SexyMapZoneTextButton" and n ~= "TimeManagerClockButton" then
				self:AddButtonOptions(n)

				-- Configure dragging
				if n == "MiniMapTracking" then
					if MiniMapTrackingButton then
						self:MakeMovable(MiniMapTrackingButton, f)
					elseif MinimapCluster and MinimapCluster.Tracking and MinimapCluster.Tracking.Button then
						self:MakeMovable(MinimapCluster.Tracking.Button, f)
					end
				else
					self:MakeMovable(f)
				end
			end
		end
		f:HookScript("OnEnter", OnEnter)
		f:HookScript("OnLeave", OnLeave)
	end

	local frameParents = {} -- Store the original button parents for restoration
	local framePoints = setmetatable({}, { __mode = "k" }) -- Store original button anchors before bagging
	local frameStrata = setmetatable({}, { __mode = "k" }) -- Store original frame strata before bagging
	local frameLevels = setmetatable({}, { __mode = "k" }) -- Store original frame level before bagging
	local frameFixedStrata = setmetatable({}, { __mode = "k" }) -- Store original fixed frame strata flag before bagging
	local frameFixedLevel = setmetatable({}, { __mode = "k" }) -- Store original fixed frame level flag before bagging

	local function restoreSavedPoint(frame)
		local savedPoint = framePoints[frame]
		if savedPoint then
			framePoints[frame] = nil
			sm.core.button.ClearAllPoints(frame)
			sm.core.button.SetPoint(frame, savedPoint[1], savedPoint[2], savedPoint[3], savedPoint[4], savedPoint[5])
		elseif not mod.db.allowDragging then
			sm.core.button.ClearAllPoints(frame)
			sm.core.button.SetPoint(frame, "CENTER", Minimap, "CENTER", 0, 0)
		end
	end

	local function restoreSavedStrataLevel(frame)
		if frame.SetFixedFrameStrata then
			frame:SetFixedFrameStrata(false)
		end
		if frame.SetFixedFrameLevel then
			frame:SetFixedFrameLevel(false)
		end
		if frameStrata[frame] then
			sm.core.button.SetFrameStrata(frame, frameStrata[frame])
			frameStrata[frame] = nil
		end
		if frameLevels[frame] then
			sm.core.button.SetFrameLevel(frame, frameLevels[frame])
			frameLevels[frame] = nil
		end
		if frameFixedStrata[frame] ~= nil then
			if frame.SetFixedFrameStrata then
				frame:SetFixedFrameStrata(frameFixedStrata[frame])
			end
			frameFixedStrata[frame] = nil
		end
		if frameFixedLevel[frame] ~= nil then
			if frame.SetFixedFrameLevel then
				frame:SetFixedFrameLevel(frameFixedLevel[frame])
			end
			frameFixedLevel[frame] = nil
		end
	end

	function mod:ChangeFrameVisibility(frame, vis)
		if not frame then return end
		local name = buttonNicknames[frame] or sm.compat.SafeString(frame:GetName())
		if name == "SexyMapButtonBagButton" and vis == "bag" then
			vis = "always"
		end
		if vis == "bag" and (not mod.db or not mod.db.bag or not mod.db.bag.enabled) then
			vis = "hover"
		end
		if InCombatLockdown() and frame.IsProtected and frame:IsProtected() and (vis == "never" or vis == "bag" or frameParents[frame] or baggedFrames[frame]) then
			sm.compat.RunOutOfCombat("Vis_" .. tostring(frame), mod.ChangeFrameVisibility, mod, frame, vis)
			return
		end
		local wasBagged = baggedFrames[frame]
		if vis == "bag" then
			if not bagFrame then
				self:CreateBagUI()
			end
			if not framePoints[frame] and frame.GetPoint then
				local p, rel, rp, x, y = frame:GetPoint(1)
				if p and rel and rel ~= bagFrame then
					framePoints[frame] = { p, rel, rp, x, y }
				end
			end
			if not frameStrata[frame] and frame.GetFrameStrata then
				frameStrata[frame] = frame:GetFrameStrata()
			end
			if not frameLevels[frame] and frame.GetFrameLevel then
				frameLevels[frame] = frame:GetFrameLevel()
			end
			if frameFixedStrata[frame] == nil and frame.HasFixedFrameStrata then
				frameFixedStrata[frame] = frame:HasFixedFrameStrata()
			end
			if frameFixedLevel[frame] == nil and frame.HasFixedFrameLevel then
				frameFixedLevel[frame] = frame:HasFixedFrameLevel()
			end
			if not frameParents[frame] then
				frameParents[frame] = frame:GetParent()
			end
			sm.core.button.SetParent(frame, bagFrame)
			baggedFrames[frame] = true
			local fadeOut = fadeOutAnims[frame]
			if fadeOut then
				fadeOut:Stop()
			end
			if frame.MinimapLoopPulseAnim or frame.EyeHighlightAnim then
				KillAnimation(name, frame)
				frame:SetAlpha(1)
				OnFinished(frame.MinimapLoopPulseAnim or frame.EyeHighlightAnim)
			else
				frame:SetAlpha(1)
			end
			frame:Show()
			self:UpdateBagLayout()
		elseif vis == "always" then
			if wasBagged then
				baggedFrames[frame] = nil
			end
			if frameParents[frame] then
				sm.core.button.SetParent(frame, frameParents[frame])
				frameParents[frame] = nil
			end
			if frame.MinimapLoopPulseAnim or frame.EyeHighlightAnim then
				KillAnimation(name, frame)
				frame:SetAlpha(1)
				OnFinished(frame.MinimapLoopPulseAnim or frame.EyeHighlightAnim)
			else
				frame:SetAlpha(1)
			end
			if wasBagged or framePoints[frame] or frameStrata[frame] or frameLevels[frame] or frameFixedStrata[frame] ~= nil or frameFixedLevel[frame] ~= nil then
				restoreSavedStrataLevel(frame)
				sm.core.button.SetScale(frame, mod.db.scale or 1)
				restoreSavedPoint(frame)
				frame:Show()
				self:UpdateDraggables(frame)
				if wasBagged then
					self:UpdateBagLayout()
				end
			end
		elseif vis == "never" then
			if wasBagged then
				baggedFrames[frame] = nil
			end
			if not frameParents[frame] then
				frameParents[frame] = frame:GetParent()
			end
			sm.core.button.SetParent(frame, hideFrame)
			if wasBagged then
				self:UpdateBagLayout()
			end
		else
			if wasBagged then
				baggedFrames[frame] = nil
			end
			if frameParents[frame] then
				sm.core.button.SetParent(frame, frameParents[frame])
				frameParents[frame] = nil
			end
			if frame.MinimapLoopPulseAnim or frame.EyeHighlightAnim then
				KillAnimation(name, frame)
				frame:SetAlpha(0)
				OnFinished(frame.MinimapLoopPulseAnim or frame.EyeHighlightAnim)
			else
				frame:SetAlpha(0)
			end
			if wasBagged or framePoints[frame] or frameStrata[frame] or frameLevels[frame] or frameFixedStrata[frame] ~= nil or frameFixedLevel[frame] ~= nil then
				restoreSavedStrataLevel(frame)
				sm.core.button.SetScale(frame, mod.db.scale or 1)
				restoreSavedPoint(frame)
				frame:Show()
				self:UpdateDraggables(frame)
				if wasBagged then
					self:UpdateBagLayout()
				end
			end
		end
	end

	ButtonFadeOut = OnLeave
end

--------------------------------------------------------------------------------
-- Dragging
--

local dragFrame = CreateFrame("Frame")

do
	local getCurrentAngle = function(parent, bx, by)
		local mx, my = parent:GetCenter()
		if not mx or not my or not bx or not by then return 0 end
		local h, w = (by - my), (bx - mx)
		if w == 0 then w = 0.001 end -- Prevent /0
		local angle = atan(h / w)
		if w < 0 then
			angle = angle + 180
		end
		return angle
	end

	local setPosition = function(frame, angle)
		local radius = (Minimap:GetWidth() / 2) + (mod.db.radius or 10)
		local bx, by = sm.shapes:GetPosition(angle, radius)
		frame:SetScale(mod.db.scale or 1)

		frame:ClearAllPoints()
		frame:SetPoint("CENTER", Minimap, "CENTER", bx, by)
	end

	local updatePosition = function()
		local x, y = GetCursorPosition()
		x, y = x / Minimap:GetEffectiveScale(), y / Minimap:GetEffectiveScale()
		local angle = getCurrentAngle(Minimap, x, y)
		local name = buttonNicknames[moving] or sm.compat.SafeString(moving:GetName())
		if name then
			mod.db.dragPositions[name] = angle
		end
		setPosition(moving, angle)
	end

	local OnDragStart = function(frame)
		if mod.db.lockDragging or not mod.db.allowDragging or baggedFrames[frame] then return end

		moving = frame
		fadeStop = true
		for i = 1, #animFrames do
			local f = animFrames[i]
			if not baggedFrames[f] then
				local n = buttonNicknames[f] or sm.compat.SafeString(f:GetName())
				if GetEffectiveVisibility(n, f) == "hover" then
					local fadeOut = fadeOutAnims[f]
					if fadeOut then
						fadeOut:Stop()
					end

					local anim = KillAnimation(n, f)

					f:SetAlpha(1)
					if anim then
						OnFinished(anim)
					end
				end
			end
		end
		dragFrame:SetScript("OnUpdate", updatePosition)
	end
	local OnDragStop = function()
		local wasBagButton = (moving == bagButton)
		dragFrame:SetScript("OnUpdate", nil)
		moving = nil
		fadeStop = false
		if wasBagButton and bagFrame and bagFrame:IsShown() then
			mod:UpdateBagLayout()
		end
		ButtonFadeOut() -- Call the fade out function
	end

	function mod:MakeMovable(frame, altFrame)
		frame:EnableMouse(true)
		frame:RegisterForDrag("LeftButton")
		if altFrame then
			frame:SetScript("OnDragStart", function()
				OnDragStart(altFrame)
			end)
		else
			frame:SetScript("OnDragStart", OnDragStart)
		end
		frame:SetScript("OnDragStop", OnDragStop)
		self:UpdateDraggables(altFrame or frame)
	end

	function mod:UpdateDraggables(frame)
		if not mod.db.allowDragging then
			if frame and not baggedFrames[frame] then
				local name = buttonNicknames[frame] or sm.compat.SafeString(frame:GetName())
				local angle = name and mod.db.dragPositions[name]
				if angle then
					setPosition(frame, angle)
				end
			end
			return
		end

		mod:ShowAllButtons()

		if frame then
			if not baggedFrames[frame] then
				local x, y = frame:GetCenter()
				local name = buttonNicknames[frame] or sm.compat.SafeString(frame:GetName())
				local angle = (name and mod.db.dragPositions[name]) or getCurrentAngle(Minimap, x, y)
				if angle then
					setPosition(frame, angle)
				end
			end
		else
			for i = 1, #animFrames do
				local f = animFrames[i]
				if not baggedFrames[f] then
					local n = buttonNicknames[f] or sm.compat.SafeString(f:GetName())
					-- Don't move the Clock or Zone Text when changing shape/preset
					if n ~= "SexyMapZoneTextButton" and n ~= "TimeManagerClockButton" then
						local x, y = f:GetCenter()
						local angle = (n and mod.db.dragPositions[n]) or getCurrentAngle(Minimap, x, y)
						if angle then
							setPosition(f, angle)
						end
					end
				end
			end
		end

		mod:HideAllButtons()

	end
end

--------------------------------------------------------------------------------
-- Button grab
--

do
	local buttonTable = {}
	local function addButtonFrame(frame)
		if frame then
			buttonTable[#buttonTable+1] = frame
		end
	end

	addButtonFrame(Minimap)
	addButtonFrame(TimeManagerClockButton)
	addButtonFrame(GameTimeFrame)
	addButtonFrame(MinimapCluster and MinimapCluster.Tracking)
	addButtonFrame(MinimapCluster and MinimapCluster.Tracking and MinimapCluster.Tracking.Button)
	addButtonFrame(Minimap and Minimap.ZoomIn)
	addButtonFrame(Minimap and Minimap.ZoomOut)
	addButtonFrame(AddonCompartmentFrame)
	addButtonFrame(MinimapCluster and MinimapCluster.IndicatorFrame and MinimapCluster.IndicatorFrame.MailFrame)
	if sm.API.isRetail then
		addButtonFrame(MinimapCluster and MinimapCluster.InstanceDifficulty)
		addButtonFrame(MinimapCluster and MinimapCluster.IndicatorFrame and MinimapCluster.IndicatorFrame.CraftingOrderFrame)
		addButtonFrame(ExpansionLandingPageMinimapButton)
	else
		addButtonFrame(MinimapCluster and MinimapCluster.DielFrame)
	end

	local scanIgnoreList = {
		MinimapZoomIn = true,
		MinimapZoomOut = true,
		MinimapBackdrop = true,
		MiniMapBattlefieldFrame = true,
		QueueStatusButton = true,
		MiniMapLFGFrame = true,
		TimeManagerClockButton = true,
		GameTimeFrame = true,
		AddonCompartmentFrame = true,
		MiniMapTracking = true,
		MiniMapMailFrame = true,
		MiniMapWorldMapButton = true,
		ExpansionLandingPageMinimapButton = true,
		GuildInstanceDifficulty = true,
		MiniMapInstanceDifficulty = true,
		MiniMapChallengeMode = true,
	}

	local function ScanMinimapChildren()
		if not Minimap or not Minimap.GetChildren then return end
		local children = { Minimap:GetChildren() }
		for i = 1, #children do
			local child = children[i]
			if child and not seenFrames[child]
				and not (child.IsForbidden and child:IsForbidden())
				and not (child.IsProtected and child:IsProtected())
				and not buttonNicknames[child]
				and child.GetObjectType and child:GetObjectType() == "Button"
				and child.IsMouseEnabled and child:IsMouseEnabled()
				and child.IsShown and child:IsShown()
			then
				local cname = sm.compat.SafeString(child:GetName())
				if cname and cname ~= ""
					and not cname:find("^SexyMap")
					and not scanIgnoreList[cname]
					and not blizzButtons[cname]
					and not dynamicButtons[cname]
				then
					mod:NewFrame(child, true)
				end
			end
		end
	end

	function mod:AddButton(_, button)
		self:NewFrame(button)
	end

	local function CheckCalendar()
		if not mod.db.controlVisibility then return end
		local vis = mod.db.visibilitySettings.GameTimeFrame
		if not vis or vis == "hover" then
			if (C_Calendar and C_Calendar.GetNumPendingInvites and C_Calendar.GetNumPendingInvites() or 0) < 1 then
				mod:ChangeFrameVisibility(GameTimeFrame, "hover")
			else
				mod:ChangeFrameVisibility(GameTimeFrame, "always")
			end
		end
	end

	function mod:StartFrameGrab()
		if bagButton then
			mod:NewFrame(bagButton)
		end

		for i = 1, #buttonTable do
			if buttonTable[i] then
				mod:NewFrame(buttonTable[i])
			end
		end

		if ldbi then
			local ldbiTbl = ldbi:GetButtonList()
			for i = 1, #ldbiTbl do
				local btn = ldbi:GetMinimapButton(ldbiTbl[i])
				if btn then
					mod:NewFrame(btn)
				end
			end
			ldbi.RegisterCallback(mod, "LibDBIcon_IconCreated", "AddButton")
		end

		ScanMinimapChildren()
		if C_Timer and C_Timer.After then
			C_Timer.After(2, ScanMinimapChildren)
		end

		mod:UpdateBagLayout()

		-- If calendar is set to "hover" and we have pending invites, force show it
		local frame = CreateFrame("Frame")
		frame:SetScript("OnEvent", CheckCalendar)
		frame:RegisterEvent("CALENDAR_UPDATE_PENDING_INVITES")
		frame:RegisterEvent("CALENDAR_ACTION_PENDING")
		CheckCalendar()

		mod.StartFrameGrab = nil
	end
end

