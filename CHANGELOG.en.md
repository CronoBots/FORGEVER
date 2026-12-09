# FORGEVER (formerly Forever Optimizer) — changelog (English)

Since 3.9.5, every version has the same notes in English and in French (CHANGELOG.md). On CurseForge, each version shows the English notes first, then the French ones, like the project page.

## 3.9.5
### Important
- **After this update, fully exit and restart the game.** A /reload is not enough: the addon moves to a new folder.

### New
- **New name: FORGEVER.** New name, new logo and new folder. Nothing to do: your settings and data come along on their own, and `/wfo` still works. <!-- game: New name: FORGEVER | New logo, new folder, and your settings come along on their own. | logo -->
- **What's new window.** After each update, the essentials at a glance, in your language. Read it again with `/wfo notes` or by clicking the version number.
- **Everything can be turned off.** "My character" and "Guild" switch off in Settings › Modules, like the auction house tab, spec messages and everything shared with the guild.
- **Guild map.** Guildmates online on a single world map, zones included, in their class color; in a dungeon, at its entrance. Hover: where they are; click: their profile. <!-- game: Guild map | Guildmates online on the world map, in their class color. | INV_Misc_Map_01 -->
- **Items received on screen.** Each item you receive shows briefly next to your character, with its sell price. Can be turned off in Settings. <!-- game: Items received on screen | Each item you receive shows briefly, with its sell price. | INV_Misc_Bag_10 -->
- **3D portraits.** Your face, your pet's and your target's in animated 3D on their frames. Each can be turned off in Settings. <!-- game: 3D portraits | You, your pet and your target in animated 3D on your frames. | INV_Misc_Head_Orc_01 -->
- **3D showcase.** Online members side by side, in 3D, in their outfit, with hunter and warlock pets. <!-- game: 3D showcase | Online members side by side, in 3D, in their gear. | INV_Misc_Statue_02 -->
- **Try sets on other races.** The Transmogrification page shows sets on all 8 races, and on the other sex when a player of that race is near you.
- **Shared auction house prices.** One member reads the prices, the whole guild gets them for 7 days: upgrades for sale, reagent costs and tooltips use the latest price. <!-- game: Shared AH prices | One member reads the prices, the whole guild gets them for 7 days. | INV_Misc_Coin_01 -->
- **Your bank, anywhere.** Each of your characters' banks can be viewed from anywhere, with its history. It stays on your computer and is never shared. <!-- game: Your bank, anywhere | Every one of your characters' banks, viewable from anywhere. | INV_Misc_Bag_08 -->

### Improvements
- **Cooldowns as a table.** One crafter per row, one column per cooldown: "Ready" in green, soon ready in gold, and the next one at the top of the page. <!-- game: Cooldowns as a table | One crafter per row, one column per cooldown: who's ready stands out. | INV_Misc_PocketWatch_01 -->
- **Larger window.** More room in the addon window; it shrinks on its own on a small screen.
- **Shorter tooltips.** Rounded prices, crafting on two lines, and no selling advice on bound items.
- **Clearer character sheet.** A green arrow when something better exists, and your enchants next to each piece, like in the addon.
- **Bank sorted by type.** Equipment, consumables, reagents…: all your tabs together, each item once with its total. "As in game" keeps the tab view. <!-- game: Bank sorted by type | Equipment, consumables, reagents… each item just once. | INV_Misc_Bag_08 -->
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
