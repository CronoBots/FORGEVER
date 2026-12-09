# Forever Optimizer — changelog (English)

The French changelog (CHANGELOG.md) has the full details. Each version published on CurseForge shows these English notes first, then the French ones.

## 3.9.5
- **Complete English interface.** Sentences followed by "…" (or a typographic apostrophe) stayed in French; they are now translated, like "For classes that use little mana (hunter, enhancement shaman…)". Dates read "on 09/12 at 23:27" instead of "le 09/12 à 23:27", and the last few forgotten sentences are translated. Checked for all 9 classes, every page and every tooltip: no French text left in English.
- **English changelog.** CurseForge release notes now come in English first, then French.
- **Transmogrification: try sets on another race, and on the other sex.** A row of icons above the character: the 8 races, then "Other sex". Click a race to see your character in that race wearing the set, in the game's own dressing room scene, like the shop's race change preview; the background follows the race. "Other sex": the game cannot change your character's sex, skin or hair (checked in game with /wfo check), so the addon uses a real player of that race and the other sex near you (your target, your party or raid, a player whose name is shown) and tries the set on them. If nobody is around, it tells you.
- **Guild: 3D showcase.** Online members with the addon, side by side in 3D. Near you (party, target, name shown): their real character. Otherwise a preview marked "Approximate": your figure in their race with their gear, or a nearby player of their race and sex with their gear; failing that, their portrait. It updates when a member comes near you. Click: their sheet.
- **/wfo check** also lists the race and sex functions the game offers for 3D previews.

## 3.9.4
- **Important: after this update, fully exit and restart the game (a /reload is not enough: the addon's file list changed).**
- **One single addon, automatic language.** "My character", "Guild" and the English module are no longer separate folders. The interface follows your game language: French on a French client, English on any other. Settings › Language lets you pick Français or English whatever your game language. The old WowForeverOptimizer_Perso, _Guilde and _English folders are disabled automatically and can be deleted.
- **The addon now reads the Forever client, not the old Classic one**: pet (happiness, loyalty, training points, diet), stable, professions and recipes (with cooldowns), guild roster and members' professions, vendor prices, loot roll advice, PvP rank and rank points. **/wfo check** shows whether every game function and event the addon uses exists in your client.
- **New "Transmogrification" page**: try item sets in 3D, only those your faction can get on Forever today, with how to obtain each piece and Forever's same-armor-type rule checked on what you wear.
- **Item rankings**: the top item of each slot is the one chosen by most of 5 trusted sources (WoWSims Forever, Icy Veins, Wowhead, Method, Overgear) for all 28 specs; expertise now counts for melee and tank specs; only enchants that exist on WoW Forever are suggested.
- **Guild**: raid availability in 6 slots of 3 hours with the member list under the grid; guild bank contents no longer wiped ("0/98 slots"); members counted once with their alts; settings split between the guild and your character.
- **Fixes**: ring and trinket tooltips show again; NPC tooltip errors in combat are gone; Shaper's Terrace quest rewards are available to both factions (Beastslayer's Trident back to 2nd place for Beast Mastery hunters).
