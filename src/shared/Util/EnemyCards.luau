--!strict
--[[
	How a first meeting with a kind of enemy is shown (`Config/NewEnemies`,
	`RunSession.meetEnemy`): pure, so `tests/EnemyCards.spec` holds it.

	At most one NEW ENEMY! card comes up in a room (owner, 2026-12-06, "All
	of them", of shorter stops for the cards: a room that brought two new
	kinds stopped the fight twice in a row). A second new kind in the same
	room gets the NEW! name tag over it and nothing holds; its card is
	still owed (the save's `enemyCards` is not marked) and comes up in the
	next room that kind stands in. Every card is still seen once ever.
]]

local EnemyCards = {}

EnemyCards.perRoom = 1

--[[ "card": the screen, and the run holds. "tag": the cards are off, a name
     tag and that is all. "later": a card has already come up in this room,
     so a name tag now and the card another room. ]]
export type Way = "card" | "tag" | "later"

function EnemyCards.way(cardsOn: boolean, shownThisRoom: number): Way
	if not cardsOn then
		return "tag"
	end
	return if shownThisRoom < EnemyCards.perRoom then "card" else "later"
end

return EnemyCards
