--!strict
--[[
	The REWARDS screen's colours (owner, 2026-12-05: "the whole rewards
	screen needs to be more colorful", then "C" of the three options): the
	midnight cyan panel kept, and every prize lit in its own colour behind
	its picture, so what a card pays reads at a glance. Gems glow blue, coins
	gold, eggs pink and crates green; the week's last day, the biggest, is
	purple. Each tab carries a strip of its own colour under its word.

	`UI/RewardsScreen` and `UI/SeasonTab` ask this for the glow behind each
	prize picture they draw (`behind`), and pass each tab's colour to
	`HatchStand.chrome`.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GearAssets = require(ReplicatedStorage.Shared.Config.GearAssets)
local ShopAssets = require(ReplicatedStorage.Shared.Config.ShopAssets)
local UiPalette = require(ReplicatedStorage.Shared.Config.UiPalette)

local Chunky = require(script.Parent.Chunky)
local Kit = require(script.Parent.Kit)

local RewardColours = {}

RewardColours.gem = Color3.fromHex("#53D8FF")
RewardColours.coin = Color3.fromHex("#FFCE4A")
RewardColours.egg = Color3.fromHex("#FF5FAE")
RewardColours.crate = Color3.fromHex("#3CCF5A")
RewardColours.big = Color3.fromHex("#9B6BFF")
--[[ The free track's and the premium track's colours on the SEASON tab. ]]
RewardColours.free = RewardColours.crate
RewardColours.premium = RewardColours.coin

--[[ Each tab's own colour, by its word. ]]
RewardColours.tabs = {
	DAILY = RewardColours.coin,
	QUESTS = RewardColours.crate,
	GOALS = RewardColours.big,
	GIFTS = RewardColours.egg,
	SEASON = Color3.fromHex("#FF9A3C"),
} :: { [string]: Color3 }

--[[ A prize picture's colour, by the picture: nil for one that is not a gem,
     a coin, an egg or a crate (a weapon, a trail, a quest's own picture). ]]
local byAsset: { [string]: Color3 } = {
	[ShopAssets.gem] = RewardColours.gem,
	[ShopAssets.coin] = RewardColours.coin,
}
for _, asset in GearAssets.areaPictures.eggs do
	byAsset[asset] = RewardColours.egg
end
for _, asset in GearAssets.areaPictures.chests do
	byAsset[asset] = RewardColours.crate
end

function RewardColours.of(asset: string?): Color3?
	return if asset then byAsset[asset] else nil
end

--[[ A card washed in `colour`: its gradient runs from the colour, darkened
     toward the panel's navy by `dark` (0.5 unless told), at the top down to
     the card's own navy, so the whole card carries its prize's colour. ]]
function RewardColours.wash(card: Frame, colour: Color3, dark: number?)
	local gradient = card:FindFirstChildOfClass("UIGradient")
	if gradient then
		local navy = UiPalette.card
		gradient.Color = ColorSequence.new(colour:Lerp(navy, dark or 0.5), navy)
	end
end

--[[ A soft glow of `colour` behind a picture drawn `size` square at (x, y)
     on `sheet`, under the picture (which stands at ZIndex 30). `strength`
     from 0 to 1, 0.9 unless told. ]]
function RewardColours.behind(
	sheet: Chunky.Sheet,
	x: number,
	y: number,
	size: number,
	colour: Color3,
	strength: number?
): ImageLabel
	local spread = size * 2.2
	local glow = Kit.image(sheet.canvas, GearAssets.fx.glow)
	glow.Name = "PrizeGlow"
	glow.ImageColor3 = colour
	glow.ImageTransparency = 1 - (strength or 0.9)
	glow.ScaleType = Enum.ScaleType.Stretch
	glow.ZIndex = 29
	Chunky.put(sheet, glow, x + (size - spread) / 2, y + (size - spread) / 2, spread, spread)
	return glow
end

return RewardColours
