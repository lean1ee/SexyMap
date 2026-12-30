
local _, sm = ...
sm.hudmap = {}

local mod = sm.hudmap
local L = sm.L

local updateFrame = CreateFrame("Frame")
local updateRotations, HudMapCluster

local function applyHudBinding(key)
	local oldKey = GetBindingKey("TOGGLESEXYMAPGATHERMAP")
	if oldKey and oldKey ~= "" then
		SetBinding(oldKey)
	end
	if key and key ~= "" then
		SetBinding(key, "TOGGLESEXYMAPGATHERMAP")
	end
	SaveBindings(GetCurrentBindingSet())
end

local function onShow(self)
	self.rotSettings = C_CVar.GetCVar("rotateMinimap")
	C_CVar.SetCVar("rotateMinimap", "1")

	self.prevMinimapAlpha = Minimap:GetAlpha()
	self.prevMinimapMouse = Minimap:IsMouseEnabled()
	if not sm.core.db or (not sm.core.db.point and not sm.core.db.useEditMode) then
		local p, relTo, rp, x, y = Minimap:GetPoint()
		self.prevPoint, self.prevRelTo, self.prevRelPoint, self.prevX, self.prevY = p, relTo, rp, x, y
	else
		self.prevPoint = nil
	end

	SexyMap:EnterHUD()
	SexyMap:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	SexyMap:ApplyTemporaryScale(mod.db.scale or 1.4)
	Minimap:SetAlpha(mod.db.alpha or 0.7)
	Minimap:EnableMouse(false)

	if mod.db.useGatherMate ~= false and GatherMate2 and GatherMate2.GetModule then
		local display = GatherMate2:GetModule("Display", true)
		if display and display.ChangedVars then
			display:ChangedVars(nil, "ROTATE_MINIMAP", "1")
		end
	end

	if mod.db.useRoutes ~= false and Routes and Routes.CVAR_UPDATE then
		Routes:CVAR_UPDATE(nil, "ROTATE_MINIMAP", "1")
	end

	self:SetAlpha(mod.db.alpha or 0.7)
	mod:SetScales()
	mod:UpdateColors()
	updateFrame:SetScript("OnUpdate", updateRotations)
end

local function onHide(self, force)
	updateFrame:SetScript("OnUpdate", nil)

	if self.rotSettings ~= nil then
		C_CVar.SetCVar("rotateMinimap", self.rotSettings)
	end

	SexyMap:ExitHUD()
	if self.prevPoint and (not sm.core.db or (not sm.core.db.point and not sm.core.db.useEditMode)) then
		SexyMap:SetPoint(self.prevPoint, self.prevRelTo or UIParent, self.prevRelPoint, self.prevX, self.prevY)
	end
	Minimap:SetAlpha(self.prevMinimapAlpha or 1)
	Minimap:EnableMouse(self.prevMinimapMouse ~= false)

	if (force or mod.db.useGatherMate ~= false) and GatherMate2 and GatherMate2.GetModule then
		local display = GatherMate2:GetModule("Display", true)
		if display and display.ChangedVars and self.rotSettings ~= nil then
			display:ChangedVars(nil, "ROTATE_MINIMAP", self.rotSettings)
		end
	end

	if (force or mod.db.useRoutes ~= false) and Routes and Routes.CVAR_UPDATE and self.rotSettings ~= nil then
		Routes:CVAR_UPDATE(nil, "ROTATE_MINIMAP", self.rotSettings)
	end
end

