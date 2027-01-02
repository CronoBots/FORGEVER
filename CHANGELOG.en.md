# FORGEVER (formerly Forever Optimizer) — changelog (English)

Since 3.9.5, every version has the same notes in English and in French (CHANGELOG.md). On CurseForge, each version shows the English notes first, then the French ones, like the project page.

## 3.15.2
### Important
- **After this update, quit the game completely and start it again.** A /reload is not enough: the addon has new files and new modules.

### New
- **FORGEVER has its web page.** Screenshots, features, install steps and answers to common questions, in six languages (English, French, German, Spanish, Portuguese, Russian): cronobots.github.io/FORGEVER
- **Talent to take.** Each time you gain a talent point, a discreet word tells you which one to take, from your plan or the build you follow. It waits for the end of combat. Turn it on in Settings › Your class. <!-- option: talentPlanNext -->
- **Outbid.** A word on screen, with the item and your bid, when another player outbids you at the auction house. Turn it on in Settings › Auction house. <!-- option: ahOutbid -->
- **Group quests on monsters.** Hover a monster: under the quest that needs it, you see where each group member who has FORGEVER stands. Outside dungeons. Turn it on in Settings › Quests. <!-- option: questGroupTip -->
- **Dungeon step by step.** On a dungeon's map, the numbered route: bosses and, between them, the doors, keys and items not to miss. The current step moves on when a boss falls, or with “Previous step” and “Next step”. Fifteen dungeons have their route, from The Deadmines to Stratholme. “Route” button on the map to turn it off.
- **What to do now.** On the home page, three cards: your nearest quest, your best upgrade and a dungeon at your level. A big “Take me there” button places the pin and starts the arrow. Turn it on in Settings › General. <!-- option: homeNow -->
- **Coexistence.** Another installed addon does the same thing as one of FORGEVER's helpers? In Settings › Coexistence, you choose for each part: both, FORGEVER, or the other addon. FORGEVER never touches the other addon's settings: it only stands its own part back. If you choose nothing, nothing changes.
- **German, Spanish, Portuguese, Russian.** FORGEVER shows in your game's language, with the game's own words. What is not translated yet stays in English. Only your language is loaded, so the addon starts faster. To change it: Settings › General › Language.
- **Path drawn on the map.** With the arrow, your route shows on the world map: dots that go around the terrain on foot, then flights and boats in blue. Settings › Map and travel. <!-- game: The path on the map | Dots show you the way to your destination. | INV_Misc_Map_01 | set:arrowPath -->
- **Route with several stops.** Hold Shift while clicking "Take me there": the place is added to your route instead of replacing your destination. Stops are numbered on the map, the arrow moves on to the next one when you arrive, and a bar at the bottom of the map offers "Shortest order", "Next stop" and "Clear". Right-click the arrow: the route is paused. Settings › Map and travel. <!-- option: arrowStops -->
- **Ctrl + right-click on the map.** The pin goes where you click and the arrow takes you there. With Shift as well, the place is added to your route. Settings › Map and travel. <!-- option: arrowMapClick -->
- **Back to your corpse.** As a ghost, the arrow leads you to your corpse by itself. After a death in a dungeon, it takes you back to the dungeon entrance, the one of the wing where you fell. Settings › Map and travel. <!-- option: arrowCorpse -->
- **A more comfortable arrow.** A soft sound on arrival, the opacity you choose (it turns opaque again under the mouse), a lock so you no longer move it by mistake. And when no path is known from where you are, it stays on screen and tells you which zone to head to. Settings › Map and travel. <!-- option: arrowSound -->
- **Reminder before a guild event.** A quarter of an hour before an event you signed up for (present or maybe): a word on screen and a sound, once. Turn it on in Settings › Guild. <!-- option: guildEventRemind -->
- **Raid night report.** During a raid, the addon notes the bosses defeated or failed with the time, the epic items received and by whom, and everyone's attendance. Read it again in Guild › Raids › Reports, with a text ready to paste into your messaging app. Turn it on in Settings › Guild. <!-- option: raidReport -->
- **Fun records.** The game counts your falls, drownings, hearthstones, hugs… Compare them with your guild on the guild home page ("See" › Fun records): the first on each counter holds a title ("Gravity Tester", "Hogger's Favourite"…). Turn it on in Settings › Guild. <!-- option: funRecords -->
- **Tooltip: good for your other character, even later.** The "Also upgrades" line now counts characters still too low for the item, with the level at which they can wear it. <!-- option: useAlt -->
- **Links for everything.** A dungeon's page has a "Links" button: the dungeon's address, and that of the chosen boss or quest, to copy into your browser. Alt + click on a class quest gives its link too. Links now open in your language.
- **Auction house: the real cost.** Each upgrade on sale shows its real cost: its price, minus what a vendor will give you back the day you replace it. You can sort by it, and keep only gains of at least 2, 5, 10 or 20%. All of it sits in "Sort and filter".
- **A brand-new menu.** Eight evenly spread tabs instead of ten: your first name (home, reputations, achievements, collections, bags), your gear, your class (talents, spells and, for a hunter, pets), PvE, PvP, your professions, the auction house and your guild. The list on the left and the page sit in a single frame. Every page has one place only, and none is gone: the professions you don't have fold into one line, and the auction house has its four views in the list. <!-- game: A brand-new menu | Eight tabs, with each topic's pages on the left. | logo | home -->
- **Your portrait in the menu.** At the top of the window, your face in front of your name and your class icon in front of its name. <!-- option: tabIcons -->
- **PvP and PvE in French.** The French version now uses PvP and PvE everywhere, like players do.
- **A home page made for you.** Your character in 3D with its title and guild, its pet by its side, and its current stats. On the right, the piece to go after with its steps, and a button to track it on screen; three things to sort out; then your progress: upgrades, PvP rank, this week's raids, reputations, today's Reals. <!-- option: homePet -->
- **Your game statistics on the home page.** Creatures killed, quests completed, honorable kills, time played: what the game has counted since your character was created. <!-- option: homeLife -->
- **A single Statistics page.** In your tab, right after achievements: the most telling ones by topic (adventure, combat, PvP, wealth), then all of the game's. Click a star to pick the four on your home page. It replaces the two lists in Achievements and Legacy.
- **Every Legacy point, guided.** The progression guide details the steps of each challenge: places to discover, dungeons, profession trainers, quest chain… One click takes you there. “Track on screen” puts the challenge under your quests, and the arrow moves on to the next step by itself. <!-- option: goalsHeritage -->
- **Explore the zone you're in.** Missing places here? A line under your quests offers to track them: one click, and the arrow goes from one to the next. One cross, and this zone is never offered again. <!-- option: goalsZone -->
- **Explore from the map or your achievements.** On the world map, the spyglass shows what's left to discover in the zone shown. In Achievements, “Track” now guides explorations too. <!-- option: goalsZoneMap -->
- **Pets, family by family.** One 3D card per family, yours first. Open it: all its looks, the beasts that wear them, where to find them, and its abilities. Each family now shows its real number of beasts: 80 cats instead of 36. <!-- game: Pets by family | Each family in 3D, its beasts and where to find them. | Ability_Hunter_BeastCall | pets -->
- **A capture tracked like a quest.** “Track the capture” on a beast's sheet: the nearest stable, the trip, the place where it appears, all under your quests with the arrow to guide you. Once tamed, it joins your completed captures. <!-- option: goalsPets -->
- **Your goals in the quest log, like real quests.** Under your quests, the “FORGEVER” section. One click opens the goal's page inside the log: the story, the steps, the reward, and the “Abandon”, “Take me there” and “Track” buttons. The box on the right chooses what stays on screen. <!-- option: goalsLog -->
- **Your arcanum, guided from start to finish.** On your helm or leggings page, “Track on screen”: each material of the libram quest, where to get it, the nearest plant or crystal, then the NPC to bring it all to. The same button tracks your other enchants. <!-- option: goals -->
- **Zone, dungeon or raid before the title.** Each goal first says where it takes place: on screen, in the quest log and on its page. <!-- option: goalsPlace -->
- **Goal done, goal gone.** Once reached, it stays ticked for a few seconds, then leaves by itself. <!-- option: goalsTidy -->
- **A piece sold for reputation? Guided too.** The points you still need, what raises it, then the quartermaster who sells it and the price when it is known. The arcanum also says how many crystals to trade, and at which pylon. <!-- option: goals -->
- **The mail letter no longer hides.** Mail read but not collected: a letter stays near the minimap as long as there is something to take, battleground marks included. <!-- option: mailIconKeep -->
- **Alterac is easier to read.** Capture timers wrap onto several rows instead of crossing the screen. On the map, timers are smaller and no longer overlap. At the top, Alliance captures sit on the left and Horde captures on the right, each with its tower, graveyard or mine icon, a short name, and always in battlefield order, north to south. <!-- option: bgHelperBases -->
- **A fuller character sheet.** On the My characters page: each one's time played, what their bags and bank are worth, and their most valuable items. <!-- option: charWealth -->
- **You pick the currencies at the bottom of the bag.** Right-click a currency or a mark to remove it; Settings › Bags › "Currencies and marks shown" brings it back. <!-- option: bagLowMoney -->
- **Your sections, at the bank too.** With "Sections your way", bank titles work like the bag's: drop an item on one, right-click to create your own. And a piece dropped on "T0.5" or another tier stays there. <!-- option: bagSectionsEdit -->
- **Your goals' items, with the quests.** The bag puts what a tracked goal needs under “Quests”, like the tubers of an arcanum. <!-- option: bagGoals -->
- **Paste your shopping list.** At the auction house, "Import a list" now reads plain lines such as "3 x Linen Cloth". And the list tells you when there are not enough: "only 2 of 5 for sale".
- **A more forgiving search.** A typo? It offers what is spelled almost the same. And "/wfo mana potion" starts the search straight away. <!-- option: findNear -->
- **Previous page, with the mouse.** With the mouse over the window, the side buttons go back to the previous page and forward again. <!-- option: hubMouseNav -->
- **Turn everything off in one click.** In the settings, each topic now has "Turn all off", next to "Default settings".
- **Coexistence offers itself.** A new addon does the same as one of your helpers? The next time you open FORGEVER, the Coexistence page opens, only once. <!-- option: cohabFirst -->
- **A broken helper no longer gets in the way.** After five errors in a row it stops itself until the next reload; the rest carries on. <!-- option: safeStop -->
- **A rare's name is no longer written twice.** On hover on the map, its name stays in the tooltip, no longer above its portrait. <!-- option: rareDots -->
- **Other players' buffs.** In dungeons and raids, a card tells you which useful buff is missing and who can cast it; one click sends them a short message. Tick the ones you want under "Choose…". <!-- option: buffAsk -->
- **BiS in one place.** Gear page, “BiS list” tab: the best picks for each slot, for your spec or for another class. The BiS page and the “By slot” view of Upgrades showed the same thing: they are gone. Upgrades now opens on “My top 3”. <!-- game: BiS list | The best picks for each slot, on one page. | INV_Sword_39 | gear -->
- **Alterac: the game's logos.** In front of each side's average rank, you now get the Alliance and Horde logos from the game's score bar. <!-- option: bgHelperOne -->
- **“Tell the raid the average ranks” removed.** The game closes chat to addons as soon as you enter a battleground, so the message never went out. Both sides' average rank is still shown on screen.
- **Rank points per game fixed.** A win gives 100 points, 150 during the call to arms; the addon then follows your own games. <!-- option: bgStats -->
- **Your group's average PvP rank.** In a party or raid, a small line above the group frames. Hover it to see everyone's rank. Turn it on in Settings › PvP. <!-- option: groupRank -->
- **Your PvP rank on the minimap edge.** A round button with your rank badge, drag it wherever you like. Hover it: your points, and how many wins or losses you still need, with and without the call to arms. <!-- option: pvpRankIcon -->
- **A simpler Professions menu.** Every profession in the left list, with its icon: yours first. Pick a profession, then a tool (recipes, to learn, level up, costs): the tool stays open when you switch profession.
- **A less intrusive window.** It opens slightly smaller. You can still resize it at the bottom right, or by dragging its corner.
- **Costs and profits for every profession.** The page also prices the professions your character does not have: your other characters' recipes, or else all of the profession's recipes.
- **My characters without white blocks.** The tiles of the sheet (to do, raids, professions) are no longer half covered in white.
- **Your class's mounts only.** Paladin and warlock mounts are no longer offered to other classes.
- **Clearer sets.** When you own a set's pieces without wearing them, the line tells you how many to wear for the bonus.
- **Mail marks counted.** At the bottom of the bag, each battleground mark also counts the ones waiting in your mail, and the "/30" is gone. <!-- option: bagLowMoney -->
- **A single vendor price.** The game's "Sell Price" line gives way to FORGEVER's more detailed one (Settings › Tooltips to bring it back). <!-- option: tipOnePrice -->
- **Cleaner item tooltip.** The logo in front of "FORGEVER", a single green, a gold line, and the "Vendor" and "Auction house" prices aligned on the right: the price of one piece first, then the stack total.
- **Grey items: vendor only.** The tooltip of a grey item no longer shows an auction house price. <!-- option: tipPrices -->
- **Easier to read tooltip bottom.** "Owned" in gold like the other lines, "bags 1" instead of "1 bags", and every profession written in "Used in" when there is room. <!-- option: itemCounts -->
- **BiS list: what you already have.** A green tick in front of "BiS 1" when the piece is on you, in your bags or your bank.
- **Sales on the way: the right amount.** When a sale goes in several parts, the money expected follows the number sold. <!-- option: mailIconSales -->
- **Dates your way.** Month/day in English, day/month in other languages, everywhere in the addon. When you create a guild event, type the date the way you see it.
- **The path goes around big trees and rocks.** It only knew the slopes: it now leads you past the giants of Felwood, no longer through them. <!-- option: arrowPath -->
- **One path for the arrow and the dots.** The arrow follows exactly the line on the map, turns smoothly and no longer jumps from one way to another. <!-- option: arrow -->
- **An arrival time you can trust.** It follows your real speed: on foot, swimming or mounted. <!-- option: arrow -->
- **Underground too.** In Timbermaw Hold and the tunnels to Mount Hyjal, the arrow follows the real corridor. In any other cave, it leads you back the way you came in. <!-- option: arrow -->
- **A nearby rare, in one click.** Its portrait shows under your quest targets. Click it to target it, with your mark over its head. On for everyone, you can turn it off in Settings › Map. <!-- option: rareFaces -->
- **No more taken monsters.** Clicking a target skips those another player is already fighting, and tells you if there is no other in sight. <!-- option: questFaces -->
- **An objective no longer looks like a quest to pick up.** On the map, a step of a quest in progress shows three dots, not a "!". <!-- option: questAreas -->
- **The right step first.** An item to find, an item to use or a portal to take before the rest, which your log does not mention: the arrow leads you there and tells you what to do. About forty quests fixed, including "Corrupted Sabers". <!-- option: arrow -->
- **Every quest checked.** Each objective was compared with the latest Forever data. Nearly 1,400 more quests know where to go once done, mostly repeatable ones, and the addon knows more places in Mount Hyjal. <!-- option: arrow -->
- **Lighter.** Quests use far less memory: the addon now reads only the ones in your log.
- **Smoother.** Swapping a piece of gear with the window open no longer causes a hitch, and the Gear page opens twice as fast.
- **Settings that respond right away.** Every option was tried one by one. Turning off achievement tracking, a rare alert or a bag line now takes effect at once.
- **Felwood plants.** The arrow waits until you reach the plant before showing the next one, and knows more places. <!-- option: goals -->
- **Pins that clear themselves.** A pin placed by FORGEVER goes away when you arrive, when the objective is done or when you follow something else. <!-- option: arrow -->
- **Clearer quest targets.** One card per quest, with its monsters, your progress and the distance, and only the quests of your zone. Click a quest's name to follow it. <!-- option: questFaces -->
- **Quests in the right place.** The game sometimes shows a quest in the wrong zone (Felwood's Blood Amber, in Mount Hyjal). The arrow now checks every quest against its known places and leads you where it is really done. <!-- option: arrow -->
- **Mount Hyjal and the Riverglades have their real path.** The arrow no longer cuts through mountains: it takes you into Hyjal through the tunnels south of Winterspring, and into the Riverglades by their real roads. Timbermaw Hold can be crossed too. <!-- option: arrowPath -->
- **Smaller crossings on the map.** The icons marking a way between two zones are smaller. <!-- option: lmTransitions -->
- **The right flight, at a glance.** Tracking a quest or a goal far away? At the flight master, an arrow shows where to land. Click its label and off you go. <!-- option: arrowFlight -->
- **The path on the minimap too.** The arrow's dots now show on the minimap, near you: they follow your steps, the zoom and the rotation. <!-- option: arrowPathMini -->
- **Your goals, like quests.** Add a piece to your wish list: it shows under your quests with its steps (the dungeon, the boss, the quest, the vendor, the materials). One click and the arrow takes you there. If you already have a wish list, its first five pieces are there as soon as you log in. Settings › Quests. <!-- option: goals -->
- **Enchants, profession and reputation too.** The "Track on screen" button of "My enchants", the profession plan you follow and the reputation you follow become goals, with what is left to do. For a piece to have crafted, the block tells you who knows it. <!-- option: goals -->
- **Better sorted settings.** Every feature sits under the right heading, with its options right below. And what could not be turned off now has its switch: tooltip prices, sounds, bosses told to the group, and each part of the sheet you share with your guild.
- **More help from the start.** A new player begins with nine more helpers, such as flight times or the drowning alert. Your own settings don't change.
- **A real countdown on your cooldowns.** The time left is written large on your spells, potions and trinkets, instead of the dark sweep. The icon turns grey and dark while you wait, then gets its colors back. On for everyone, you can turn it off in Settings › Combat. <!-- option: cdNumbers -->
- **Your progress to the right of the health bar.** On a quest monster, the picture and the “2/8” now sit on the right, after its level. If you had picked a spot yourself, it stays. <!-- option: questMarks -->
- **No more stutter at the auction house.** Reading prices no longer freezes the game: the work is done gently, even on a slower computer. The reading shows how far along it is, as a percentage. And saved prices use far less memory.
- **Your addons' memory.** Which addon weighs the most? A list shows you, and points out the ones that keep growing. Click an addon to see its modules. In Settings › General › Help.
- **A lighter save file.** The loot roll details of your dungeons take much less room, and nothing is lost.
- **FORGEVER knows your faction and your race.** The quest giver, vendor or dungeon it suggests is always on your side, and an item each faction gets from a different quest shows yours.
- **Many more class quests.** Undead paladin, human hunter, Skyborne, Cat Form, lockpicking, the incubus, the warrior's armor, the mage's robe: every step, with its quest giver.
- **Closer to your class.** Ammo for warriors and rogues, poisons, powders and gems are tracked as soon as you need them. Buff reminders also know the healthstone, the soulstone and the mana gem. <!-- option: homeClass -->
- **Your quest targets, on the left of the screen.** The 3D face of the monster to kill, or of the one carrying the item you need, with the quest logo and your progress. Only quests from the zone you are in. Click it: it is targeted, with your mark over its head. Right-click: the arrow leads you there. Hover it: a handle appears to move the whole block. On from the start. <!-- game: Your quest targets | The face of the monster to kill, on the left. One click targets it. | Ability_Hunter_SniperShot | set:questFaces -->
- **Your goals, told like real quests.** Right-click a goal: the quest log's parchment opens, with what is asked, each step, where to do it, the reward and the cost. Click a step and the arrow takes you there. <!-- game: Your goals as quests | Gear, profession, reputation: the steps, where to go and the cost. | INV_Misc_Book_08 | set:goals | goals -->
- **Where to find every material.** Enchant, profession or recipe: each ingredient says how many you are missing and where to get it: the vendor, the monster, your own gathering or the auction house, with its price. The goal starts with what is in your zone. <!-- option: goalsWhere -->
- **Nothing left behind in the bank.** An item to hand in is only ticked when it is in your bags. Otherwise the goal tells you and sends you to the bank first. <!-- option: goalsBank -->
- **Mailed purchases counted right.** A purchase you already collected and used is no longer said to be “in your mailbox”. <!-- option: goals -->
- **Goals: names always show up.** After a reload, "Loading item…" no longer stays on screen. <!-- option: goals -->
- **At the auction house, everything is ready.** The goal says what to buy, how many and for about how much. Open the auction house: the item is already searched, you only have to buy it if you want. And what is waiting in your mailbox is no longer asked for. <!-- option: goalsAH -->
- **Nearest first.** A goal with several steps always starts with the one you can do closest to you, and changes as you travel. For an arcanum, the monster camps and plants to find are now on the map. <!-- option: goals -->
- **Stop tracking in one click.** A small cross to the right of each goal on screen. Like a quest, it stays in your log: pick it up again whenever you want. <!-- option: goals -->
- **A quest to do? It's all there.** When a step is a quest from your log, the goal shows what it asks for, where you stand (“7/15”) and where to go. <!-- option: goals -->
- **Every place on the map.** The world map shows each monster, vendor, plant or vein your goals need. <!-- option: goalsMap -->
- **Track anything you want.** A dungeon, a raid, an access, a piece of gear, a mount, a pet, a rare, your next PvP rank or the library books: the “Track as a quest” button is on their page. One click to start, another to stop. <!-- option: goals -->
- **Dungeon or raid? A group first.** The goal tells you how many players you need and at which levels, counts those you have, then leads you to the entrance and ticks off the bosses you defeat. <!-- option: goals -->
- **Even more to track.** “Track as a quest”: your spells to learn, your pet's, a weapon skill, your talent plan, a recipe or a class quest chain. And a tracked reputation now tells you what to hand in and who to kill to raise it. <!-- option: goals -->
- **Best gear and talents up to date.** Guides, simulations and builds re-read on January 2.

## 3.15.1
### Important
- **After this update, fully exit and restart the game.** A /reload is not enough: the addon has new files.

### New
- **Guild: a real dashboard.** The overview shows at a glance the next raid and who is coming, how raid-ready the guild is, and what needs attention. Click a line to open the right page. <!-- game: Guild dashboard | The next raid, the state of the guild and what to watch. | INV_Misc_Note_06 | guild -->
- **Guild: the Management page.** In Members, the "Management" view shows who has been away for a month, which classes and roles are missing, and prepares a recruitment message to copy.
- **Guild: the journal.** On the guild home, the "Journal" view tells arrivals, departures, promotions, level 60s and raid bosses defeated.
- **Map: a clear panel for your markers.** The FORGEVER button on the map opens a panel sorted by theme, with checkboxes and an explanation on hover.

### Improvements
- **Foldable guild chat.** It sits at the bottom of the overview: the last message stays visible, one click opens it fully.
- **My enchants.** The top of the page says which spec and which list (pre-raid, raid or PvP) the advice is for.
- **Hunter weapon enchant in PvP.** It is picked from your stats: Agility comes before Crusader. And a two-handed weapon is now called "Two-handed" on the page.
- **Single-piece world map.** Rares, chests, fishing pools, herbs and ores, tameable beasts and guild members now show there, in the right place.
- **Dungeon window: foldable parts.** Click "Bosses", "For you", "For the group" or "Quests" to fold that part; click again to open it.
- **Map: rare portraits and a real chest.** Each rare shows its face instead of a plain dot (greyed once killed): a single portrait, its other possible places as small dots that grow on hover; chests have their own icon and fishing pools show the fish you catch there.
- **Rares: patrols and minimap.** Hover the portrait of a patrolling rare: its route is drawn on the map. A place shared by several rares is now a single dot that names them all. New option: rares and chests on the minimap too.
- **Hunter BiS: quiver and ammunition.** Two more rows in the hunter tables: the quiver (or ammo pouch) with its ranged speed bonus, and the ammunition with its damage. The "Holy Shock" paladin gets its libram back.
- **BiS: a cleaner table.** Both rings and both trinkets sit together in the first-pick column. For weapons, only the best kind is shown (two-handed, or one in each hand). <!-- game: Cleaner BiS | Rings and trinkets in pairs, a single kind of weapon. | INV_Sword_39 | gear -->
- **Dungeons: bosses in 3D.** A boss page shows it in 3D (drag to turn, mouse wheel to zoom); a "3D" button goes back to the portrait. On the dungeon map: order numbers, the hovered boss in 3D, its best pieces for you, and three settings (names, order, "for me"). The dungeon picture is the background of a boss's whole page, with the bosses, their abilities (now named) and their loot below. Under a boss's loot, a small map shows where it is in the dungeon. The dungeon list has bigger pictures. Every open dungeon now has its map (six more), and 60 more bosses sit at their real place. <!-- game: Bosses in 3D | Every boss in 3D, its place in the dungeon and its loot. | INV_Misc_Head_Dragon_01 | instances -->
- **Rare alert: the rare in 3D.** Its 3D model floats on screen, no background, with its name, level and buttons below (setting "The rare in 3D").
- **Bags: what to sell, set apart.** "Useless" becomes "Sell to vendor" and also takes bound gear that is no use to any of your specs or that your class cannot wear. New "Sell at the AH" section for gear that is not bound yet and is no upgrade.
- **Bags: quest items to delete.** Those whose quests are done get their own "To delete" section. With the "Quest item: keep or delete" setting, the tooltip says which quest still needs an item.
- **BiS: an easier table to read.** The best pick stands out (coloured band, bigger icon, bold name), picks 2 and 3 are quieter.
- **Bags: library books go with quest items.** They were filed under Crafting.
- **Sales on their way, on the game's mail icon.** On for everyone, can be turned off in Settings › Tooltips. Hover the letter near the minimap: your sales, their amount and the total, the marks waiting for you (counted at the end of each match) and the items left in your mailbox. Amounts no longer show a "≈".
- **The mail icon stays while there is mail to pick up.** Mail read but not taken: the minimap mail icon no longer disappears, and shows what is inside.
- **Bags: sales money no longer shows at the bottom of the bag.** It still counts in the grey total in brackets, and shows on the game's mail icon. To see it again in the bag: Settings › Bags › "Money from sales on their way".
- **Map: icons no longer vanish.** On the one-piece world map, every visible zone keeps its rares, chests and landmarks, not only the one in the centre.
- **Attunements: followed live.** A quest whose objective is done says "turn it in", and the page updates as soon as your quest log changes.
- **Minimap button: simpler.** Click for the window, right-click for settings. The Shift, Ctrl and Alt shortcuts are gone, and the tooltip is shorter. It is a little bigger, 115% for everyone; change the size in Settings › Minimap › "Button size" (135%: the size of the game's moon).
- **Gear: the "BiS by slot" page shows the same picks as the BiS tab, the guides' ones.** No more items added from stats, in the BiS tab either.
- **Tooltips: the wishlist star now shows properly.**
- **The window adapts when the screen size changes.**
- **Small polish on every page.** From a new set of screenshots: singular wording where needed, cleaner numbers, "New" well placed in the dungeon list, readable headers in achievements, better spaced buttons.
- **Lists: a fade at the bottom.** While more rows are below, the list fades out softly instead of being cut off.
- **Lighter during play.** The addon no longer repeats the same work for nothing: creatures already seen on mouseover, minimap marks, dots and routes in zones with nothing to show. Auction house prices also take less room.
- **Boss loot: a number on every piece.** Green for what it brings you, grey for what you would lose, “worn” if you already have it.
- **Gear lists and stat weights up to date.** Guides, simulations and PvP lists re-read on December 29.

## 3.15.0
### Important
- **After this update, fully exit and restart the game.** A /reload is not enough: the addon has new files and a new module.
- **Shared auction house prices.** Prices read by your guild and by other players reach you, and yours reach them. It is on for everyone; you can turn it off in Settings.
- **Received items on screen: off.** The scrolling list shown when you pick up an item is turned off for everyone. Turn it back on in Settings.

### New
- **Where to find.** Type an ingredient's name: the page tells you where to get it most easily. Monsters by zone with their rates, gathering, fishing, crafting, chests. <!-- game: Where to find | Type an ingredient: the page tells you where to get it most easily. | INV_Misc_Spyglass_02 | find -->
- **Mounts and pets.** The ones you own, the ones you are missing, and where they come from: merchant and price, loot, quest. One click sets the pin on the merchant. <!-- game: Mounts and pets | The ones you are missing, and where they come from. | Ability_Mount_RidingHorse | collection -->
- **Monster patrols.** A monster that patrols? One click draws its route on the map and on the minimap, without even adding it to your list. <!-- game: Monster patrols | The route of a patrolling monster, on the map and the minimap. | INV_Misc_Map_01 | skull -->
- **Reputations: how to raise each faction.** The quests that give some, their points, where to pick them up, and what is left until Exalted. "Follow this reputation" marks its quest givers with a green "!". <!-- game: Raise a reputation | The quests that give some, and what is left until Exalted. | INV_Misc_Note_02 | reps -->
- **A new home page.** Your path for the day, large illustrated cards and your next step in big letters. <!-- game: New home page | Your path for the day and your next step, in big letters. | INV_Misc_Book_09 | home -->
- **My enchants.** A page to see at a glance the best enchant for each piece.
- **Portraits.** Every monster to mark and every rare now has its portrait.
- **Monsters module.** Monsters to mark, patrols and "Where to find" form a module of their own, which you can untick.
- **Settings preview.** Hover a switch: a picture shows what it displays.
- **Two-handed or one in each hand?** In the best-gear lists, the page tells which gives your spec the most: a two-handed weapon, or one in each hand.

### Improvements
- **Quests and reputations.** Reputations join the quests module, and the quest list reads in three groups.
- **Reputation bar.** It turns on from the faction's page, in one click.
- **World map.** The addon's pins also show on a one-piece world map, if you use one.
- **Modules.** Pets unticks itself if you are not a hunter, and each module shows its weight.
- **Settings.** All the options of a topic show without unfolding anything.
- **Good deals.** Crafts to resell are ranked by reliability.
- **Tooltip.** The PvP best gear list is there too.
- **Battlegrounds.** The "queue ready" banner blends into the game window, and the average rank shows alone beside the logos.
- **Quest marker on monsters.** It sits above the health bar, with the picture of the item to collect, your progress and the drop chance below. Its glow is golden and no longer lights the bar.
- **Achievements.** The page takes the parchment of the game's spellbook.

### Fixes
- **Arrow.** A quest to hand in now points to the character in your zone.
- **Button bar.** Stored buttons show again.
- **Reputations.** A character found in several zones is shown on your side, and a turn-in already done is no longer offered.
- **Home and guild.** A few names and texts that displayed badly are fixed.
- **Single-piece map.** Flight masters no longer have a black shadow under them.
- **Average rank to the raid.** The start-of-game message leaves earlier.

## 3.14.0
### Important
- **After this update, fully exit and restart the game.** A /reload is not enough: the addon has new files and a new module.

### New
- **Enchants: your shopping in one click.** On each piece, the materials of the advised enchant and what you already own. One button adds them to your shopping list, another adds everything you are missing. <!-- game: Enchants to your list | The materials of the advised enchant, in your shopping list in one click. | Trade_Engraving | gear -->
- **Shopping at the auction house.** Your list with the price of each line, the total and the gold you are short of. A discreet reminder tells you how much is left to buy, without opening anything for you. <!-- game: Shopping at the auction house | Your list, the price of each line and the total, with a discreet reminder. | INV_Misc_Coin_02 | set:ahShopHint | ahShopHint -->
- **Arcanums: the libram quest explained.** What to bring, item by item, where to find it, and the gold the NPC asks for. <!-- game: Libram quest | What to bring for your arcanum, and where to find it. | INV_Misc_Book_11 | gear -->
- **Crafters in your guild.** Those who can apply the enchant, online first. A click on a name prepares your message: you only have to send it.
- **Settings in the what's new window.** Each new feature turns on or off in this window, and the advised helpers that are still off for you are offered there.
- **Bags module.** Sorted bags, sorting and "Your items" are now a module of their own, which you can untick.
- **PvP enchants.** Neck, shoulders and off hand are advised. The neck never was.

### Improvements
- **"Best" in the tooltip.** When two items share the same name, the line says where the best one comes from.
- **Gear.** An item that requires a profession is no longer advised if you do not have it, and an item you set aside gives way to the next choice.
- **Auction house.** An interrupted scan no longer erases prices or good deals.
- **Guild bank.** You choose which tabs are shared, and a tab you cannot see keeps what was known about it.
- **Best gear up to date.** The guides' lists were re-read on December 25.

### Fixes
- **Guild bank.** An error when opening the page, after opening your own bank, is fixed.
- **Full bags.** Without a merchant, a valuable item marked "to sell" is no longer the first one offered for destruction.
- **English game client.** Profession trainers and profits are found again.
- **Map.** A single dot when a fishing pool and a chest are in the same place.

## 3.13.0
### Important
- **After this update, fully exit and restart the game.** A /reload is not enough: the addon has new files and new modules.

### New
- **The BiS tab.** The best gear for every class and spec, slot by slot: pre-raid, with raids, by level phase and for PvP. <!-- game: The BiS tab | The best gear for every class, slot by slot. | INV_Sword_39 | gear -->
- **Rares and chests.** A module of its own: rare monsters and chests on the map, what they drop, and an alert when a rare is near you. <!-- game: Rares and chests | On the map, with their loot and an alert when one is near you. | INV_Misc_Head_Dragon_01 | rares | rareAlert -->
- **Full bags.** When an item no longer fits, the addon tells you which one and how to make room: combine, move, use, sell, and only then destroy what is worth the least. <!-- game: Full bags | The item that does not fit, and how to make room without losing anything. | INV_Misc_Bag_10 | set:bagsFull -->
- **Your items.** A window that sorts your bags and bank by what to do with them: quests, profession, to open, to sell. With your lists, notes and marks. <!-- game: Your items | Your bags and bank, sorted by what to do with them. | INV_Misc_Note_01 | set:reviewOpen -->
- **What is this item for?** The tooltip tells you: the quests and professions that need it, what a key opens, what a meal or a potion gives you. Each line is turned on in Settings. <!-- game: What is this item for? | Quests, professions, keys, meals: the tooltip tells you. | INV_Misc_Book_09 | set:useQuest -->
- **Skull macro.** A button for your action bar: it targets the monster you picked for the zone and puts a skull on it. <!-- game: Skull macro | One press targets the chosen monster and puts a skull on it. | INV_Misc_Bone_HumanSkull_01 | set:skullMacro -->
- **Item sheet.** Everything the addon knows about an item, where it comes from, your note and your lists. A key opens it on the hovered item, or type /wfo item followed by its name.
- **Ranking of all players.** Dungeon speed and PvP rank, among everyone who has the addon, even without a guild.
- **Auction house.** Three new views: Portfolio, Trends and Deal of the day, which tells you what to craft with your gold.
- **Disenchanting.** WoW Forever's chances on every item, and the addon learns from your results.
- **Full set.** The pieces that work best together, with your stat minimums.
- **Set-aside items.** An item, a boss or a dungeon you do not want: it is no longer suggested.
- **Bank sorted like the bag.** The same sections, all tabs together.
- **Fishing pools on the map.** The known spots, and the ones where you fish one. Turn it on in Settings. <!-- option: fishPools -->
- **Battlegrounds.** The time you have left to accept your place.
- **Finishing blow.** Its icon appears when it would be enough to finish your target. Turn it on in Settings. <!-- option: executeKill -->

### Improvements
- **My characters.** One card per character, with its next thing to do.
- **Talents.** The next point of your plan, and the talents of a player you inspect.
- **Drain preview.** A skull when your current spells are enough to kill the monster. <!-- option: drainKill -->
- **Clearer tooltips.** A solid background over our windows, prices written like the game's, and the date of the auction house price.
- **Price on every bag slot.** The one that pays the most, merchant or auction house.
- **Monsters to mark.** Every monster of the zone, not only the rares.
- **Item names in your language.** In loot lists and sets.
- **Every page reviewed.** Less empty space, the same numbers everywhere, and nothing suggested that you already have.
- **Best gear up to date.** The guides' lists were re-read on December 23.

### Fixes
- **Dungeons and raids.** An error when opening the page is fixed.
- **Items “… of the Monkey” and the like.** Their real stats everywhere.
- **Trinket gain.** No more “+100%” on every trinket.
- **Sales on the way.** The price is recorded as soon as you list the item.
- **Enchanter's rods.** Their disenchanting is no longer wrongly estimated.

## 3.12.0
### Important
- **After this update, fully exit and restart the game.** A /reload is not enough: the addon has new files.

### New
- **The Pets tab.** 697 beasts in 3D for hunters. Say what you want: an ability, the best beast, a great look, or one near you. <!-- game: The Pets tab | 697 beasts in 3D, and the ones that suit you best. | Ability_Hunter_BeastTaming | pets -->
- **Rare beasts on the map.** Where they spawn, when you last saw them, and an alert when one is near you. Turn it on in Settings.
- **PvP rewards.** Armor by rank, weapons and seals. Pick what you want: the addon adds up the honor and marks to farm, and tells you the rank you need. <!-- game: PvP rewards | The honor, marks and rank you need for what you want. | INV_BannerPVP_02 | pvpshop -->
- **Drain preview.** On a monster's health bar, how low your running spells will bring it. Turn it on in Settings. <!-- game: Drain preview | How low your running spells will bring your target. | Spell_Shadow_LifeDrain02 | set:drainPreview -->
- **Gear set bar.** Raid, PvP, anything you like: one click swaps all your gear. Turn it on in Settings. <!-- game: Gear set bar | One click swaps all your gear. | INV_Chest_Plate06 | set:setBar -->
- **Your sales money.** At the bottom of your bag: what the auction house owes you, and when the mail arrives. <!-- game: Your sales money | At the bottom of your bag: what the auction house owes you, and when. | INV_Letter_15 | set:bagSales -->
- **Marks and currencies in your bag.** Your marks with their cap, your ammo, and your total gold if you sell everything. <!-- game: Marks and currencies in your bag | Your marks, your ammo, and your total if you sell everything. | INV_Misc_Coin_01 | set:bagView -->
- **Pre-raid, raid or PvP.** One choice, kept for each spec: advice, stars and enchants follow it everywhere.
- **Every class and spec.** Look at the BiS list of any spec, one click on its icon.
- **Compare two items.** Side by side, with what each one brings you.
- **Where to sell your gear.** "AH" or "NPC" on every piece to sell in your bag. Turn it on in Settings.
- **Average rank told to the raid.** At the start of a battleground, one message with the average rank of both sides. Turn it on in Settings.

### Improvements
- **Clearer pages.** At the top of each page: where you stand, and what to do now. With Back and Forward, and fewer lines in the menu.
- **PvP tab redone.** Your rank, your battlegrounds and your rewards, each on its own page.
- **Dungeons and raids.** What helps you most comes first, with the state of each instance.
- **Shorter tooltips.** The essentials in one line. Hold Shift for all the details.
- **Threat bar redrawn.** Thinner, with the percentage on your target, and never on players.
- **Darkspear Islands.** The time before each attacked base is captured is back.
- **The star on enchants too.** When yours is the best for your spec and your goal.
- **Character window.** The game's own window now looks like the Gear page.
- **Best gear up to date.** The lists were re-read on December 23, after the game update. Beast Mastery hunters see the most changes.
- **The addon checks itself.** It compares its data with what you see in game. Nothing leaves your PC.
- **Helpers already on.** New players start with fifteen discreet helpers. Your own settings do not change.
- **Target button and end-of-battleground recap removed.** They did not bring enough.

### Fixes
- **Auction house prices.** An item "of the Monkey" no longer shows an old price above the market.
- **Honest gains.** No more inflated percentages on the pieces guides recommend.
- **Scoreboard.** Looking at one side's tab no longer hides the other in the battleground helper.
- **No more items greyed for nothing.** Bags get their colors back when you leave a vendor.
- **Dungeons and raids.** The page shows again when a raid is already done this week.
- **Mounts and trinkets.** The tooltip no longer calls them useless.
- **Set pieces to craft.** One click opens their recipe.

## 3.11.0
### Important
- **After this update, fully exit and restart the game.** A /reload is not enough: the addon has new files.

### New
- **A brand new window.** Eight tabs on top, the pages of each subject on the left, and your character on the home page. Resize it with the mouse. <!-- game: A brand new window | Eight tabs on top, pages on the left, your character on the home page. | logo | home -->
- **Bags sorted by use.** All your bags in one window: gear, consumables, quests, crafting, PvP. Create your own sections, and put on a whole outfit in one click. <!-- game: Bags sorted by use | All your bags in one window, with your own sections. | INV_Misc_Bag_10 | set:bagView -->
- **Battleground helper.** The time before each base is captured, the average rank of both sides, and team details when you hover. <!-- game: Battleground helper | The time before each capture, and the average rank of both sides. | INV_BannerPVP_02 | set:bgHelper -->
- **Your battlegrounds on record.** Wins, honor, length and queue time of every match, and what pays the most this week. <!-- game: Your battlegrounds on record | Wins, honor, length and queue time of every match. | INV_BannerPVP_01 | set:bgStats -->
- **The original achievements.** Find them in your character window, with statistics and on-screen tracking. <!-- game: The original achievements | In your character window, with statistics. | INV_Misc_Trophy_Gold -->
- **Dungeon maps.** Bosses where they stand, and your own position. Click a boss to see its loot. <!-- game: Dungeon maps | Bosses where they stand, their loot in one click. | INV_Misc_Map_01 -->
- **Pick your modules.** PvP, auction house, guild, quests, achievements, Legacy and pets: untick what you don't use and the addon gets lighter.
- **Best gear: raid and PvP.** Choose your list: pre-raid, with raid loot, or PvP.
- **Legacy guide.** The points you can still earn, and how to get them.
- **Threat bar.** A bar under the monster shows whether you are about to pull it. Turn it on in Settings, under Combat.
- **Gear Score.** The number everyone knows, on you and on others. Turn it on in Settings.
- **Dungeon speed.** Guild records for each dungeon, with your rank.
- **Boss spells.** What each boss casts, on its page.

### Improvements
- **Best gear up to date.** Every list was re-read on December 22, and every spec now has its raid list.
- **Complete attunements.** The Scarlet Key, the Tome of Dalaran, the Brooch and the whole Ahn'Qiraj scepter chain.
- **Better item search.** Filter by stat and by resistance.
- **Shorter settings.** Sorted by subject, with the essentials first.
- **Far fewer messages.** Nothing pops up on its own anymore, except what you turned on.
- **Lighter while you play.** Less work in combat, in bags and in battlegrounds.
- **Quest suggestions removed.** The ones that were paused will not come back. The objectives of your own quests stay on the map.

### Fixes
- **"Missing buff" is right.** An active buff is no longer reported missing in combat or in battlegrounds.
- **"BiS" only for those who can wear it.** The tooltip no longer suggests a weapon to a class that can't use it.
- **The price of the plan, not the item.** The tooltip of a plan or pattern now shows its own price.
- **The right side of Stratholme.** The dungeon window no longer mixes up the living and undead sides.
- **Transports on time.** The time before departure no longer drifts.
- **Item sharing repaired.** Shift-click also sends items the game has not loaded yet.

## 3.10.3
### New
- **Gain on loot rolls.** Above the roll window: what the item brings you, and who else in your group it helps. Comes with "Star and arrow on rolls", in Settings. <!-- game: Gain on loot rolls | What the item brings you, and who else in your group it helps. | INV_Misc_Dice_01 | set:rollWho -->

### Improvements
- **Bosses in dungeon order.** The dungeon window lists them in the order you meet them.
- **Group loot can be hidden.** In Settings, the dungeon window can show only your own loot.
- **Quieter reminders.** Buff and pet icons only show in instances or in combat, and your action bar buttons no longer glow.
- **Best gear up to date.** Guide lists re-read as of December 15.
- **Guild games removed.** They are no longer part of the addon.

### Fixes
- **Stratholme undead side recognized.** Through the service entrance, the dungeon window shows the right part.
- **"Skipped" only when it's true.** Where bosses can be done in any order, like Stratholme, no boss is wrongly marked skipped anymore.
- **Accurate guild crafters.** A member is no longer shown as a crafter of a profession they don't have.
- **Complete minimap bar.** It also tidies the buttons it used to miss.
- **Bag clicks no longer blocked at vendors.** Opening a dungeon from the world map leaves the map open: close it with Escape.

## 3.10.2
### Important
- **Quest helpers paused.** Quests on the map, in NPC tooltips and the arrow's quest tour are turned off for everyone while we make them reliable: they sometimes suggested useless or wrong quests. Your settings are kept for their return.

### Fixes
- **No more "action blocked" when opening the guild.** During a fight, a boss or a battleground, the Guild page no longer triggers an error.
- **Smoother auction house.** No more short freeze when clicking "AH" when you have many saved prices.

## 3.10.1
### New
- **Price chart.** An item's lowest price over 30 days, and hour by hour today. Turn it on in Settings, then use "Prices over 30 days" in the auction house tab. <!-- game: Price chart | An item's price over 30 days and hour by hour, to turn on in Settings. | INV_Misc_Note_01 | set:ahChart -->
- **Full scan reused.** When another auction addon reads the whole auction house, FORGEVER takes its fresh prices: no need to read again. Turn it on in Settings. <!-- game: Full scan reused | Prices read by another auction addon, to turn on in Settings. | INV_Misc_Coin_01 | set:ahFullScan -->

## 3.10.0
### Important
- **After this update, fully exit and restart the game.** A /reload is not enough: the addon has new files.

### New
- **Talents for every class.** Plan the talents of any class, point by point, and see the order of the points under the trees. <!-- game: Talents for every class | Plan the talents of any class, point by point. | Ability_Marksmanship | talents -->
- **Level a profession for less.** The cheapest way to the next rank: craft or buy, with what your other characters already have. <!-- game: Level a profession for less | The cheapest way, craft or buy. | Trade_BlackSmithing | profs -->
- **Quest tour.** The quests of your zone in the best order, on foot over the real terrain, with what each one gives. <!-- game: Quest tour | The quests of your zone in the best order, and what each one gives. | INV_Misc_Map_01 | set:questTour -->
- **Full shopping list.** The intermediate reagents, who can craft them and where to find the rest: herbs, veins, vendors or monsters. <!-- game: Full shopping list | The intermediates, who crafts them and where to find the rest. | INV_Misc_Bag_10 | profs -->
- **Raid night.** Set up the raid, the reservations and the spots in a few clicks. <!-- game: Raid night | The raid, the reservations and the spots in a few clicks. | INV_Misc_Note_06 | g:events -->
- **Auction house.** One click buys an upgrade or an item from your wish list. <!-- game: Auction house | One click to buy an upgrade or a wish. | INV_Misc_Coin_02 | ah -->
- **Guild games.** Tables for several players, open to everyone, with their history.
- **Vendor favor.** Your goal, the price by quantity and the recipes that lead there.
- **Herb and vein map.** What your skill already lets you gather, and where.
- **3D guild preview.** Your guildmates in 3D, even those without the addon.
- **Settings profiles.** One profile per character, to send to a friend.
- **Dungeon window.** The gap to your record live, and your loot rolls right next to it.
- **Pets.** The beast to tame targeted in one click, your stable and your abilities remembered.
- **Attunements.** A marker at the start and at the turn-in of each step.
- **Gear sets.** A name, an icon and the source of each piece.

### Improvements
- **Everything is opt-in.** For a new player, every feature starts off: turn on the ones you need in Settings, or all of them in one click. If you already had the addon, your choices stay.
- **Your settings carried over.** Coming from another all-in-one addon? Your settings, your characters and your lists are carried over at your first login.
- **Quest rewards.** An arrow on every upgrade, in the quest log too.
- **Info bar.** Your hearthstone and the game windows in one click, and info you arrange by dragging.
- **Search.** It also finds books, pets, talents, trainers, flights and class quests.
- **Tooltips.** Where an item comes from, even without its score.
- **Newer version.** One seen on a player of your group or raid is announced too.
- **Best gear.** The guide lists were read again on December 13.

### Fixes
- **Actions blocked by the game.** No option writes into the game windows anymore: right-click in the bags is no longer blocked.
- **Attunement keys.** A key used up or destroyed keeps the attunement earned.
- **Professions.** Faded potions, trainer thresholds and reagents fixed.
- **Characters.** Your experience and rest are kept properly at logout.
- **Guild games.** A logout in the middle of a game frees the table.

## 3.9.10
### Important
- **After this update, fully exit and restart the game.** A /reload is not enough: the addon has new files.

### New
- **An arrow to your quest.** It shows the direction, the distance and the time left, and goes through flights and boats when that is faster. <!-- game: An arrow to your quest | Direction, distance and time, flights and boats included. | INV_Misc_Map_01 | set:arrow -->
- **New dungeon window.** One portrait per boss, ticked once defeated, your time, your gold, and what can still drop for you and your group. Rare bosses have their star. <!-- game: New dungeon window | Boss portraits, your time, your gold and the loot for you and your group. | INV_Misc_Key_10 | set:dungeonWindow -->
- **Guild PvP ranking.** A podium, the race to rank 14 and trophies up for grabs again every week. <!-- game: Guild PvP ranking | A podium, the race to rank 14 and weekly trophies. | INV_BannerPVP_01 | g:pvp -->
- **Farm counter.** A button on your action bar turns it on and off: see the gold you earned and your gold per hour. <!-- game: Farm counter | Your gold and your gold per hour, from a button on your action bar. | INV_Misc_Coin_02 | set:farm -->
- **Feed your pet.** When it gets hungry, a small card offers a meal from your bags. One click and it eats. <!-- game: Feed your pet | Hungry? A small card, one click, and it eats. | Ability_Hunter_BeastTraining | set:petAlert -->
- **The new raids.** The bosses and loot of Hyjal Summit and the Barrow Deeps, with your upgrades. <!-- game: The new raids | Hyjal Summit and the Barrow Deeps: their bosses and their loot. | INV_Misc_Head_Dragon_01 | instances -->
- **New PvP page.** Your rank, what each rank unlocks, your best PvP pieces and the call to arms battleground.
- **Quest items.** A monster's tooltip tells you what it drops for your quests, and how often. On site, a button offers you the item to use.
- **Mark an item.** To sell or to keep: you decide, the addon remembers.

### Improvements
- **Next stop in flight.** The next flight master where you can get off, how long until you are there, and the button right next to it. Flight times are also more accurate.
- **Shorter tooltips.** They no longer repeat what the game already says.
- **Bosses already down.** If you join a dungeon on the way, your group tells you which bosses are defeated.
- **Best gear.** The guides' lists were read again after the raids opened.
- **Guild menu.** Events, availability and attunements are now together under "Raids".
- **Small windows.** Flight, boat, dungeon and farm now look like the game's own tooltips.
- **Auction house.** Reading the prices no longer slows the game down.
- **Smoother login in a dungeon.** The dungeon window waits for the addon to finish getting ready, with no stutter.
- **Lighter addon.** The fonts are half the size, for a faster download.

### Fixes
- **Two-handed weapons.** The upgrades announced to a group member wearing one were too high.
- **Transmogrification.** Two versions of the same piece no longer count twice.
- **Neutral auction houses.** Their 15% cut is counted, and their prices no longer mix with yours.
- **Guild prices.** They start coming in again after a disconnection.
- **Enchanting recipes.** The ✓ mark shows again when your reputation is already high enough.
- **Blocked game actions.** The addon's questions have their own window: "Cancel" on logout and other game buttons are no longer blocked after them.
- **Error reports.** Other addons' errors are no longer sent as ours.
- **Transmutes.** The cooldown only shows if you know how to make arcanite.

## 3.9.9
### New
- **Buy all.** In "Good deals", one button takes everything cheaper than the vendor price, one after the other, never above it. Click again for each purchase: the game asks for it. <!-- game: Buy all | One single button for everything cheaper than the vendor price. | INV_Misc_Coin_02 | ah -->
- **Craft and resell.** Your characters' recipes that make a profit, once the reagents, the auction cut and the deposit are paid. One click adds the reagents to your shopping list. <!-- game: Craft and resell | Your profitable recipes, with reagents, cut and deposit counted. | Trade_BlackSmithing | ah -->
- **My purchases.** Everything you buy at the auction house, day by day, and how much you spent. <!-- game: My purchases | What you bought at the auction house, and how much you spent. | INV_Misc_Bag_10 | ah -->
- **Auction house filters.** Search by level, item level and price, and set a maximum price for each item in your lists. <!-- game: Auction house filters | Level, item level, price, and a maximum price in your lists. | INV_Misc_Spyglass_03 | ah -->
- **Guild chat.** Read and write to your guild from its home page. Officers also have their own channel there. <!-- game: Guild chat | Read and write to your guild from its home page. | INV_Letter_15 | guild -->

### Improvements
- **A quiet chat.** The addon no longer writes in your chat on its own: its messages show on screen for a moment. <!-- game: A quiet chat | The addon's messages show on screen for a moment, no longer in your chat. | INV_Misc_Note_05 -->
- **Flight window.** Where you are going, the time left in large digits, and the button to get off at the next stop, in one single window.
- **Prices shared with the guild.** When a member reads the prices, the whole reading reaches the others, not just a part of it.

### Fixes
- **Auction house tab.** It no longer hides under another addon's tabs, and only one tab is lit at a time.
- **Shopping list.** Reagents that are for sale are no longer shown as "not for sale".
- **Prices of looted items.** An item "of the Monkey" or "of the Tiger" no longer shows the price of another version, sometimes far more expensive.
- **Upgrades for sale.** The page no longer stays empty when your filters hide everything.
- **Boss loot.** The list no longer jumps when you scroll it.

## 3.9.8
### Important
- **After this update, fully exit and restart the game.** A /reload is not enough: the addon has new files.

### New
- **Professions, rebuilt.** Every recipe shows what it does, its reagents, where to get it and who can make it in your guild. Search "agility" and every recipe that gives some shows up. <!-- game: Professions, rebuilt | Every recipe: its effect, its reagents, where to get it and who can make it. | Trade_BlackSmithing | profs -->
- **Auction house, rebuilt.** In the FORGEVER tab, sell your bags at the right price, buy, follow your auctions and keep your shopping lists. <!-- game: Auction house, rebuilt | Sell at the right price, buy, and see the good deals of the moment. | INV_Misc_Coin_02 | ah -->
- **Good deals.** Click "Read prices": items listed below the vendor price, or well below their usual price, show up with your profit.
- **Shopping list.** Add several crafts: reagents add up, and a small on-screen tracker shows what you still need.
- **Dungeon quests.** Each dungeon's page lists the quests to pick up before you go, where the quest giver is and what you get, with a map marker. <!-- game: Dungeon quests | The quests to pick up before you enter, the quest giver and a map marker. | INV_Misc_Note_01 | instances -->
- **Raids this week.** Raids already done and raids still open, for each of your characters. The guild also sees who is still free. <!-- game: Raids this week | What is done and what is still open, for all your characters. | INV_Misc_Key_10 | saves -->
- **One gear set per spec.** Save your outfit for each spec and put it back on in one click; the addon offers it when you change spec.
- **Game helpers.** Faster looting, grey items sold, repairs, restocking, buff reminders, info bar, chat you can copy… Keep the ones you like in Settings. <!-- game: Game helpers | Faster looting, selling, repairs, buff reminders, info bar: you choose. | INV_Misc_EngGizmos_30 | settings:perso -->
- **A fuller world map.** Dungeon entrances, flight masters, boats and zeppelins with their next departure, and the length of each flight.
- **One search for everything.** Type a word at the top of the window: a page, a boss, an item, a recipe, a quest or a member. <!-- game: One search for everything | Page, boss, item, recipe, quest or member: find it all at the top of the window. | INV_Misc_Spyglass_02 -->
- **Who is this item for?** The tooltip lists the classes and specs that rank the item in their five best before raids.

### Improvements
- **Simpler menu.** One single row of buttons under the banner, on both sides, and a larger window.
- **Settings in one place.** Everything on one page, sorted by topic, with a search.
- **The showcase is now "Preview".** All online guildmates fit on a single page, with you first. Everyone holds their own weapons, pets are larger, behind their master, and nothing is cut off anymore.
- **Transmogrification.** Grey, white and green sets are there too, with a search and a quality filter.
- **Drop chance.** The dungeon window and tooltips show how likely an item is to drop.
- **Dungeon timer.** Duration, experience, gold and your best time.
- **Recommended talents.** The build that guides agree on, for every spec.
- **See-through window while moving.** It fades when you walk so you can see where you are going.
- **Faster.** Pages show twice as fast and nothing is recalculated in combat.

### Fixes
- **Weapons in 3D.** Other members no longer appear with yours.
- **Weapon advice.** Each spec only sees weapons that fit its style: shield, two-handed or dual wield.
- **Auction house prices.** The tooltip shows the most recent price, with its age, next to what the vendor pays. An interrupted reading no longer loses the prices you already had.
- **False upgrade messages.** Taking off an item or leveling up no longer shows "Upgrade looted".

## 3.9.7
### Improvements
- **Members to update.** A small warning sign next to the name replaces the version number; hover to see their version.

### Fixes
- **Player, pet and target frames.** They show the game's own picture again: 3D portraits are removed.
- **What's new window.** Its texts show as soon as it opens.

## 3.9.5
### Important
- **After this update, fully exit and restart the game.** A /reload is not enough: the addon moves to a new folder.

### New
- **New name: FORGEVER.** New name, new logo and new folder. Nothing to do: your settings and data come along on their own, and `/wfo` still works. <!-- game: New name: FORGEVER | New logo, new folder, and your settings come along on their own. | logo -->
- **What's new window.** After each update, the essentials at a glance, in your language. Read it again with `/wfo notes` or by clicking the version number.
- **Everything can be turned off.** "My character" and "Guild" switch off in Settings › Modules, like the auction house tab, spec messages and everything shared with the guild.
- **Guild map.** Guildmates online on a single world map, zones included, in their class color; in a dungeon, at its entrance. Hover: where they are; click: their profile. <!-- game: Guild map | Guildmates online on the world map, in their class color. | INV_Misc_Map_01 | g:map -->
- **Items received on screen.** Each item you receive shows briefly next to your character, with its sell price. Can be turned off in Settings. <!-- game: Items received on screen | Each item you receive shows briefly, with its sell price. | INV_Misc_Bag_10 | set:lootToast -->
- **3D showcase.** Online members side by side, in 3D, in their outfit, with hunter and warlock pets. <!-- game: 3D showcase | Online members side by side, in 3D, in their gear. | INV_Misc_Statue_02 | g:showcase -->
- **Try sets on other races.** The Transmogrification page shows sets on all 8 races, and on the other sex when a player of that race is near you.
- **Shared auction house prices.** One member reads the prices, the whole guild gets them for 7 days: upgrades for sale, reagent costs and tooltips use the latest price. <!-- game: Shared AH prices | One member reads the prices, the whole guild gets them for 7 days. | INV_Misc_Coin_01 | ah -->
- **Your bank, anywhere.** The Bags and bank page opens on your bank, and each of your characters' banks can be viewed from anywhere. It stays on your computer and is never shared. <!-- game: Your bank, anywhere | Every one of your characters' banks, viewable from anywhere. | INV_Misc_Bag_08 | bags -->

### Improvements
- **Cooldowns as a table.** One crafter per row, one column per cooldown: "Ready" in green, soon ready in gold, and the next one at the top of the page. <!-- game: Cooldowns as a table | One crafter per row, one column per cooldown: who's ready stands out. | INV_Misc_PocketWatch_01 | chars -->
- **Larger window.** More room in the addon window; it shrinks on its own on a small screen.
- **Shorter tooltips.** Rounded prices, crafting on two lines, and no selling advice on bound items.
- **Clearer character sheet.** Next to each piece, its enchant: green when it is the best, gold when something better exists, red when one is missing, with the recipe to get on hover.
- **Bank sorted by type.** Equipment, consumables, reagents…: all your tabs together, each item once with its total. "As in game" keeps the tab view. <!-- game: Bank sorted by type | Equipment, consumables, reagents… each item just once. | INV_Misc_Bag_08 | bags -->
- **Clearer menu.** "My character" goes from 19 to 13 entries: related pages are grouped as tabs, the Pet page is gone, and rows are larger.
- **BiS per slot.** The 5 best items in each slot for your spec, with your worn piece and its rank.
- **Illustrated dungeons and raids.** Large cards with the dungeon's loading screen, your quests and your level.
- **Member list.** One single list, the FORGEVER logo next to members who have the addon, and simpler sorting.
- **Guild bank.** Two tabs: "Contents" and "History" (deposits and withdrawals).
- **Guild header.** Your guild's name and tabard at the top of the window.
- **"Cooldown" badge.** The guild menu counts the cooldowns that are ready.
- **Dungeon window.** It can stop opening when you enter: a setting, or Shift + click on its close button.
- **Item tooltips.** They show when you hover the item icon, no longer the whole row.
- **Complete English interface.** No French text left when your game is in English.

### Fixes
- **Cut-off specs.** Long specs ("Beast Maste…") now reach other members in full.
- **Cooldowns on the right character.** A character no longer shows the cooldowns of another character with the same first name.
- **Transmutes grouped.** Alchemy recipes that share the transmute cooldown no longer add columns to the cooldowns.
- **Empty guild bank.** A member still on an old version can no longer empty the bank for the whole guild.
- **Drop-down menus.** They close when you click elsewhere or press Escape.

## 3.9.4
### Important
- **After this update, fully exit and restart the game.** A /reload is not enough: the addon's file list changed.

### New
- **One single addon.** "My character", "Guild" and English are now one folder; what you use becomes a setting.
- **Automatic language.** The interface follows your game language; Settings › Language lets you pick Français or English.
- **Transmogrification page.** Try on in 3D the sets your faction can get on Forever, with how to obtain each piece.
- **The addon checks it talks to the game correctly.** At each login it checks the game functions it uses; `/wfo check` shows the result.

### Improvements
- **Reads the Forever client.** Pet, stable, professions, recipes, guild, vendor prices and loot roll advice now read the Forever client: no more empty pages.
- **Item rankings.** At the top of each slot, the item chosen by the most trusted sources, for all 28 specs.
- **Expertise.** It finally counts for melee and tank specs.
- **Enchants.** Only those that exist on WoW Forever, each with the right recipe.
- **PvP.** Your real rank and rank points.
- **Raid availability.** 6 slots of 3 hours a day, with the member list under the grid.
- **Guild › Professions.** Enchants sorted by slot.
- **Guild overview.** A member and their alts count once.
- **Settings per part.** The guild and "My character" each have their own settings.
- **Long names.** No longer cut short in lists.

### Fixes
- **Ring and trinket tooltips.** They show again.
- **Your own piece.** No longer shown twice on hover.
- **NPC tooltip.** No more errors in combat.
- **Pages in error.** No more "This page could not be displayed" on first opening.
- **Guild bank.** Its contents are no longer wiped ("0/98 slots").
- **Shaper's Terrace.** Its quest rewards are for both factions.

## 3.9.3
### Important
- **After this update, fully exit and restart the game.** A /reload is not enough: files were added.

### New
- **Dungeon window.** When you enter a dungeon or raid, its bosses and the loot that upgrades you, with your gain.
- **Boss alert.** A banner and a sound when a boss can drop an upgrade for you.
- **Rankings by slot.** The best items in the game for your spec, with your own piece and its rank.
- **Talents in two views.** "My talents" and "Recommended talents", with the points you have left to spend.
- **Your spec at the top of the window.** One click to change it; "Automatic" follows your talents.
- **English interface.** A module to tick in the addon list.
- **Two minimap buttons.** One for your character, one for your guild.

### Improvements
- **The same guild for everyone.** Everyone sees the same members and professions, even right after installing.
- **Automatic role.** It follows your main spec.
- **Each character has its own data.** Known by first and last name, with its own spec and talents.
- **Guild bank.** Grid or list, day-by-day history and a summary per member.
- **Guild recipes.** Each enchant's effect and the cost of its reagents.
- **Healer rankings.** Reliable for healers, shamans, Balance druids and Shadow priests too.
- **Mana regeneration.** Finally counted on items and enchants.
- **Auction house.** No more automatic scans: only when you ask.
- **Lighter.** Less memory and a faster login.
- **New logo.** Round, on the minimap and in the addon list.

### Fixes
- **Blizzard rules.** The addon no longer marks mobs or opens a profession window by itself.
- **Forever raids.** Opening on December 10 at 0:01, Paris time.
- **PvP pieces.** Those of the other faction are no longer suggested.
- **Addon messages.** No more "table: …" instead of the text.

## 3.9.2
### Important
- **After this update, fully exit and restart the game.** A /reload is not enough: two files were added.

### New
- **Availability calendar.** One grid per week with the real dates, over four weeks.
- **Shared guild bank.** Each time a member opens it, the contents update for the whole guild.

### Improvements
- **Cooldowns.** Grouped by character, with the date each one is ready.
- **Main character.** Picked on its own: the first to reach max level.
- **Members.** The logged-in character on top, their other characters right below.
- **Lists.** Expanding a row no longer takes you back to the top.
- **Item ranks.** Pieces of each spec's best sets are ranked correctly.

### Fixes
- **Cooldowns.** No more "in 49 days" after restarting your computer.
- **"Action blocked".** The message no longer shows for other addons' actions.
- **NPC tooltip.** No more errors in combat.
- **Off-spec.** No more "OS: ?".

## 3.9.1
### Important
- **After this update, fully exit and restart the game.** Then check in the addon list that all three folders are ticked.

### New
- **My character and Guild.** Two parts to choose at first launch, each with its own menu.
- **Guild space.** Overview, members, professions, classes, attunements, raids, guild bank and your profile.
- **Guild effort.** Officers post goals, everyone logs their share.
- **Dungeons and raids.** One card per instance, with its bosses, loot and quests.
- **Armory-style gear.** Your character in full, with pieces and enchants around them.
- **Polar theme.** New default theme, grouped menu, pages you can hide.

### Improvements
- **Talents.** On hover, what each talent does; recommended builds drawn in the trees.
- **Auction house.** Two views, Buy and Sell, with profits after the cut.
- **PvP.** Your rank, the next one and its rewards.
- **Enchants.** Your current one, the best and an easier option, with who can make it.
- **Crafting tooltip.** The cost, and the profit or loss at the auction house.
- **Private bank.** Only the guild bank is shared; your bags and bank stay yours.

### Fixes
- **Your character.** No longer listed twice in the guild.
- **PvP rank.** No longer shown too low.

## 3.9.0
### New
- **Talent trees.** Drawn like in the game, with prerequisite arrows.
- **PvP page.** Your rank, title, currencies and the rewards of each rank.
- **Cooldowns.** Transmutes, mooncloth and salt shaker, for you and your guild.

### Improvements
- **Upgrades by slot.** Pick the slot you want to look at.
- **Dressing room.** Ctrl + click tries an item on your character.
- **Professions.** Your specialization, and out-of-reach recipes with the reason.
- **More compact tooltip.** Your spec's rank and the crafting cost.
- **Hit.** Worked out from your gear, talents and effects.

### Fixes
- **Profession trainers.** The right level taught.
- **Window size.** It no longer goes off screen.

## 3.8.0
### New
- **Rare mobs.** Forever's rares with their zone and loot.
- **Item rank.** The tooltip shows the item's rank for your spec, and the best in its slot.

### Improvements
- **Fewer error warnings.** The addon's errors are caught; `/wfo erreurs` lists them.
- **Talents.** Tabs carry the specialization names.
- **License.** The addon is now under the GNU GPL version 3.
