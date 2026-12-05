--!strict
--[[
	Asking again for something that did not come.

	A model's mesh or a screen's picture is fetched over the network, and a
	fetch can fail once for no reason of the asset's own (Studio's log,
	2026-12-05: "HttpError: NetFail" on four pictures that were fine a
	minute later). Both fetchers used to ask once: the server's mesh cache
	(`Server/Util/MeshTemplates`) built the model without that piece, and the
	client's preloader (`Client/Preload`) marked the picture as fetched and
	never asked again, so it stayed blank for the session (owner, 2026-12-05:
	"make sure everything loads correctly ... no missing models or
	textures").

	`run` is the one rule both use: try, and while it fails, wait and try
	again, a little longer each time, a bounded number of times. Pure but for
	the wait, which a spec hands in.
]]

local Retry = {}

--[[ Seconds waited before each further try. The server's are short: a
     room's first build waits on its meshes (`Run/StageAssets`), and an id
     that can never load must not hold it long. The client's fetches are off
     the frame, so they can afford to outwait a hiccup. ]]
Retry.mesh = table.freeze({ 0.3, 1 })
Retry.content = table.freeze({ 1, 3, 8 })

--[[ Calls `attempt` with the try's number (1, 2, ...) until it says true or
     the tries are spent: one first try, then one after each of `waits`.
     Returns whether it came, and how many tries were made. `wait` is
     `task.wait` unless a spec gives its own. ]]
function Retry.run(
	attempt: (number) -> boolean,
	waits: { number },
	wait: ((number) -> ())?
): (boolean, number)
	local pause: (number) -> () = wait or function(seconds: number)
		task.wait(seconds)
	end
	local tries = 1
	if attempt(1) then
		return true, 1
	end
	for _, seconds in waits do
		pause(seconds)
		tries += 1
		if attempt(tries) then
			return true, tries
		end
	end
	return false, tries
end

return table.freeze(Retry)