local options = {
	type = "group",
	name = "HudMap",
	args = {
		desc = {
			type = "description",
			order = 0,
			name = L["Enable a HUD minimap. This is very useful for gathering resources, but for technical reasons, the HUD map and the normal minimap can't be shown at the same time. Showing the HUD map will turn off the normal minimap."]
		},
		enable = {
			type = "toggle",
			name = L["Enable Hudmap"],
			order = 1,
			get = function()
				return HudMapCluster and HudMapCluster:IsShown() or false
			end,
			set = function(info, v)
				mod:Toggle(v)
			end,
		},
		binding = {
			type = "keybinding",
			name = L["Keybinding"],
			order = 2,
			get = function()
				return GetBindingKey("TOGGLESEXYMAPGATHERMAP")
			end,
			set = function(info, v)
				sm.compat.RunOutOfCombat("HudMapBinding", applyHudBinding, v)
			end
		},
		color = {
			type = "color",
			hasAlpha = true,
			order = 3,
			name = L["HUD Color"],
			get = function()
				local c = mod.db.hudColor
				return c.r or 0, c.g or 1, c.b or 0, c.a or 1
			end,
			set = function(info, r, g, b, a)
				local c = mod.db.hudColor
				c.r, c.g, c.b, c.a = r, g, b, a
				mod:UpdateColors()
			end
		},
		textcolor = {
			type = "color",
			hasAlpha = true,
			name = L["Text Color"],
			order = 4,
			get = function()
				local c = mod.db.textColor
				return c.r or 0, c.g or 1, c.b or 0, c.a or 1
			end,
			set = function(info, r, g, b, a)
				local c = mod.db.textColor
				c.r, c.g, c.b, c.a = r, g, b, a
				mod:UpdateColors()
			end
		},
		scale = {
			type = "range",
			name = L["Scale"],
			order = 5,
			min = 1.0,
			max = 3.0,
			step = 0.1,
			bigStep = 0.1,
			get = function()
				return mod.db.scale
			end,
			set = function(info, v)
				mod.db.scale = v
				mod:SetScales()
			end
		},
		alpha = {
			type = "range",
			name = L["Opacity"],
			order = 6,
			min = 0,
			max = 1,
			step = 0.01,
			bigStep = 0.01,
			get = function()
				return mod.db.alpha
			end,
			set = function(info, v)
				mod.db.alpha = v
				if HudMapCluster then
					HudMapCluster:SetAlpha(v)
					if HudMapCluster:IsShown() then
						Minimap:SetAlpha(v)
					end
				end
				mod:UpdateColors()
			end
		},
		addonsHeader = {
			order = 7,
			type = "header",
			name = ADDONS,
		},
		addonDesc = {
			type = "description",
			name = L["The HudMap supports several addons. If you have any of the addons below installed, they will be shown on the HudMap."],
			order = 8
		},
		gathermate = {
			type = "toggle",
			order = 105,
			name = "GatherMate2",
			width = "full",
			disabled = function()
				return GatherMate2 == nil
			end,
			get = function()
				return mod.db.useGatherMate ~= false
			end,
			set = function(info, v)
				mod.db.useGatherMate = v
				if HudMapCluster and HudMapCluster:IsShown() then
					onHide(HudMapCluster, true)
					onShow(HudMapCluster)
				end
			end
		},
		routes = {
			type = "toggle",
			name = "Routes",
			width = "full",
			order = 110,
			disabled = function()
				return Routes == nil
			end,
			get = function()
				return mod.db.useRoutes ~= false
			end,
			set = function(info, v)
				mod.db.useRoutes = v
				if HudMapCluster and HudMapCluster:IsShown() then
					onHide(HudMapCluster, true)
					onShow(HudMapCluster)
				end
			end
		},
	}
}

local directions = {}
local playerDot

local coloredTextures = {}
local gatherCircle, gatherLine
local indicators = {"N", "NE", "E", "SE", "S", "SW", "W", "NW"}

do
	local target = 1 / 90
	local total = 0
	local sin, cos = math.sin, math.cos

	function updateRotations(_, t)
		total = total + t
		if total < target then return end
		total = 0

		-- Sometimes, somehow, rotating gets turned off, so force it on when HudMap is on
		if C_CVar.GetCVar("rotateMinimap") == "0" then
			C_CVar.SetCVar("rotateMinimap", "1")
		end

		local bearing = sm.compat.SafeNumber(GetPlayerFacing())
		if not bearing then return end

		for i = 1, #directions do
			local v = directions[i]
			local angle = v.rad + bearing
			local x, y = sin(angle), cos(angle)
			v:ClearAllPoints()
			v:SetPoint("CENTER", HudMapCluster, "CENTER", x * v.radius, y * v.radius)
		end
	end
end

function mod:OnInitialize(profile)
	if type(profile.hudmap) ~= "table" then
		profile.hudmap = {
			hudColor = {},
			textColor = {r = 0.5, g = 1, b = 0.5, a = 1},
			scale = 1.4,
			alpha = 0.7
		}
	end
	if type(profile.hudmap.hudColor) ~= "table" then
		profile.hudmap.hudColor = {}
	end
	if type(profile.hudmap.textColor) ~= "table" then
		profile.hudmap.textColor = {r = 0.5, g = 1, b = 0.5, a = 1}
	end
	self.db = profile.hudmap
end

