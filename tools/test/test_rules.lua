-- Règles d'équipement par classe, sur toute la base du jeu : rien d'interdit ou d'inutile n'est accepté
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
for _, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
  PLAYER.class = class; ns._player = nil
  local ok, bad = 0, {}
  for id in pairs(ns.ITEMS_DB) do
    local d = ns.DBItem(id)
    if ns:CanWear(d, 60) then
      ok = ok + 1
      if d.cls == 2 and not ns.WEAPON_OK[class][d.sub] then bad[#bad + 1] = id end
      if d.cls == 4 and not ns.ARMOR_OK[class][d.sub] then bad[#bad + 1] = id end
      if class == "HUNTER" and (d.loc == "INVTYPE_THROWN" or d.sub == 16 and d.cls == 2) then bad[#bad + 1] = id end
      if class ~= "PRIEST" and class ~= "MAGE" and class ~= "WARLOCK" and d.cls == 2 and d.sub == 19 then bad[#bad + 1] = id end
    end
  end
  fails = fails + #bad
  print(string.format("%-8s %5d objets portables  %s", class, ok, #bad == 0 and "OK" or ("ÉCHEC " .. table.concat(bad, ","))))
end
-- Score : arme de jet = 0 pour le chasseur, comptée pour le guerrier
local thrown
for id, s in pairs(ns.ITEMS_DB) do if s:match("^21|2|16|") then thrown = id break end end
PLAYER.class = "HUNTER"; ns._player = nil; ns:InvalidateCaches("profil")
local h = ns:ScoreItem("wfo:" .. thrown, { slot = 18 })
PLAYER.class = "WARRIOR"; ns._player = nil; ns:InvalidateCaches("profil")
local w = ns:ScoreItem("wfo:" .. thrown, { slot = 18 })
print("arme de jet : chasseur", h, "guerrier", w)
if h ~= 0 or not (w and w > 0) then fails = fails + 1; print("ÉCHEC score arme de jet") end
print(fails == 0 and "RÈGLES OK" or ("ÉCHEC : " .. fails))
