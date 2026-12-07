-- Génère WowForeverOptimizer/RepReqsData.lua : réputation requise pour acheter un objet chez un intendant.
-- Source : données « Armory » de l'addon OneForAll - Forever (Smoergi, GPL-3.0-or-later), tirées de la base
-- du client WoW Forever (wago.tools). Lancer : OFA=/chemin/Armory.lua python3 tools/test/runlua.py tools/gen_repreqs.lua
local path = os.getenv("OFA") or "/home/claude/ext/ofa/Armory.lua"
local FLT = {}
local chunk = assert(loadfile(path, "t", setmetatable({}, { __index = _G })))
-- le fichier commence par « local _, FLT = ... »
chunk(nil, FLT)
local rows, n = {}, 0
for _, f in ipairs(FLT.ARMORY_REPUTATION or {}) do
  for _, it in ipairs(f.i or {}) do
    local id, rank = it[1], it[6]
    if id and rank and f.id then
      -- OneForAll : 4 amical … 7 exalté ; jeu : 5 amical … 8 exalté
      rows[#rows + 1] = string.format("  [%d] = \"%d:%d\",", id, f.id, rank + 1)
      n = n + 1
      for _, v in ipairs(it[9] or {}) do rows[#rows + 1] = string.format("  [%d] = \"%d:%d\",", v, f.id, rank + 1); n = n + 1 end
    end
  end
end
table.sort(rows)
local out = { "local ADDON, ns = ...", "-- Réputation requise chez l'intendant : [objet] = \"faction:niveau\" (5 amical, 6 honoré, 7 révéré, 8 exalté).",
  "-- Généré par tools/gen_repreqs.lua depuis les données de OneForAll - Forever (Smoergi, GPL-3.0-or-later). Ne pas modifier à la main.",
  "ns.REP_REQS = {" }
for _, r in ipairs(rows) do out[#out + 1] = r end
out[#out + 1] = "}"
local f = assert(io.open("WowForeverOptimizer/RepReqsData.lua", "w")); f:write(table.concat(out, "\n") .. "\n"); f:close()
print(n .. " objets avec une réputation requise")
