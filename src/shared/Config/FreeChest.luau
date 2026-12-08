--!strict
--[[
	The FREE CHEST (owner, 2026-12-07: "a free chest that gives double luck
	for the next 10 eggs and chests and 5000 coins and 100 gems for liking,
	favoriting, and joining the community"): once a player, at the top of the
	STORE (`UI/RobuxStore`, `Util/FreeChestRules`, `Data/FreeChest`).

	What Roblox lets a game know of the three:

	- **Joining the community** is checked by the server
	  (`GroupService:GetGroupsAsync`), and Roblox's own join prompt opens
	  from the chest (`GroupService:PromptJoinAsync`).
	- **A favourite** is Roblox's own prompt; the client says when it was
	  accepted. The server cannot see it, so this step is the client's word.
	- **A like** cannot be asked for, opened or seen by any game. The chest
	  asks for it in words and never checks it.

	`communityId` is the owner's Roblox community (a group id, from its
	page's address). **While it is 0 the chest is not in the game at all**:
	there is nothing to join.
]]

return table.freeze({
	communityId = 0,
	coins = 5000,
	gems = 100,
	--[[ The eggs and chests it makes lucky, and how lucky: `luck` times the
	     Legendary and Mythic chances (`Util/LuckRules`). ]]
	luckOpens = 10,
	luck = 2,
})
