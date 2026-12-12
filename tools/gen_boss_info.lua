-- Boss et quêtes des donjons, ce que nos autres données ne disent pas → FORGEVER/BossInfoData.lua
--
-- Source : addon OneForAll - Forever (GPL-3.0-or-later) :
--   Data/BossInfo.lua (type de créature, boss qu'on appelle soi-même : Wowhead Forever et Classic),
--   DungeonData.lua (FLT.BOSS_LEVELS : niveaux, QuestieDB Forever, foreverchanges.pro, CMaNGOS),
--   Data/Dungeons/*.lua (boss d'un seul camp, facultatifs, leur description ; quêtes de métier, objets reçus en plus,
--   objet qui commence la quête, quêtes pas encore dans Forever),
--   Data/QuestMissable.lua (quêtes qui se ferment quand une autre est faite : QuestieDB Forever).
-- Les descriptions et notes sont traduites ici (TR) ; leur texte anglais est celui de OneForAll.
--
-- Usage, depuis la racine du dépôt : lua tools/gen_boss_info.lua <OneForAll>
local OFA = assert(arg[1], "usage : lua tools/gen_boss_info.lua <OneForAll>")

local FLT = { DUNGEON_REGISTRY = {} }
assert(loadfile(OFA .. "/Data/BossInfo.lua"))("OneForAll", FLT)
assert(loadfile(OFA .. "/Data/QuestMissable.lua"))("OneForAll", FLT)
local names = {}
for f in io.popen('ls "' .. OFA .. '/Data/Dungeons"'):lines() do
  if f:match("%.lua$") then names[#names + 1] = f end
end
table.sort(names)
for _, f in ipairs(names) do assert(loadfile(OFA .. "/Data/Dungeons/" .. f))("OneForAll", FLT) end
-- Niveaux : le tableau seul, pris dans DungeonData.lua (le reste du fichier demande l'interface)
do
  local h = assert(io.open(OFA .. "/DungeonData.lua", "rb"))
  local src = h:read("*a"); h:close()
  local block = assert(src:match("\nFLT%.BOSS_LEVELS = (%b{})"), "FLT.BOSS_LEVELS introuvable")
  FLT.BOSS_LEVELS = assert(load("return " .. block))()
end

-- Français des textes de OneForAll (anglais → français)
local TR = {
  ["Fights you on the temple stairs after the prisoner event."] = "T'attaque sur les marches du temple, après la libération des prisonniers.",
  ["Grand Crusader Dathrohan turns into the dreadlord Balnazzar during the fight."] = "Le grand croisé Dathrohan se change en seigneur de l'effroi Balnazzar pendant le combat.",
  ["His hand is needed for Crime and Punishment."] = "Sa main sert à la quête « Crime et Châtiments ».",
  ["His head is needed for The Fury Runs Deep."] = "Sa tête sert à la quête « Fureur dans les Profondeurs ».",
  ["Leader of the Seven; the Chest of The Seven opens after the fight."] = "Chef des Sept : leur coffre s'ouvre après le combat.",
  ["Mana elemental needed for the quest Power Overwhelming."] = "Élémentaire de mana demandé par la quête « Puissance accablante ».",
  ["One of the Lost Dwarves, together with Eric \"The Swift\" and Olaf."] = "Un des nains perdus, avec Eric « le Rapide » et Olaf.",
  ["One of the six troll minibosses on the balconies around the central hall (which balcony changes from run to run)."] = "Un des six trolls des balcons autour de la grande salle (le balcon change d'une fois sur l'autre).",
  ["Optional: his head is wanted for the quest Ribbly Screwspigot (in the Grim Guzzler)."] = "Facultatif : sa tête est demandée par la quête « Ribbly Fermevanne » (dans la taverne).",
  ["Rare spawn; if he is up, you find him in the tunnel branching off after the first boss."] = "Rare : quand il est là, tu le trouves dans le tunnel qui part après le premier boss.",
  ["Rare. Does not always spawn."] = "Rare : il n'est pas toujours là.",
  ["Ring of Law: one of the champions you may face in the arena."] = "Un des champions que tu peux affronter dans l'arène.",
  ["Source of the Grime-Encrusted Ring. Forever loot table not known yet."] = "Donne l'Anneau sali. Son butin dans Forever n'est pas encore connu.",
  ["Summoned at the pool with the Mallet of Zul'Farrak."] = "S'appelle au bassin avec le Marteau de Zul'Farrak.",
  ["Summoned by warlocks with the Dreadsteed quest."] = "Appelé par les démonistes pendant la quête du destrier de l'effroi.",
  ["Summoned in the Great Ossuary for the paladin and shaman class quests."] = "Appelé dans le grand ossuaire pour les quêtes de classe des paladins et des chamans.",
  ["Summoned in the Ring of Law with the Banner of Provocation (Tier 0.5 set quests); the loot is in the Arena Spoils."] = "Appelé dans l'arène avec la bannière de provocation (quêtes de l'ensemble 0.5) ; son butin est dans le coffre de l'arène.",
  ["Summoned in the Rookery when an egg hatches."] = "Apparaît dans la salle des œufs quand un œuf éclot.",
  ["Summoned with a brazier from the Tier 0.5 set quests."] = "Appelé avec un brasero des quêtes de l'ensemble 0.5.",
  ["Summoned with the Brazier of Beckoning (Tier 0.5 set quests)."] = "Appelé avec le brasero d'appel (quêtes de l'ensemble 0.5).",
  ["Summoned with the quest Urok Doomhowl."] = "Appelé pendant la quête « Urok Hurleruine ».",
  ["The chest Mizzle the Crafty hands out after King Gordok falls; the more guards are still alive, the better its loot."] = "Le coffre que donne Mizzle le Rusé après la chute du roi Gordok : plus il reste de gardes en vie, meilleur est le butin.",
  -- objet qui commence une quête : où le trouver
  ["Source: Blackfathom Tide Priestesses (tunnels outside the instance)."] = "Sur les prêtresses des tunnels, avant l'entrée de l'instance.",
  ["Source: Baron Aquanis."] = "Sur le baron Aquanis.",
  ["Source: Edwin VanCleef."] = "Sur Edwin VanCleef.",
  ["Source: The Baron."] = "Sur le Baron.",
  ["Source: undead in Ruins of Lordaeron."] = "Sur les morts-vivants des Ruines de Lordaeron.",
  ["No fixed spot in Ruins of Lordaeron; check the tower tops, the rooms next to The Baron and around Bjork."] = "Pas de place fixe : regarde en haut des tours, dans les salles près du Baron et autour de Bjork.",
  ["Graveyard area of Ruins of Lordaeron (inside the dungeon)."] = "Vers le cimetière, dans le donjon.",
  ["Source: Mutanus the Devourer."] = "Sur Mutanus le Dévoreur.",
}
local missing = {}
local function fr(s)
  if not s or s == "" then return nil end
  local t = TR[s]
  if not t then missing[#missing + 1] = s end
  return t or s
end
-- Métier (nom anglais de OneForAll) → numéro de compétence du jeu
local SKILL = { Alchemy = 171, Blacksmithing = 164, Enchanting = 333, Engineering = 202, Herbalism = 182, Leatherworking = 165,
  Mining = 186, Skinning = 393, Tailoring = 197, Cooking = 185, ["First Aid"] = 129, Fishing = 356 }

-- Boss : niveau|type|drapeaux (A ou H : un seul camp ; o : facultatif ; s : on l'appelle soi-même)
local boss, desc, byName = {}, {}, {}
local function entry(npc) boss[npc] = boss[npc] or { lvl = "", typ = "", flags = "" }; return boss[npc] end
for _, d in pairs(FLT.DUNGEON_REGISTRY) do
  for _, b in ipairs(d.bosses or {}) do
    if b.npcID then
      local e = entry(b.npcID)
      byName[b.name or ""] = b.npcID
      if b.factionOnly == "Horde" then e.flags = e.flags .. "H" elseif b.factionOnly == "Alliance" then e.flags = e.flags .. "A" end
      if b.optional and not e.flags:find("o") then e.flags = e.flags .. "o" end
      if b.description and b.description ~= "" then desc[b.npcID] = { fr(b.description), b.description } end
    end
  end
end
for k, lvl in pairs(FLT.BOSS_LEVELS) do
  local npc = type(k) == "number" and k or byName[k]
  if npc then entry(npc).lvl = lvl end
end
for npc, typ in pairs(FLT.BOSS_TYPES) do entry(npc).typ = typ end
for npc in pairs(FLT.BOSS_SUMMONED or {}) do local e = entry(npc); if not e.flags:find("s") then e.flags = e.flags .. "s" end end

-- Quêtes : métier demandé, objets reçus en plus, objet qui la commence, pas encore dans Forever
local quest = {}
for _, d in pairs(FLT.DUNGEON_REGISTRY) do
  for _, q in ipairs(d.quests or {}) do
    local parts = {}
    if q.profession then
      local sk = assert(SKILL[q.profession[1]], "métier inconnu : " .. tostring(q.profession[1]))
      parts[#parts + 1] = string.format("prof = { %d, %d }", sk, q.profession[2] or 0)
    end
    if q.rewardAlso and #q.rewardAlso > 0 then
      local ids = {}
      for _, it in ipairs(q.rewardAlso) do ids[#ids + 1] = tostring(it[1]) end
      parts[#parts + 1] = "also = { " .. table.concat(ids, ", ") .. " }"
    end
    if q.startItem then
      local s = q.startItem
      parts[#parts + 1] = string.format("start = { %d, %q, %q }", s[1], fr(s[4]) or "", s[4] or "")
    end
    if q.notInForever then parts[#parts + 1] = "gone = true" end
    if #parts > 0 then quest[q.id] = "{ " .. table.concat(parts, ", ") .. " }" end
  end
end

local function sortedKeys(t) local k = {} for x in pairs(t) do k[#k + 1] = x end table.sort(k) return k end
local out = {}
local function w(s) out[#out + 1] = s end
w("local ADDON, ns = ...")
w("")
w("-- Fichier généré par tools/gen_boss_info.lua : ne pas modifier à la main.")
w("-- D'après l'addon OneForAll - Forever (GPL-3.0-or-later) : niveaux (QuestieDB Forever, foreverchanges.pro, CMaNGOS), types")
w("-- (Wowhead Forever et Classic), boss d'un seul camp, facultatifs ou appelés, descriptions, quêtes qui se ferment (QuestieDB).")
w("")
w("-- [boss] = « niveau|type|drapeaux » ; drapeaux : A ou H (un seul camp), o (facultatif), s (on l'appelle soi-même)")
w("ns.BOSS_INFO = {")
local nb = 0
for _, npc in ipairs(sortedKeys(boss)) do
  local e = boss[npc]
  w(string.format("  [%d] = %q,", npc, e.lvl .. "|" .. e.typ .. "|" .. e.flags)); nb = nb + 1
end
w("}")
w("")
w("-- [boss] = { français, anglais }")
w("ns.BOSS_DESC = {")
for _, npc in ipairs(sortedKeys(desc)) do w(string.format("  [%d] = { %q, %q },", npc, desc[npc][1], desc[npc][2])) end
w("}")
w("")
w("-- [quête] = { prof = { compétence, rang }, also = { objets reçus en plus }, start = { objet qui la commence, où (fr), où (en) },")
w("--            gone = pas encore dans WoW Forever }")
w("ns.INST_QUEST_EXTRA = {")
for _, id in ipairs(sortedKeys(quest)) do w(string.format("  [%d] = %s,", id, quest[id])) end
w("}")
w("")
w("-- [quête] = « quête/quête » : une fois l'une d'elles faite (ou prise), cette quête ne se prend plus")
w("ns.QUEST_MISSABLE = {")
for _, id in ipairs(sortedKeys(FLT.QUEST_MISSABLE)) do w(string.format("  [%d] = %q,", id, FLT.QUEST_MISSABLE[id])) end
w("}")

local h = assert(io.open("FORGEVER/BossInfoData.lua", "wb"))
h:write(table.concat(out, "\n") .. "\n")
h:close()
for _, m in ipairs(missing) do print("sans traduction : " .. m) end
print(nb .. " boss, " .. #sortedKeys(desc) .. " descriptions, " .. #sortedKeys(quest) .. " quêtes")