function mod:OnEnable()
	sm.core:RegisterModuleOptions("HudMap", options, "HudMap")

	HudMapCluster = CreateFrame("Frame", "HudMapCluster", UIParent)
	HudMapCluster:SetWidth(140)
	HudMapCluster:SetHeight(140)
	HudMapCluster:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	HudMapCluster:SetFrameStrata("LOW")
	HudMapCluster:SetFrameLevel(Minimap:GetFrameLevel() + 5)
	HudMapCluster:SetAlpha(mod.db.alpha or 0.7)
	HudMapCluster:EnableMouse(false)

	BINDING_HEADER_SexyMap = "SexyMap"
	BINDING_NAME_TOGGLESEXYMAPGATHERMAP = L["Toggle HudMap On/Off"]

	gatherCircle = HudMapCluster:CreateTexture(nil, "OVERLAY")
	gatherCircle:SetTexture([[SPELLS\CIRCLE.BLP]])
	gatherCircle:SetBlendMode("ADD")
	gatherCircle:SetPoint("CENTER")
	local circleSize = 140 * 0.45
	gatherCircle:SetWidth(circleSize)
	gatherCircle:SetHeight(circleSize)
	gatherCircle.alphaFactor = 0.5
	tinsert(coloredTextures, gatherCircle)

	gatherLine = HudMapCluster:CreateTexture("GatherLine", "OVERLAY")
	gatherLine:SetTexture(130871) -- Interface\\BUTTONS\\WHITE8X8
	gatherLine:SetBlendMode("ADD")
	local nudge = 0.65
	gatherLine:SetPoint("BOTTOM", HudMapCluster, "CENTER", 0, nudge)
	gatherLine:SetWidth(0.2)
	gatherLine:SetHeight((140 * 0.48) - nudge)
	tinsert(coloredTextures, gatherLine)

	playerDot = HudMapCluster:CreateTexture(nil, "OVERLAY")
	playerDot:SetTexture([[Interface\GLUES\MODELS\UI_Tauren\gradientCircle.blp]])
	playerDot:SetBlendMode("ADD")
	playerDot:SetPoint("CENTER")
	playerDot.alphaFactor = 2
	tinsert(coloredTextures, playerDot)

	local compassRadius = 140 * 0.48
	for k, v in ipairs(indicators) do
		local rot = (0.785398163 * (k - 1))
		local ind = HudMapCluster:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		local x, y = math.sin(rot), math.cos(rot)
		ind:SetPoint("CENTER", HudMapCluster, "CENTER", x * compassRadius, y * compassRadius)
		ind:SetText(v)
		ind:SetShadowOffset(0.2, -0.2)
		ind.rad = rot
		ind.radius = compassRadius
		tinsert(directions, ind)
	end

	HudMapCluster:Hide()
	HudMapCluster:SetScript("OnShow", onShow)
	HudMapCluster:SetScript("OnHide", onHide)

	self:UpdateColors()
	self:SetScales()

	updateFrame:RegisterEvent("PLAYER_LOGOUT")
end

updateFrame:SetScript("OnEvent", function()
	mod:Toggle(false)
end)

function mod:Toggle(flag)
	if not HudMapCluster then return end
	if flag then
		HudMapCluster:Show()
	else
		HudMapCluster:Hide()
	end
end

function mod:UpdateColors()
	if not HudMapCluster then return end
	local c = mod.db.hudColor
	local clusterAlpha = HudMapCluster:GetAlpha()
	local invAlpha = clusterAlpha > 0 and (1 / clusterAlpha) or 1
	for i = 1, #coloredTextures do
		local v = coloredTextures[i]
		local a = (c.a or 1) * (v.alphaFactor or 1) * invAlpha
		if a > 1 then a = 1 end
		v:SetVertexColor(c.r or 0, c.g or 1, c.b or 0, a)
	end

	c = mod.db.textColor
	for i = 1, #directions do
		directions[i]:SetTextColor(c.r or 0.5, c.g or 1, c.b or 0.5, c.a or 1)
	end
end

function mod:SetScales()
	if not HudMapCluster then return end
	local scale = mod.db.scale or 1.4
	local size = 140

	HudMapCluster:ClearAllPoints()
	HudMapCluster:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	HudMapCluster:SetWidth(size)
	HudMapCluster:SetHeight(size)
	HudMapCluster:SetScale(scale)

	gatherCircle:SetWidth(size * 0.45)
	gatherCircle:SetHeight(size * 0.45)
	gatherLine:SetHeight((size * 0.48) - 0.65)
	playerDot:SetWidth(12)
	playerDot:SetHeight(12)

	local compassRadius = size * 0.48
	for i = 1, #directions do
		directions[i].radius = compassRadius
	end

	if HudMapCluster:IsShown() then
		SexyMap:ApplyTemporaryScale(scale)
	end
end
