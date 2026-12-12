-- À partir de quelle compétence chaque maître de métier t'ouvre sa fenêtre → FORGEVER/TrainerMinData.lua
--
-- Dans WoW Forever, un maître d'un rang élevé te renvoie (« Il y a longtemps que je n'étais plus novice… ») tant que tu ne
-- peux pas apprendre le rang le plus bas qu'il enseigne : qui enseigne Artisan dès 200 ; sinon, s'il n'enseigne pas
-- Apprenti : Compagnon dès 50, Expert dès 125. Ce sont les conditions des dialogues des maîtres de CMaNGOS classic-db.
-- Source : rangs enseignés par chaque maître, Data/ProfessionFees.lua de l'addon OneForAll - Forever (GPL-3.0-or-later,
-- d'après CMaNGOS classic-db, GPL-3) ; constats en jeu rapportés par ses joueurs (Una à 115, Timothy Worthington, Drakk
-- Stonehand). Métiers de récolte et pêche exclus : leurs maîtres apprennent tous les rangs à tout le monde.
-- Usage, depuis la racine du dépôt : lua tools/gen_trainer_min.lua <dossier OneForAll>
local OFA = assert(arg[1], "usage : lua tools/gen_trainer_min.lua <dossier OneForAll>")
local FLT = {}
assert(loadfile(OFA .. "/Data/ProfessionFees.lua"))("OneForAll", FLT)
local ns = {}
assert(loadfile("FORGEVER/TrainersData.lua"))("FORGEVER", ns)
local FR = { Alchemy = "Alchimie", Blacksmithing = "Forge", Cooking = "Cuisine", Enchanting = "Enchantement",
  Engineering = "Ingénierie", ["First Aid"] = "Secourisme", Leatherworking = "Travail du cuir", Tailoring = "Couture" }
local function has(m, b) return math.floor(m / b) % 2 == 1 end
local function minOf(m)
  if has(m, 8) then return 200 end
  if has(m, 1) then return 0 end
  if has(m, 2) then return 50 end
  if has(m, 4) then return 125 end
  return 0
end
local byName = {}
for id, s in pairs(ns.PROF_TRAINERS) do
  local name, _, prof = s:match("^([^|]*)|([^|]*)|([^|]*)|")
  byName[prof .. "|" .. name] = id
end
local out, count = {}, 0
for prof, f in pairs(FLT.PROFESSION_FEES) do
  if FR[prof] then
    for id, m in pairs(f.trainers or {}) do out[id] = minOf(m) end
    for name, m in pairs(f.trainerNames or {}) do
      local id = byName[FR[prof] .. "|" .. name]
      if id then out[id] = minOf(m) end
    end
  end
end
local ids = {}
for id, v in pairs(out) do if v > 0 then ids[#ids + 1] = id end end
table.sort(ids)
local lines = { "local ADDON, ns = ...", "",
  "-- À partir de quelle compétence chaque maître de métier t'ouvre sa fenêtre (les autres : dès 1).",
  "-- Source : rangs enseignés par chaque maître, addon OneForAll - Forever (GPL-3.0-or-later, d'après CMaNGOS classic-db).",
  "-- Généré par tools/gen_trainer_min.lua. Ne pas modifier à la main.", "ns.TRAINER_MIN = {" }
for _, id in ipairs(ids) do lines[#lines + 1] = string.format("  [%d] = %d,", id, out[id]); count = count + 1 end
lines[#lines + 1] = "}"
local fh = assert(io.open("FORGEVER/TrainerMinData.lua", "wb"))
fh:write(table.concat(lines, "\n"), "\n"); fh:close()
print(count .. " maîtres avec un seuil")
