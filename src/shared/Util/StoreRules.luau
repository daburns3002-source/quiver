--!strict
--[[
	The Robux store's rules (`Config/RobuxStore`), pure, so
	`tests/RobuxStore.spec` pins them: which product or pass an id is, what a
	product gives, whether a receipt has been granted already, what the passes
	add to a run's coins, how many pet slots are open, when VIP's daily gems
	are due and what may be offered to whom.

	The server (`Data/Purchases`, `Data/Passes`) and the screens read the same
	answers; only the server's count.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RobuxStore = require(ReplicatedStorage.Shared.Config.RobuxStore)

local StoreRules = {}

export type Owned = { [string]: boolean }

--[[ What a player's purchases leave in the save (`SaveSchema` version 15). ]]
export type Purchases = {
	--[[ Receipt ids granted, newest last, at most `RobuxStore.receiptsKept`. ]]
	receipts: { string },
	starterBought: boolean,
	--[[ The starter pack's one offer has been made. ]]
	starterOffered: boolean,
	--[[ Revives bought and not yet used (one bought when it could not be). ]]
	reviveCredits: number,
	--[[ The last whole UTC day VIP's gems were paid, 0 never. ]]
	vipDay: number,
	--[[ The last whole UTC day the Daily Deal was bought, 0 never
	     (`SaveSchema` version 36). ]]
	dealDay: number,
	--[[ The once-a-player products bought, by key, but for the starter
	     pack, which has `starterBought` (version 36: the class bundles). ]]
	once: { [string]: boolean },
}

function StoreRules.empty(): Purchases
	return {
		receipts = {},
		starterBought = false,
		starterOffered = false,
		reviveCredits = 0,
		vipDay = 0,
		dealDay = 0,
		once = {},
	}
end

--[[ Whether a once-a-player product has been bought (never, for a product
     sold again and again). ]]
function StoreRules.bought(purchases: Purchases?, product: RobuxStore.Product): boolean
	if not product.once or not purchases then
		return false
	end
	if product.art == "starter" then
		return purchases.starterBought
	end
	return purchases.once[product.key] == true
end

--[[ Whether the once-a-day product has been bought on `today` (whole UTC
     days since 1970; unknown counts as not). ]]
function StoreRules.dealt(
	purchases: Purchases?,
	product: RobuxStore.Product,
	today: number?
): boolean
	return product.daily == true
		and purchases ~= nil
		and today ~= nil
		and purchases.dealDay >= today
end

--[[ Writes down that `product` was granted on `today`: a once-a-player one
     is bought, the daily one is bought for today. ]]
function StoreRules.mark(purchases: Purchases, product: RobuxStore.Product, today: number)
	if product.once then
		if product.art == "starter" then
			purchases.starterBought = true
			purchases.starterOffered = true
		else
			purchases.once[product.key] = true
		end
	end
	if product.daily then
		purchases.dealDay = math.max(purchases.dealDay, today)
	end
end

function StoreRules.product(key: unknown): RobuxStore.Product?
	for _, product in RobuxStore.products do
		if product.key == key then
			return product
		end
	end
	return nil
end

function StoreRules.pass(key: unknown): RobuxStore.Pass?
	for _, pass in RobuxStore.passes do
		if pass.key == key then
			return pass
		end
	end
	return nil
end

--[[ The product a receipt's `ProductId` names; never one still at 0. ]]
function StoreRules.productById(id: unknown): RobuxStore.Product?
	if type(id) ~= "number" or id <= 0 then
		return nil
	end
	for _, product in RobuxStore.products do
		if product.id == id then
			return product
		end
	end
	return nil
end

function StoreRules.passById(id: unknown): RobuxStore.Pass?
	if type(id) ~= "number" or id <= 0 then
		return nil
	end
	for _, pass in RobuxStore.passes do
		if pass.id == id then
			return pass
		end
	end
	return nil
end

--[[ Whether it can be bought at all: created on the dashboard. ]]
function StoreRules.live(item: { id: number }): boolean
	return item.id > 0
end

--[[ What the STORE's shelves sell: every product but the revive, which is
     the DEFEAT screen's, and the Server Luck, the egg screen's. The starter
     pack and a class bundle go once bought; the Daily Deal stays, and says
     when it is back (`dealt`). ]]
function StoreRules.shelf(purchases: Purchases?, restricted: boolean?): { RobuxStore.Product }
	local out = {}
	for _, product in RobuxStore.products do
		if product.revive or product.serverLuck or product.season then
			continue
		end
		if not StoreRules.offered(product, restricted) then
			continue
		end
		if StoreRules.bought(purchases, product) then
			continue
		end
		table.insert(out, product)
	end
	return out
end

--[[ Whether `product` may be offered to a player PolicyService restricts
     paid random items for (`restricted`; unknown counts as restricted): a
     product that touches random rewards never is (`paidRandom`). ]]
function StoreRules.offered(product: RobuxStore.Product, restricted: boolean?): boolean
	return not (product.paidRandom and restricted ~= false)
end

--[[ Whether this player may be prompted for `key` now: a product or a pass
     that exists and is live, a once-a-player product not yet bought, the
     Daily Deal not yet bought on `today`, a pass not yet owned. The revive
     has its own question (`reviveOffer`), and so has the Season Pass
     (`Server/Data/Season`). ]]
function StoreRules.canPrompt(
	key: unknown,
	purchases: Purchases?,
	owned: Owned,
	restricted: boolean?,
	today: number?
): boolean
	local product = StoreRules.product(key)
	if product then
		if product.revive or product.season or not StoreRules.live(product) then
			return false
		end
		if not StoreRules.offered(product, restricted) then
			return false
		end
		return not StoreRules.bought(purchases, product)
			and not StoreRules.dealt(purchases, product, today)
	end
	local pass = StoreRules.pass(key)
	return pass ~= nil and StoreRules.live(pass) and owned[pass.key] ~= true
end

--[[ Whether `id` is in the granted list. ]]
function StoreRules.granted(purchases: Purchases, id: string): boolean
	return table.find(purchases.receipts, id) ~= nil
end

--[[ Writes `id` down as granted, dropping the oldest past `kept`. ]]
function StoreRules.keep(purchases: Purchases, id: string, kept: number?)
	if StoreRules.granted(purchases, id) then
		return
	end
	table.insert(purchases.receipts, id)
	local most = kept or RobuxStore.receiptsKept
	while #purchases.receipts > most do
		table.remove(purchases.receipts, 1)
	end
end

--[[ How much more a run's kill and clear coins are worth with these passes:
     each pass's bonus added to 1 (2x Coins and VIP make 2.1x). ]]
function StoreRules.coinScale(owned: Owned): number
	local scale = 1
	for _, pass in RobuxStore.passes do
		if owned[pass.key] and pass.coinBonus then
			scale += pass.coinBonus
		end
	end
	return scale
end

--[[ Pays `base` coins at `scale`, carrying the fraction to the next payment
     so VIP's tenth is never rounded away on a five-coin kill. Returns the
     whole coins to pay now and the carry left. ]]
function StoreRules.scaleCoins(base: number, scale: number, carry: number): (number, number)
	if base <= 0 then
		return 0, carry
	end
	local exact = base * scale + carry
	local whole = math.floor(exact + 1e-9)
	return whole, math.max(0, exact - whole)
end

--[[ Pet slots open with these passes. ]]
function StoreRules.petSlots(owned: Owned): number
	local slots = RobuxStore.petSlots
	for _, pass in RobuxStore.passes do
		if owned[pass.key] and pass.petSlots then
			slots += pass.petSlots
		end
	end
	return slots
end

--[[ VIP's gems a day, 0 without a pass that pays them. ]]
function StoreRules.dailyGems(owned: Owned): number
	local gems = 0
	for _, pass in RobuxStore.passes do
		if owned[pass.key] and pass.dailyGems then
			gems += pass.dailyGems
		end
	end
	return gems
end

--[[ Whether the daily gems are owed on `today` (whole UTC days since 1970). ]]
function StoreRules.dailyDue(purchases: Purchases, today: number, owned: Owned): boolean
	return StoreRules.dailyGems(owned) > 0 and purchases.vipDay < today
end

--[[ Whether these passes put the gold name tag up. ]]
function StoreRules.nameTag(owned: Owned): boolean
	for _, pass in RobuxStore.passes do
		if owned[pass.key] and pass.nameTag then
			return true
		end
	end
	return false
end

--[[ Whether the starter pack's one offer is owed after a win: `wins`
     levels won by now, at least `after`, never offered, never bought. ]]
function StoreRules.starterDue(purchases: Purchases, wins: number, after: number): boolean
	return wins >= after and not purchases.starterOffered and not purchases.starterBought
end

--[[ Whether room (wave, floor) `room` of a run is too early to sell a
     revive in: before `from` (`RobuxStore.reviveFromRoom`). ]]
function StoreRules.reviveEarly(room: number, from: number): boolean
	return room < from
end

--[[ What DEFEAT offers: "use" for a revive already held, "buy" for one to
     pay for, nil for none (the run has spent its revive, or the stage has
     none to give). `early` (`reviveEarly`): nothing is sold, a held one
     can still be used. ]]
function StoreRules.reviveOffer(
	purchases: Purchases?,
	allowed: boolean,
	early: boolean?
): ("use" | "buy")?
	if not allowed then
		return nil
	end
	if purchases and purchases.reviveCredits > 0 then
		return "use"
	end
	if early then
		return nil
	end
	local revive = StoreRules.product("Revive")
	if revive and StoreRules.live(revive) then
		return "buy"
	end
	return nil
end

--[[ Whether a run in this state can take a revive at all: lost, not the
     tutorial or the sandbox, and this player's one revive not yet spent. ]]
function StoreRules.reviveAllowed(state: string, tutorial: boolean, used: boolean): boolean
	return state == "Dead" and not tutorial and not used
end

--[[ A save's purchases, read field by field: anything broken is its
     default, and only receipt ids that are text are kept. ]]
function StoreRules.read(raw: unknown): Purchases
	local out = StoreRules.empty()
	if type(raw) ~= "table" then
		return out
	end
	local data = raw :: any
	if type(data.receipts) == "table" then
		for _, id in data.receipts do
			if type(id) == "string" and id ~= "" then
				StoreRules.keep(out, id)
			end
		end
	end
	out.starterBought = data.starterBought == true
	out.starterOffered = data.starterOffered == true or out.starterBought
	local credits = data.reviveCredits
	if type(credits) == "number" and credits == credits and credits > 0 then
		out.reviveCredits = math.floor(credits)
	end
	local day = data.vipDay
	if type(day) == "number" and day == day and day > 0 then
		out.vipDay = math.floor(day)
	end
	local deal = data.dealDay
	if type(deal) == "number" and deal == deal and deal > 0 then
		out.dealDay = math.floor(deal)
	end
	if type(data.once) == "table" then
		-- only products that are sold once, so nothing else is ever kept
		for _, product in RobuxStore.products do
			if product.once and product.art ~= "starter" and data.once[product.key] == true then
				out.once[product.key] = true
			end
		end
	end
	return out
end

return StoreRules
