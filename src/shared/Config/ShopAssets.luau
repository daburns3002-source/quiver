--!strict
--[[
	The weapon shop's pictures (`UI/ShopScreen`), 2D Codex art (CLAUDE.md
	rules 9 and 14), uploaded through Studio's MCP, keyed by a weapon's
	`Config/WeaponStats` name. Each weapon is the THREE-QUARTER view of the
	reference sheet its 3D model was built from (owner, 2026-10-25), cut out by
	`assets/ui/shop/three_quarter.py` and turned to one angle, the Acorn Bow's
	(owner, 2026-10-26); the Acorn Bow, which has no sheet, and
	the crate, coins, gems and boss items are Codex's shop sheets cut out by
	`assets/ui/shop/cutout.py`. Areas without
	art of their own show the Mossy Glade crate as a black silhouette.
]]

local ShopAssets = {
	crates = {
		MossyGlade = "rbxassetid://103986301765766",
	} :: { [string]: string },
	--[[ The game's ONE coin and ONE diamond (owner, 2026-11-12: "make sure
	     that the coin and diamond icons are universal across the game"; "i
	     like the blue diamond"). Every screen, the run HUD, the coins a kill
	     throws and the lobby's price signs draw these two; no other file
	     holds a coin or gem picture (CLAUDE.md rule 15, and
	     `tools/check.sh` fails on one). The coin is the arrow coin (owner,
	     2026-11-12: "can you make a coin that has an arrow on it?", and of
	     Codex's four, "B gold"): the shop sheet's coin redrawn by Codex with
	     an arrow minted where its leaf was, cut by
	     `assets/ui/shop/coin_arrow_cutout.py`. ]]
	coin = "rbxassetid://74678224988259",
	gem = "rbxassetid://97625421794441",
	lock = "rbxassetid://111797935148821",
	items = {
		RoyalJelly = "rbxassetid://123248195151113",
		BroodSilk = "rbxassetid://91967702339012",
		-- the Drowned Village's and Bogheart's (Codex, `items34_raw.png`, 2026-11-13)
		TollBronze = "rbxassetid://98531169043073",
		BogPearl = "rbxassetid://91760436326016",
		-- the Tempest Roc's (assets/ui/shop/icons/StormFeather.png, 2026-11-26)
		StormFeather = "rbxassetid://125127338283880",
		-- Rimeheart's (assets/ui/shop/icons/FrozenHeart.png, 2026-11-28)
		FrozenHeart = "rbxassetid://97380959518488",
	} :: { [string]: string },
	weapons = {
		TwigBow = "rbxassetid://138984353895385",
		-- the golden weapons (`Config/ClassLevels`), cut by assets/ui/shop/golden_icons.py
		GoldenBow = "rbxassetid://80794736211561",
		GoldenStaff = "rbxassetid://95611427152413",
		GoldenBlade = "rbxassetid://83209827468568",
		AcornBow = "rbxassetid://122135876273149",
		FireflyBow = "rbxassetid://123828841079142",
		MossSlimeBow = "rbxassetid://126601435061582",
		EmberFangBow = "rbxassetid://82494217234921",
		GladeSpiritBow = "rbxassetid://92824834667353",
		BranchStaff = "rbxassetid://119564183560294",
		ToadstoolStaff = "rbxassetid://104008117690219",
		LanternStaff = "rbxassetid://93870761746567",
		HootmossStaff = "rbxassetid://85808863931085",
		SlimeCrownStaff = "rbxassetid://123948487950469",
		WorldrootStaff = "rbxassetid://140570668455335",
		TimberBlade = "rbxassetid://72977638132961",
		-- the Assassin's daggers, each pair cut from Codex's sheet by assets/ui/shop/dagger_icons.py
		SplinterDaggers = "rbxassetid://127404573236617",
		--[[ The Assassin's other daggers (2026-11-17): two copies of the one dagger
		     crossed in a V (`assets/ui/shop/new_dagger_icons.py`; Mossy Glade's
		     from their own sheet, `dagger_icons.py`). ]]
		BrambleShivs = "rbxassetid://139386972856044",
		FireflyFangs = "rbxassetid://138882505542234",
		GladeFoxClaws = "rbxassetid://84950179828477",
		EmberWilfFangs = "rbxassetid://120936203635250",
		GlimmerhornDaggers = "rbxassetid://95202484396678",
		HedgePrickers = "rbxassetid://86799228009060",
		TuskKnives = "rbxassetid://128879973764523",
		BurrfangDaggers = "rbxassetid://133362098586397",
		SilkfangDaggers = "rbxassetid://106779313949192",
		LurkerClaws = "rbxassetid://103833712965923",
		--[[ Thornwood's bows, staffs and blades (2026-11-26), cut from the pictures
		     their Tripo models were made from by `assets/ui/shop/thornwood_icons.py`. ]]
		BoarTuskBow = "rbxassetid://117153528351015",
		PlumBurrBow = "rbxassetid://101349459212786",
		LurkerVineBow = "rbxassetid://73321486179859",
		SilkweaverBow = "rbxassetid://110626219186430",
		NightbarbBow = "rbxassetid://87267216322908",
		HedgeBulbStaff = "rbxassetid://130660844499746",
		BurrTotemStaff = "rbxassetid://106821170844080",
		LurkerCrestStaff = "rbxassetid://102131672615850",
		SilkDiademStaff = "rbxassetid://131386139086573",
		BlackspineStaff = "rbxassetid://139188098203831",
		BoarbackBlade = "rbxassetid://102477450092110",
		PlumguardBlade = "rbxassetid://102532095707256",
		BurrcrestBlade = "rbxassetid://132706218665594",
		SilkboundBlade = "rbxassetid://105788210390582",
		BriarbreakerBlade = "rbxassetid://73041422229583",
		DriftwoodDirks = "rbxassetid://128699316180060",
		BarnacleKnives = "rbxassetid://87442524732525",
		EeltoothDaggers = "rbxassetid://112548174254572",
		TollbellDaggers = "rbxassetid://88116642068884",
		RiptideFangs = "rbxassetid://110856580568433",
		MossShivs = "rbxassetid://85114652896452",
		SporeFangs = "rbxassetid://79693670188446",
		GlowcapKris = "rbxassetid://138657886715610",
		ToadtongueDaggers = "rbxassetid://73760706810501",
		PrismStingers = "rbxassetid://123924061366032",
		GoldenDaggers = "rbxassetid://116862874509970",
		-- Neon Circuit, a themed set (assets/ui/shop/set_icons.py)
		LivewireBow = "rbxassetid://93937739769238",
		MainframeStaff = "rbxassetid://96190862776548",
		OverclockBlade = "rbxassetid://138038264342277",
		GlitchDaggers = "rbxassetid://88706242657450",
		-- the seven themed sets after it (assets/ui/shop/set_icons.py)
		WishbrightBow = "rbxassetid://125091326015522",
		DreamdropStaff = "rbxassetid://73762885066672",
		WishcutterBlade = "rbxassetid://98992933553323",
		TwinkleDaggers = "rbxassetid://126591195906981",
		SaddlehornBow = "rbxassetid://128424090223917",
		WagonwheelStaff = "rbxassetid://126325693680900",
		TrailbossBlade = "rbxassetid://77049087708836",
		SpurDaggers = "rbxassetid://88416270043968",
		NoodleBow = "rbxassetid://136000265704592",
		SplashringStaff = "rbxassetid://93960569036840",
		BreakerBlade = "rbxassetid://133834760294587",
		SquirtDaggers = "rbxassetid://111562853189554",
		HighscoreBow = "rbxassetid://95446545866108",
		JoystickStaff = "rbxassetid://95507044423200",
		PixelBlade = "rbxassetid://96152246512098",
		TokenDaggers = "rbxassetid://94817426976419",
		OrbitBow = "rbxassetid://101263651602206",
		StarwellStaff = "rbxassetid://107463161575899",
		NebulaBlade = "rbxassetid://135650374964939",
		CometDaggers = "rbxassetid://136674893295213",
		BlossomBow = "rbxassetid://139828231345982",
		PaperglowStaff = "rbxassetid://82928948362583",
		PetalfallBlade = "rbxassetid://114215745495088",
		BellchimeDaggers = "rbxassetid://113229471693907",
		CinderstringBow = "rbxassetid://86744279731778",
		ForgeheartStaff = "rbxassetid://80676844098323",
		MoltenBlade = "rbxassetid://98691515160040",
		EmbershardDaggers = "rbxassetid://128507673345166",
		MossstoneBlade = "rbxassetid://124173705228424",
		ThornBlade = "rbxassetid://72253310337005",
		BroodsplitBlade = "rbxassetid://130245213339331",
		EmberfangBlade = "rbxassetid://71572756742642",
		GladeheartBlade = "rbxassetid://77985274346082",
		--[[ Drowned Village (area 3). Their sheets never reached `main` -- they
		     were written on `phase-3/gear-and-shops` and lost when it did not
		     merge, which is why all fourteen had no picture at all
		     (`docs/BALANCE-REPORT.md` S5). Recovered from bfe0227 and cut by
		     the same `three_quarter.py` as the rest, to the same angle. ]]
		--[[ Cut from Codex's single view by assets/ui/shop/mooring_bow_icon.py
		     (2026-12-06). ]]
		MooringBow = "rbxassetid://107030388177053",
		SlatefinBow = "rbxassetid://116241747271084",
		EelcrestBow = "rbxassetid://94554601626369",
		TollstringBow = "rbxassetid://127068128813093",
		EventideBow = "rbxassetid://120169084002514",
		ReedStaff = "rbxassetid://140683927923354",
		BuoyStaff = "rbxassetid://80964701949956",
		WellpearlStaff = "rbxassetid://92260554016203",
		TollkeeperStaff = "rbxassetid://132633383981014",
		MaelstromStaff = "rbxassetid://75434230443845",
		TidewoodBlade = "rbxassetid://105800660381375",
		TidehookBlade = "rbxassetid://97395990899488",
		CausewayBlade = "rbxassetid://123649896710338",
		TollguardBlade = "rbxassetid://90176624824473",
		StormglassBlade = "rbxassetid://70674096466544",
		--[[ Bogheart Caverns (area 4): Codex's single-view art each Tripo
		     model was made from, keyed out and leaned to the shop's angle by
		     `assets/ui/shop/bogheart_icons.py`. ]]
		PeatwoodBow = "rbxassetid://77854642596986",
		SporestringBow = "rbxassetid://85942075348140",
		GlowcapLongbow = "rbxassetid://98507755464460",
		GulpstringBow = "rbxassetid://89535313974914",
		LumenveilBow = "rbxassetid://131652720826461",
		LichenStaff = "rbxassetid://126008663286801",
		PuffballStaff = "rbxassetid://91819748629431",
		VentstoneStaff = "rbxassetid://100584963113720",
		GrandmothersStaff = "rbxassetid://101948393345443",
		MyceliadStaff = "rbxassetid://116161176804002",
		BogironBlade = "rbxassetid://103649482550008",
		ShellbackCleaver = "rbxassetid://72217408196003",
		CaplightBlade = "rbxassetid://84960466576463",
		GulpfangBlade = "rbxassetid://96938087300130",
		DeepglowBlade = "rbxassetid://99421700524406",
		--[[ The Windswept Cliffs (area 5): Codex's single-view art each Tripo
		     model was made from, keyed out and leaned by
		     `assets/ui/shop/windswept_icons.py`, the daggers crossed in pairs. ]]
		SlatewoodBow = "rbxassetid://133742907801002",
		HarpyBow = "rbxassetid://130585073767301",
		GalestringLongbow = "rbxassetid://88124773959801",
		RocsWingBow = "rbxassetid://89053002794151",
		SkyrenderBow = "rbxassetid://99949228439441",
		CloudspunStaff = "rbxassetid://96604832922790",
		GustcallerStaff = "rbxassetid://74596668918659",
		PrayerflagStaff = "rbxassetid://88248538769309",
		TempestStaff = "rbxassetid://90365967811478",
		EyeOfTheStorm = "rbxassetid://126701549126145",
		LedgestoneBlade = "rbxassetid://82580002455346",
		RamhornCleaver = "rbxassetid://94632151829982",
		WindcutterBlade = "rbxassetid://93270409602047",
		StormtalonBlade = "rbxassetid://124484462633933",
		ThunderheadBlade = "rbxassetid://73573310500453",
		FlintTalon = "rbxassetid://92570983118719",
		HarpyClaw = "rbxassetid://120117726588354",
		StormQuill = "rbxassetid://136521562218402",
		ThunderbeakDagger = "rbxassetid://106782679292573",
		ZephyrFang = "rbxassetid://75217226709521",
		--[[ Frostpeak Pass (area 6): the same, by
		     `assets/ui/shop/frostpeak_icons.py`. ]]
		SnowpineBow = "rbxassetid://137950115273054",
		SnowspriteBow = "rbxassetid://92618607166399",
		GlacierLongbow = "rbxassetid://81960611173641",
		YetiKingsBow = "rbxassetid://115479308395736",
		AuroraBow = "rbxassetid://72479633669071",
		IcicleStaff = "rbxassetid://123479171838232",
		FlurryStaff = "rbxassetid://105364233365181",
		ShardheartStaff = "rbxassetid://115845162305712",
		FrozenHeartStaff = "rbxassetid://134833864037599",
		NorthernLight = "rbxassetid://104166748200658",
		FrostbittenBlade = "rbxassetid://93727183610437",
		YetiCleaver = "rbxassetid://85473770762367",
		GolemshardBlade = "rbxassetid://126703312389828",
		AvalancheBlade = "rbxassetid://139504260079447",
		Glacierbreaker = "rbxassetid://82682819311764",
		IcePick = "rbxassetid://129829412173712",
		YetiClaw = "rbxassetid://105363623605778",
		IcicleFang = "rbxassetid://98188830041621",
		CrownshardDagger = "rbxassetid://112746277318429",
		BorealisFang = "rbxassetid://120934859254279",
	} :: { [string]: string },
}

return table.freeze(ShopAssets)
