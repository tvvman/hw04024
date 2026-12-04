--[[
	LightingService  (day / night cycle)
	Moves the time of day and blends the whole look between four moods:
	  Day   flat overcast grey-white light, soft shadows, cold tint
	  Dusk  dark red-brown / maroon sky, very dim
	  Night VERY dark: silhouettes only (you'll need a flashlight)
	  Dawn  cold grey-pink, dim
	Runs on the server, so every player sees the same time; Lighting changes replicate automatically.
	The Day values match default.project.json, which is what you see in Studio edit mode.

	Change speeds in GameConfig.DayNight. Jump to a time while testing (Studio command bar, Server):
	  require(game.ServerScriptService.Server.Services.LightingService).setTime(19)
]]

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(game:GetService("ReplicatedStorage").Shared.Config.GameConfig)

type Preset = {
	brightness: number,
	ambient: Color3,
	outdoorAmbient: Color3,
	exposure: number,
	fogDensity: number,
	fogColor: Color3,
	fogDecay: Color3,
	haze: number,
	ccBrightness: number,
	ccContrast: number,
	ccSaturation: number,
	ccTint: Color3,
	bloom: number,
	clouds: Color3,
}

local rgb = Color3.fromRGB

local NIGHT: Preset = {
	brightness = 0,
	ambient = rgb(5, 5, 7),
	outdoorAmbient = rgb(9, 9, 12),
	exposure = -0.4,
	fogDensity = 0.45,
	fogColor = rgb(14, 14, 17),
	fogDecay = rgb(6, 6, 8),
	haze = 1.2,
	ccBrightness = -0.05,
	ccContrast = 0.15,
	ccSaturation = -0.6,
	ccTint = rgb(200, 205, 215),
	bloom = 0.2,
	clouds = rgb(28, 28, 32),
}

local DAWN: Preset = {
	brightness = 0.7,
	ambient = rgb(40, 38, 40),
	outdoorAmbient = rgb(95, 88, 88),
	exposure = -0.15,
	fogDensity = 0.42,
	fogColor = rgb(150, 140, 140),
	fogDecay = rgb(90, 75, 72),
	haze = 2,
	ccBrightness = -0.02,
	ccContrast = 0.1,
	ccSaturation = -0.5,
	ccTint = rgb(240, 230, 225),
	bloom = 0.3,
	clouds = rgb(140, 132, 130),
}

local DAY: Preset = {
	brightness = 1.5,
	ambient = rgb(69, 71, 79),
	outdoorAmbient = rgb(140, 145, 153),
	exposure = 0,
	fogDensity = 0.38,
	fogColor = rgb(199, 204, 212),
	fogDecay = rgb(107, 112, 120),
	haze = 1.6,
	ccBrightness = 0,
	ccContrast = 0.1,
	ccSaturation = -0.5,
	ccTint = rgb(224, 232, 242),
	bloom = 0.3,
	clouds = rgb(175, 178, 182),
}

local DUSK: Preset = {
	brightness = 0.45,
	ambient = rgb(30, 20, 20),
	outdoorAmbient = rgb(70, 42, 38),
	exposure = -0.3,
	fogDensity = 0.44,
	fogColor = rgb(88, 42, 36),
	fogDecay = rgb(48, 20, 18),
	haze = 2.4,
	ccBrightness = -0.04,
	ccContrast = 0.12,
	ccSaturation = -0.35,
	ccTint = rgb(240, 215, 205),
	bloom = 0.25,
	clouds = rgb(90, 52, 46),
}

-- hour -> mood; the look blends smoothly between neighbouring entries
local KEYFRAMES: { { hour: number, preset: Preset } } = {
	{ hour = 0, preset = NIGHT },
	{ hour = 4.8, preset = NIGHT },
	{ hour = 6.0, preset = DAWN },
	{ hour = 7.5, preset = DAY },
	{ hour = 16.8, preset = DAY },
	{ hour = 18.0, preset = DUSK },
	{ hour = 19.3, preset = NIGHT },
	{ hour = 24, preset = NIGHT },
}

local UPDATE_INTERVAL = 0.5 -- seconds between Lighting updates (they replicate to every player)

local LightingService = {}

local clock = GameConfig.DayNight.StartClockTime

local function blend(a: Preset, b: Preset, t: number): Preset
	local out = {}
	for key, value in a :: any do
		local other = (b :: any)[key]
		if typeof(value) == "Color3" then
			out[key] = value:Lerp(other, t)
		else
			out[key] = value + (other - value) * t
		end
	end
	return out :: any
end

local function presetAt(hour: number): Preset
	for index = 1, #KEYFRAMES - 1 do
		local current, nextFrame = KEYFRAMES[index], KEYFRAMES[index + 1]
		if hour >= current.hour and hour <= nextFrame.hour then
			local span = nextFrame.hour - current.hour
			local t = if span > 0 then (hour - current.hour) / span else 0
			return blend(current.preset, nextFrame.preset, t)
		end
	end
	return NIGHT
end

local function apply()
	local preset = presetAt(clock)
	Lighting.ClockTime = clock
	Lighting.Brightness = preset.brightness
	Lighting.Ambient = preset.ambient
	Lighting.OutdoorAmbient = preset.outdoorAmbient
	Lighting.ExposureCompensation = preset.exposure

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Density = preset.fogDensity
		atmosphere.Color = preset.fogColor
		atmosphere.Decay = preset.fogDecay
		atmosphere.Haze = preset.haze
	end
	local grading = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if grading then
		grading.Brightness = preset.ccBrightness
		grading.Contrast = preset.ccContrast
		grading.Saturation = preset.ccSaturation
		grading.TintColor = preset.ccTint
	end
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then
		bloom.Intensity = preset.bloom
	end
	local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then
		clouds.Color = preset.clouds
	end
end

-- Jump to a time of day (0-24).
function LightingService.setTime(hour: number)
	clock = hour % 24
	apply()
end

function LightingService.getTime(): number
	return clock
end

function LightingService.isNight(): boolean
	return clock >= 19.3 or clock < 4.8
end

function LightingService.start()
	apply()
	if not GameConfig.DayNight.Enabled then
		return
	end

	local sinceUpdate = 0
	RunService.Heartbeat:Connect(function(dt)
		local isDay = clock >= 6 and clock < 18
		local minutes = if isDay then GameConfig.DayNight.DayMinutes else GameConfig.DayNight.NightMinutes
		clock = (clock + dt * 12 / (minutes * 60)) % 24
		sinceUpdate += dt
		if sinceUpdate >= UPDATE_INTERVAL then
			sinceUpdate = 0
			apply()
		end
	end)
end

return LightingService
