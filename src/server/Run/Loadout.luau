--!strict
--[[
	What a run has drafted, and what it is owed.

	Deliberately knows nothing about `RunSession`, characters or remotes: it is
	counts, a level, and the rules for turning XP into an offer. That keeps the
	whole of the draft testable without a running game, which matters because
	the parts most likely to be wrong here — a cap that is off by one, an offer
	that can repeat itself, XP that is credited to the wrong run — are all
	invisible to the type checker and all ruin a run quietly.

	One of these per player. Never shared, never global: the project is
	co-op-shaped from the first line, and an ability pool two players drew from
	at once would be the first thing to break when a second player arrives.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Abilities = require(ReplicatedStorage.Shared.Config.Abilities)
local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Evolutions = require(ReplicatedStorage.Shared.Combat.Evolutions)
local Progression = require(ReplicatedStorage.Shared.Config.Progression)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)

type Ability = Abilities.Ability

local Loadout = {}

--[[ Who is offering the cards on screen. A level-up spends a level it was
     owed; a Valkyrie or an Angel is a gift, and spends nothing. ]]
export type OfferSource = "Level" | "Valkyrie" | "Angel" | "Endless" | "Wheel" | "Vault"

export type State = {
	--[[ Ability id to how many copies have been taken. Instant abilities are
	     counted too, purely so the offer roll can respect their cap. ]]
	counts: { [string]: number },
	level: number,
	xp: number,
	--[[ XP still owed before the next level. Stored rather than recomputed so
	     a mid-run change to the curve cannot retroactively level a player. ]]
	xpToNext: number,
	--[[ The ability ids currently on offer, or nil when nothing is pending.
	     Its presence is what pauses the run, and what makes a client's choice
	     verifiable rather than trusted. ]]
	offer: { string }?,
	offerSource: OfferSource?,
	--[[ Levels gained but not yet offered. A player who levels twice from one
	     kill gets two cards in sequence, not one card and a lost level. ]]
	pendingLevels: number,
	--[[ Redeals left this run. ]]
	rerolls: number,
	--[[ A rarity the next hand must include, once. Testing only: set by the
	     Studio-only "show me a Mythic" key, never in a live game. ]]
	forceRarity: string?,
	--[[ This player's class, which decides the skills that can be dealt
	     (`Ability.classes`). Everyone is a Ranger until classes are built. ]]
	class: string,
	--[[ A weapon held in place of the class's own, picked in the Studio
	     sandbox (`Config/Sandbox`); nil holds the class's. A look only. ]]
	weapon: string?,
	--[[ Rarities that can never be dealt this run: the tutorial's Legendary
	     and Mythic (`Config/Tutorial.bannedRarities`). Nil bans none. ]]
	banned: { string }?,
	--[[ A Daily Run's twists (`Config/Daily`, `RunSession.dailyStart`):
	     NO CHOICE's cards in a level-up's hand, and LUCKY DRAFT's rarities,
	     one of which every rolled hand holds. Nil for neither. ]]
	offerSize: number?,
	lucky: { string }?,
}

local function costForLevel(level: number): number
	return math.floor(Progression.baseLevelCost * Progression.levelCostGrowth ^ (level - 1) + 0.5)
end

function Loadout.new(): State
	return {
		counts = {},
		level = 1,
		xp = 0,
		xpToNext = costForLevel(1),
		offer = nil,
		offerSource = nil,
		pendingLevels = 0,
		rerolls = Balance.Draft.rerollsPerRun,
		forceRarity = nil,
		class = "Ranger",
	}
end

--[[
	Whether `ability` fights something already held. Read both ways — an
	exclusion written on either ability counts — so a pair is declared once
	and cannot be half-declared.
]]
function Loadout.excluded(state: State, ability: Ability): boolean
	for id, count in state.counts do
		if count <= 0 then
			continue
		end

		local held = Abilities.byId[id]
		if not held then
			continue
		end

		if ability.excludes and table.find(ability.excludes, id) then
			return true
		end

		if held.excludes and table.find(held.excludes, ability.id) then
			return true
		end
	end

	return false
end

--[[ How many more levels of an ability this run may still take. ]]
function Loadout.remaining(state: State, ability: Ability): number
	return #ability.levels - (state.counts[ability.id] or 0)
end

--[[
	Credits XP and banks any levels it bought.

	Returns the number of levels gained, so the caller knows whether to open a
	card screen without having to compare before and after.
]]
function Loadout.addXp(state: State, amount: number): number
	if amount <= 0 or state.level >= Progression.maxLevel then
		return 0
	end

	state.xp += amount
	local gained = 0

	--[[ A loop, not an `if`: one kill at a high area can be worth more than a
	     whole level, and swallowing the remainder would quietly cost the
	     player a card. ]]
	while state.xp >= state.xpToNext and state.level + gained < Progression.maxLevel do
		state.xp -= state.xpToNext
		gained += 1
		state.xpToNext = costForLevel(state.level + gained)
	end

	if gained > 0 then
		state.level += gained
		state.pendingLevels += gained
	end

	return gained
end

--[[
	The skills that may legally be dealt right now: under their cap, not
	excluded by something held, and not a filler card, a benched one or a
	weapon's own (`weaponOnly`, carried only by its weapon). Never an evolution
	(dealt by `rollOffer` once its pair is held, not by rarity) or a card one
	held took in. `chosen` is a hand
	dealt on purpose (the tutorial's fixed hands), which may hold a rarity the
	run's rolls are banned from: Multishot on the tutorial's room 3.
]]
local function candidates(state: State, chosen: boolean?): { Ability }
	local out: { Ability } = {}

	for _, ability in Abilities.all do
		if ability.filler or ability.benched or ability.weaponOnly or ability.evolvesFrom then
			continue
		end

		if Evolutions.absorbedBy(state.counts, ability.id) then
			continue
		end

		if Loadout.remaining(state, ability) <= 0 then
			continue
		end

		if Loadout.excluded(state, ability) then
			continue
		end

		-- Another class's skill.
		local classes = ability.classes
		if classes and not table.find(classes, state.class) then
			continue
		end

		-- A rarity this run may not roll (the tutorial's).
		local banned = state.banned
		if banned and not chosen and table.find(banned, ability.rarity) then
			continue
		end

		table.insert(out, ability)
	end

	return out
end

--[[ The evolutions this player could be dealt now (docs/EVOLUTIONS.md):
     their class's, not yet held, their pair held as they ask
     (`Evolutions.pairHeld`), and not of a rarity the run is banned from. ]]
function Loadout.evolutionsReady(state: State): { Ability }
	local out: { Ability } = {}
	for _, evolution in Evolutions.all do
		if (state.counts[evolution.id] or 0) > 0 then
			continue
		end
		local classes = evolution.classes
		if classes and not table.find(classes, state.class) then
			continue
		end
		local banned = state.banned
		if banned and table.find(banned, evolution.rarity) then
			continue
		end
		if Evolutions.pairHeld(state.counts, evolution) then
			table.insert(out, evolution)
		end
	end
	return out
end

--[[ A card's chance of being dealt, relative to the others: its rarity's
     weight. ]]
function Loadout.weight(ability: Ability): number
	local rarity = Rarities.byName[ability.rarity]
	return if rarity then rarity.weight else 0
end

--[[
	Deals the cards for one hand: `size` different skills, each drawn with a
	chance in proportion to its rarity's weight, so Commons come up most and
	a Mythic rarely.

	A hand the pool cannot fill is topped up with the Heal card, unless the
	player is at full health — a card that does nothing is worse than a
	smaller hand. Returns an empty list when nothing at all can be dealt,
	which the caller treats as "no card this level", not as an error.
]]
function Loadout.rollOffer(
	state: State,
	atFullHealth: boolean,
	random: Random,
	size: number?
): { string }
	local wanted = size or state.offerSize or Progression.offerCount
	local pool = candidates(state)
	local picked: { string } = {}

	while #picked < wanted and #pool > 0 do
		local total = 0
		for _, ability in pool do
			total += Loadout.weight(ability)
		end

		local roll = random:NextNumber() * total
		local chosen = #pool
		for index, ability in pool do
			roll -= Loadout.weight(ability)
			if roll <= 0 then
				chosen = index
				break
			end
		end

		table.insert(picked, pool[chosen].id)
		table.remove(pool, chosen)
	end

	--[[ A hand asked to include a rarity (testing only) puts one first, if
	     any skill of it can still be dealt. Asked for once, then forgotten. ]]
	local forced = state.forceRarity
	if forced then
		state.forceRarity = nil
		for _, ability in candidates(state) do
			if ability.rarity == forced and not table.find(picked, ability.id) then
				if #picked >= wanted then
					picked[1] = ability.id
				else
					table.insert(picked, 1, ability.id)
				end
				break
			end
		end
	end

	--[[ LUCKY DRAFT (a Daily Run): a hand with none of its rarities has
	     one of them, drawn by weight from those that can still be dealt,
	     in its first place. ]]
	local lucky = state.lucky
	if lucky and #picked > 0 then
		local has = false
		for _, id in picked do
			local ability = Abilities.byId[id]
			if ability and table.find(lucky, ability.rarity) then
				has = true
			end
		end
		if not has then
			local rare: { Ability } = {}
			local total = 0
			for _, ability in candidates(state) do
				if table.find(lucky, ability.rarity) and not table.find(picked, ability.id) then
					table.insert(rare, ability)
					total += Loadout.weight(ability)
				end
			end
			local roll = random:NextNumber() * total
			local chosen: Ability? = rare[#rare]
			for _, ability in rare do
				roll -= Loadout.weight(ability)
				if roll <= 0 then
					chosen = ability
					break
				end
			end
			if chosen then
				picked[1] = chosen.id
			end
		end
	end

	--[[ An evolution whose pair is held takes the middle slot of every
	     hand until it is taken (owner, 2026-12-05): one a hand, the ready
	     ones in turn when there are several. ]]
	local ready = Loadout.evolutionsReady(state)
	if #ready > 0 then
		local evolution = ready[random:NextInteger(1, #ready)].id
		local middle = math.ceil(wanted / 2)
		if #picked >= wanted then
			picked[middle] = evolution
		else
			table.insert(picked, math.min(middle, #picked + 1), evolution)
		end
	end

	if #picked < wanted and not atFullHealth then
		table.insert(picked, Abilities.byId.Heal.id)
	end

	return picked
end

--[[ A fixed hand (the tutorial's, `Util/TutorialHands`) as it can be dealt
     now: its cards in their slots, any one that can no longer be taken (at
     its cap, excluded, another class's) replaced from the ordinary pool, so a
     slot is never empty and its order is kept. ]]
function Loadout.fixedHand(
	state: State,
	hand: { string },
	atFullHealth: boolean,
	random: Random
): { string }
	local legal = {}
	for _, ability in candidates(state, true) do
		legal[ability.id] = true
	end
	local slots: { [number]: string } = {}
	local missing = 0
	for index, id in hand do
		local ability = Abilities.byId[id]
		if ability and (legal[id] or (ability.filler and not atFullHealth)) then
			slots[index] = id
		else
			missing += 1
		end
	end
	local spares: { string } = {}
	if missing > 0 then
		for _, id in Loadout.rollOffer(state, atFullHealth, random, #hand + missing) do
			if not table.find(hand, id) then
				table.insert(spares, id)
			end
		end
	end
	local out: { string } = {}
	for index = 1, #hand do
		local id = slots[index] or table.remove(spares, 1)
		if id then
			table.insert(out, id)
		end
	end
	return out
end

--[[ Opens a card screen if one is owed and none is already open. Returns the
     offer, or nil when there is nothing to show. `hand`, when given, is dealt
     in place of a roll (the tutorial's fixed hands). ]]
function Loadout.openOffer(
	state: State,
	atFullHealth: boolean,
	random: Random,
	hand: { string }?
): { string }?
	if state.offer or state.pendingLevels <= 0 then
		return nil
	end

	local offer = if hand
		then Loadout.fixedHand(state, hand, atFullHealth, random)
		else Loadout.rollOffer(state, atFullHealth, random)

	--[[ Nothing legal to offer still consumes the level. Holding it back would
	     re-roll the same empty pool on every kill for the rest of the run. ]]
	if #offer == 0 then
		state.pendingLevels -= 1
		return nil
	end

	state.offer = offer
	state.offerSource = "Level"
	return offer
end

--[[
	A Valkyrie's offer: `size` cards from the ordinary pool, chosen the same
	way as a level-up's. Opens nothing if a screen is already up or nothing
	can be offered.
]]
function Loadout.openValkyrie(
	state: State,
	atFullHealth: boolean,
	random: Random,
	size: number,
	--[[ A special room's free skill deals the same hand under its own
	     title (`RunSession.offerGift`). ]]
	source: OfferSource?
): { string }?
	if state.offer then
		return nil
	end

	local offer = Loadout.rollOffer(state, atFullHealth, random, size)
	if #offer == 0 then
		return nil
	end

	state.offer = offer
	state.offerSource = source or "Valkyrie"
	return offer
end

--[[
	An Endless floor's draft (`docs/ENDLESS.md`): `size` cards from the
	ordinary pool, dealt on clearing every third floor and every extra card
	a checkpoint grants. The same roll as a Valkyrie's — it is its own source
	only so the screen can say FLOOR CLEARED rather than VALKYRIE, and so it
	is never charged to a level (see `chooseAbility`).
]]
function Loadout.openEndlessDraft(
	state: State,
	atFullHealth: boolean,
	random: Random,
	size: number
): { string }?
	if state.offer then
		return nil
	end

	local offer = Loadout.rollOffer(state, atFullHealth, random, size)
	if #offer == 0 then
		return nil
	end

	state.offer = offer
	state.offerSource = "Endless"
	return offer
end

--[[
	An Angel's offer, as Archero 2 has it: a minor stat boost or a heal. The
	stat is any Stats ability the draft itself could deal (`candidates`:
	under its cap, not excluded, not benched, and the player's own class's:
	a Ranger was offered the Warden's HEAVY BLADE, 2026-11-14); the heal is
	the Heal card. The stat is drawn as the draft draws a card, with a chance
	in proportion to its rarity's weight (`Loadout.weight`): drawn evenly,
	one Angel in eight handed a Ranger the Mythic DUAL BOWS (seen in Studio,
	2026-11-15), which is no minor boost. The stat may be missing late in a
	run — the heal is still offered alone rather than nothing at all.
]]
function Loadout.openAngel(state: State, random: Random): { string }?
	if state.offer then
		return nil
	end

	local stats: { Ability } = {}
	local total = 0
	for _, ability in candidates(state) do
		if ability.category == "Stats" then
			table.insert(stats, ability)
			total += Loadout.weight(ability)
		end
	end

	local offer: { string } = {}
	if #stats > 0 then
		local roll = random:NextNumber() * total
		local chosen = #stats
		for index, ability in stats do
			roll -= Loadout.weight(ability)
			if roll <= 0 then
				chosen = index
				break
			end
		end
		table.insert(offer, stats[chosen].id)
	end

	table.insert(offer, Abilities.byId.Heal.id)

	if #offer == 0 then
		return nil
	end

	state.offer = offer
	state.offerSource = "Angel"
	return offer
end

--[[
	Redeals the open hand, spending one of the run's rerolls. Returns the new
	hand, or nil when there is no hand open or no reroll left — the client
	asks, and this is where the asking stops.

	Only a dealt hand redeals. An Angel's stat-or-heal is a fixed choice, so
	it stays what it is.
]]
function Loadout.reroll(state: State, atFullHealth: boolean, random: Random): { string }?
	local offer = state.offer
	if not offer or state.rerolls <= 0 or state.offerSource == "Angel" then
		return nil
	end

	local hand = Loadout.rollOffer(state, atFullHealth, random, #offer)
	if #hand == 0 then
		return nil
	end

	state.rerolls -= 1
	state.offer = hand
	return hand
end

--[[
	Takes the card at `index` from the open offer.

	**This is the validation boundary.** The client sends an index and nothing
	else — not an ability id, and certainly not a stat — so the worst a lying
	client can do is pick a different one of the three cards the server already
	decided to show it.

	Returns the granted ability, or nil if the choice was not legal.
]]
function Loadout.choose(state: State, index: number): Ability?
	local offer = state.offer
	if not offer then
		return nil
	end

	if index ~= math.floor(index) or index < 1 or index > #offer then
		return nil
	end

	local ability = Abilities.byId[offer[index]]
	if not ability then
		return nil
	end

	--[[ Instant abilities are resolved by the caller and never recorded as
	     held, but they still count towards their own cap. ]]
	state.counts[ability.id] = (state.counts[ability.id] or 0) + 1
	--[[ An evolution replaces its pair: they leave the loadout, and it
	     counts as both at their cap from now on (`Evolutions.expand`). ]]
	if ability.evolvesFrom then
		for _, parent in ability.evolvesFrom do
			state.counts[parent] = nil
		end
	end
	--[[ Only a level-up spends a level. A Valkyrie's, an Angel's or an
	     Endless floor's card is a gift, and charging it to a level would
	     quietly cost the player their next draft. ]]
	if state.offerSource == "Level" then
		state.pendingLevels -= 1
	end
	state.offer = nil
	state.offerSource = nil

	return ability
end

--[[ The abilities actually held, for the run summary and the HUD. Instant
     ones are excluded: a heal you drank is not part of your build. ]]
function Loadout.held(state: State): { [string]: number }
	local out: { [string]: number } = {}

	for id, count in state.counts do
		local ability = Abilities.byId[id]
		if ability and not ability.instant then
			out[id] = count
		end
	end

	return out
end

return Loadout
