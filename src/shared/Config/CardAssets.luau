--!strict
--[[
	The upgrade card design's images, uploaded to Roblox on 2026-10-22 from
	design_handoff_upgrade_cards/assets.

	`icons` is keyed by the icon name each ability carries
	(`Ability.icon`). Since 2026-10-24 the card itself is the owner's Glow
	Toy set (arrow-legends-upgrade-cards.zip): a crystal body per rarity,
	a name banner per rarity (the name written on it live) and each card's
	icon tile. The shard, facet, glow and
	rays images are white, and are tinted where they are used with
	ImageColor3 and ImageTransparency.
]]

local CardAssets = {
	shard = "rbxassetid://111433682589407",
	shardFacet = "rbxassetid://115515204434571",
	glow = "rbxassetid://81560671340801",
	rays = "rbxassetid://75907649628934",

	--[[ Each card's icon on its rarity tile, 512 x 512 (Glow Toy, 2026-10-24). ]]
	icons = {
		["agility"] = "rbxassetid://96642514352872",
		["arcane-echo"] = "rbxassetid://109908214565288",
		["battle-cry"] = "rbxassetid://99902901684690",
		["bigger-orbs"] = "rbxassetid://120281825846174",
		["blast-arrows"] = "rbxassetid://119481749492168",
		["blaze"] = "rbxassetid://138796364496449",
		["bloodletting"] = "rbxassetid://92401439423216",
		["bloodthirst"] = "rbxassetid://100900226712999",
		["bouncy-wall"] = "rbxassetid://113311776102481",
		["chain-lightning"] = "rbxassetid://134026416479485",
		["cleave"] = "rbxassetid://104293293675798",
		["deadly-strike"] = "rbxassetid://109886729260851",
		["diagonal-arrows"] = "rbxassetid://93923113605712",
		["diagonal-orbs"] = "rbxassetid://112951410402168",
		["double-shot"] = "rbxassetid://104386907043370",
		["dual-bows"] = "rbxassetid://102500342935994",
		["earthbreaker"] = "rbxassetid://116883460483859",
		["execute"] = "rbxassetid://122685793274676",
		["front-arrow"] = "rbxassetid://77348685086363",
		["heal"] = "rbxassetid://122767031231788",
		["heavy-blade"] = "rbxassetid://116110082032875",
		["homing-orbs"] = "rbxassetid://76679113853904",
		["intellect"] = "rbxassetid://137263939286913",
		["iron-skin"] = "rbxassetid://123315460720986",
		["lightfoot"] = "rbxassetid://106253015139296",
		["long-reach"] = "rbxassetid://112791321249396",
		["long-shot"] = "rbxassetid://116059435175043",
		["mana-flow"] = "rbxassetid://104100833141112",
		["mending"] = "rbxassetid://81894259232672",
		["meteor"] = "rbxassetid://94373556742318",
		["momentum"] = "rbxassetid://128439107704421",
		["multishot"] = "rbxassetid://81324136245662", -- reworked 2026-10-26 (owner's pick: a bow with three arrows nocked; assets/concepts/blocky/ui/cards/)
		["overdraw"] = "rbxassetid://105567107886967",
		["parry"] = "rbxassetid://101228858327136",
		["piercing-shot"] = "rbxassetid://104205310249306",
		["precision"] = "rbxassetid://72501313460007",
		["quick-hands"] = "rbxassetid://133900209902456",
		["rear-arrow"] = "rbxassetid://81631605559448",
		["ricochet"] = "rbxassetid://80975436259119",
		["second-wind"] = "rbxassetid://92573249402334",
		["shockwave"] = "rbxassetid://99706902824353",
		["side-arrow"] = "rbxassetid://104569381113764",
		["soul-chain"] = "rbxassetid://105287296826875",
		["spell-pierce"] = "rbxassetid://137812805616665",
		["steadfast"] = "rbxassetid://127095803670027",
		["strength"] = "rbxassetid://99319512682888",
		["swift-arrows"] = "rbxassetid://97137683322480",
		["twin-cast"] = "rbxassetid://89633980935886",
		["vitality"] = "rbxassetid://132199266628605",
		["whirlwind"] = "rbxassetid://93818904884033",
		-- the class upgrades of 2026-10-27, Codex art on their rarity tiles,
		-- Legendaries and Mythics glowing (assets/concepts/blocky/ui/cards/)
		["phoenix-arrow"] = "rbxassetid://85983117265792",
		["rain-of-arrows"] = "rbxassetid://90550310656451",
		["black-hole"] = "rbxassetid://107641402465073",
		["elemental-orbs"] = "rbxassetid://118494344966128",
		["arcane-turret"] = "rbxassetid://86210492796030",
		["titans-grip"] = "rbxassetid://106382045408524",
		["counter-strike"] = "rbxassetid://98666038274289",
		-- the class cards of 2026-11-13, the same way
		["sniper-shot"] = "rbxassetid://129367213129332",
		["split-shot"] = "rbxassetid://108866279388920",
		["wind-arrows"] = "rbxassetid://134274543245694",
		["mana-surge"] = "rbxassetid://92034879814078",
		["frost-orb"] = "rbxassetid://79255713310856",
		["arcane-shield"] = "rbxassetid://138729156394154",
		["shield-throw"] = "rbxassetid://111019992395887",
		["blade-storm"] = "rbxassetid://106023560509222",
		["sunder"] = "rbxassetid://129654171015164",
		-- wave 2's last five (Codex, 2026-11-26; wave2_cards_2026_11_26.sh)
		["echo-slash"] = "rbxassetid://135708320442545",
		["riposte"] = "rbxassetid://104830533216722",
		["split-orb"] = "rbxassetid://104805629607464",
		["gravity-well"] = "rbxassetid://120200992574842",
		["orbiting-orb"] = "rbxassetid://70402106324323",
		-- the Assassin's ten (Codex, 2026-11-15; assassin_cards_2026_11_15.sh)
		["twin-fangs"] = "rbxassetid://81377613756035",
		["backstab"] = "rbxassetid://108203732763760",
		["quickstep"] = "rbxassetid://129751250001790",
		["serrated-edge"] = "rbxassetid://109295872984581",
		["bleed"] = "rbxassetid://109318110379622",
		["poison-trail"] = "rbxassetid://77915439868921",
		["fan-of-knives"] = "rbxassetid://112048313735456",
		["death-mark"] = "rbxassetid://127593517696959",
		["phantom-blades"] = "rbxassetid://81658600065127",
		["thousand-cuts"] = "rbxassetid://120243122334089",
		-- Thornwood's six (Codex, 2026-11-18; thornwood_cards_2026_11_18.sh)
		["web-snare"] = "rbxassetid://109546856097028",
		["thorn-burst"] = "rbxassetid://132356564537786",
		["root-hold"] = "rbxassetid://113442679427540",
		["burr-blight"] = "rbxassetid://99608010792054",
		["boar-rush"] = "rbxassetid://91694443828146",
		["ruin-cracks"] = "rbxassetid://80397573386163",
		-- The themed daggers' seven (Codex, 2026-11-18; themed_daggers_2026_11_18.sh)
		["wishing-star"] = "rbxassetid://139241169175642",
		["spur-rowel"] = "rbxassetid://125363665141363",
		["splash-wave"] = "rbxassetid://137041704554034",
		["combo-counter"] = "rbxassetid://101123560395553",
		["comet-crash"] = "rbxassetid://72842362613678",
		["bell-chime"] = "rbxassetid://115195188335152",
		["lava-burst"] = "rbxassetid://107430460320723",

		-- the owner's eleven, drawn 2026-11-03 (docs/CARD-IDEAS.md)
		["windrunner"] = "rbxassetid://79973616699349",
		["thornfall"] = "rbxassetid://110460699301461",
		["headhunter"] = "rbxassetid://84012714062141",
		["ghost-quiver"] = "rbxassetid://129878854334035",
		["twin-elements"] = "rbxassetid://92374170888120",
		["time-dilation"] = "rbxassetid://113564540290624",
		["prismatic-burst"] = "rbxassetid://88824475558780",
		["guard-break"] = "rbxassetid://125263799778322",
		["bull-rush"] = "rbxassetid://133058979425527",
		["blood-pact"] = "rbxassetid://106452127241851",
		["vengeful-spirit"] = "rbxassetid://139604690499282",
		-- the nineteen left of the forty, drawn 2026-11-27 (owner: "Build all nineteen")
		["hunters-mark"] = "rbxassetid://107113499208082",
		["pin-down"] = "rbxassetid://118274797931123",
		["serpent-arrow"] = "rbxassetid://88304107534908",
		["trick-shot"] = "rbxassetid://93259258860935",
		["barrage"] = "rbxassetid://119361249031513",
		["skyfall"] = "rbxassetid://139590304104682",
		["siphon"] = "rbxassetid://105738109802266",
		["overcharge"] = "rbxassetid://137020118035158",
		["mana-burn"] = "rbxassetid://140281686360155",
		["rune-circle"] = "rbxassetid://84398290894512",
		["arcane-tether"] = "rbxassetid://118748431554013",
		["starfall"] = "rbxassetid://88826119517546",
		["singularity"] = "rbxassetid://92912076143821",
		["bellow"] = "rbxassetid://103666224760587",
		["stone-skin"] = "rbxassetid://79942829950246",
		["grave-chains"] = "rbxassetid://76946626484480",
		["blade-cyclone"] = "rbxassetid://108360815745611",
		["reapers-harvest"] = "rbxassetid://101715156203878",
		["colossus"] = "rbxassetid://79170161286200",
		--[[ The card evolutions' own (Codex, 2026-12-05; docs/EVOLUTIONS.md,
		     assets/concepts/blocky/ui/cards/evolution_cards_prompts.py), on the gold tile. ]]
		["starburst-volley"] = "rbxassetid://119762806222045",
		["sunfire-phoenix"] = "rbxassetid://84281075341939",
		["event-horizon"] = "rbxassetid://129980845645505",
		["deep-freeze"] = "rbxassetid://104965681465136",
		["steel-tempest"] = "rbxassetid://127117282035201",
		["earthsplitter"] = "rbxassetid://136251340315956",
		["hemorrhage"] = "rbxassetid://134987007436026",
		["blade-halo"] = "rbxassetid://133321631203016",
		["arrow-storm"] = "rbxassetid://79354007250624",
		["deadeye"] = "rbxassetid://97210026112228",
		["spectral-legion"] = "rbxassetid://70733810471423",
		["twin-turrets"] = "rbxassetid://122136963470615",
		["storm-seeker"] = "rbxassetid://133528328058779",
		["orbit-nova"] = "rbxassetid://137935758886808",
		["stasis-field"] = "rbxassetid://74501149155401",
		["prism-cascade"] = "rbxassetid://113905356267064",
		["meteor-shower"] = "rbxassetid://123244222174961",
		["war-frenzy"] = "rbxassetid://94247657825515",
		["mirror-guard"] = "rbxassetid://86104141094173",
		["guillotine"] = "rbxassetid://81953587066658",
		["spirit-legion"] = "rbxassetid://94307958031072",
		["soul-reaper"] = "rbxassetid://118094621031445",
		["assassinate"] = "rbxassetid://83626265286253",
		["soul-web"] = "rbxassetid://112921639636424",
	},
	--[[ The name banner for each rarity, 984 x 558, its plate cleared
	     (`assets/ui/glow_toy_cards/clear_plates.py`): the card writes its name
	     and rarity on it in the game's font (CLAUDE.md rule 11). ]]
	banners = {
		Common = "rbxassetid://99271147813779",
		Uncommon = "rbxassetid://107353888465461",
		Rare = "rbxassetid://80064908413457",
		Epic = "rbxassetid://116215851474604",
		Legendary = "rbxassetid://133356175427301",
		Mythic = "rbxassetid://90967751254037",
	},
	--[[ The Glow Toy crystal card body for each rarity, 398 x 960, and the
	     Mythic's face-down back. ]]
	bodies = {
		Common = "rbxassetid://90671762114902",
		Uncommon = "rbxassetid://70644942812690",
		Rare = "rbxassetid://74958973294571",
		Epic = "rbxassetid://97438859201247",
		Legendary = "rbxassetid://70692305125093",
		Mythic = "rbxassetid://89130069446957",
	},
	mythicBack = "rbxassetid://126477872051221",
	--[[ The draft screen's buttons in the Glow Toy set (804 x 324, the plate
	     inside 45..758 x 48..278; pressed, it sits 30 lower): its blank
	     plates, green, blue and grey for one that cannot be pressed, with
	     their words written live in the game's font (CLAUDE.md rule 11); and
	     the dice the Reroll art carried, cut out by
	     `assets/ui/glow_toy_cards/cut_dice.py`. ]]
	buttons = {
		choose = "rbxassetid://135635811569518",
		choosePressed = "rbxassetid://103700544580820",
		chooseDisabled = "rbxassetid://101932680741168",
		reroll = "rbxassetid://88340391705752",
		rerollPressed = "rbxassetid://92158637372989",
		rerollDisabled = "rbxassetid://101932680741168",
		dice = "rbxassetid://80956788958430",
		diceDisabled = "rbxassetid://97779362416209",
	},
	--[[ The skill bar in the Glow Toy set: its frame (892 x 232, drawn
	     9-sliced so it fits any number of slots), an empty slot (256 x 256),
	     and the LV1 to LV5 badges (276 x 150). ]]
	skillBar = {
		frame = "rbxassetid://106145703765733",
		slotEmpty = "rbxassetid://118176482611632",
		levels = {
			"rbxassetid://97985655722472",
			"rbxassetid://124419960656980",
			"rbxassetid://107776677590024",
			"rbxassetid://85445061249362",
			"rbxassetid://84494525707261",
		},
	},
}

return table.freeze(CardAssets)
