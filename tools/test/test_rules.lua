-- Règles d'équipement par classe, sur toute la base du jeu : rien d'interdit ou d'inutile n'est accepté
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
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
-- (21/12/2026) Les armes permises suivent les maîtres d'armes de Forever, et aucune liste « BiS » ne cite une arme que la
-- classe ne peut pas porter (« une arme d'hast bis pour chaman »)
local SKILL = { [196] = 0, [197] = 1, [264] = 2, [266] = 3, [198] = 4, [199] = 5, [200] = 6, [201] = 7, [202] = 8, [227] = 10, [15590] = 13, [1180] = 15, [2567] = 16, [5011] = 18 }
for spell, sub in pairs(SKILL) do
  for class in ns.WEAPON_SKILLS[spell]:match("^[^|]*"):gmatch("%u+") do
    if not ns.WEAPON_OK[class][sub] and not (class == "HUNTER" and sub == 16) then fails = fails + 1; print("ÉCHEC : " .. class .. " apprend l'arme " .. sub .. ", l'addon la refuse") end
  end
end
for class, t in pairs(ns.WEAPON_OK) do for spell, sub in pairs(SKILL) do
  if t[sub] and not ns.WEAPON_SKILLS[spell]:match("^[^|]*"):find(class, 1, true) then fails = fails + 1; print("ÉCHEC : " .. class .. " n'apprend pas l'arme " .. sub) end
end end
for _, src in ipairs({ "BIS_CONSENSUS", "BIS_RAID", "BIS_PVP" }) do
  for key, groups in pairs(ns[src]) do for _, list in pairs(groups) do for _, r in ipairs(list) do
    local d, class = ns.DBItem(r[1]), ns.PROFILES[key] and ns.PROFILES[key].class
    if d and class and d.cls == 2 and not ns.WEAPON_OK[class][d.sub] then fails = fails + 1; print("ÉCHEC : " .. src .. " " .. key .. " cite " .. r[1]) end
  end end end
end
-- Le jeu dit « arme d'hast » d'une arme que la liste donne au chaman Amélioration : la ligne « BiS » ne le cite plus
do
  local id = ns.BIS_CONSENSUS.SHAMAN_ENH["2h"][1][1]
  local real = C_Item.GetItemInfoInstant
  local function shaman() ns._bisSpecs = nil; for _, x in ipairs(ns:BisSpecs(id) or {}) do if x.class == "SHAMAN" then return true end end return false end
  C_Item.GetItemInfoInstant = function(i) return i, "", "", "INVTYPE_2HWEAPON", 1, 2, 5 end
  if not shaman() then fails = fails + 1; print("ÉCHEC : masse à deux mains, chaman attendu") end
  C_Item.GetItemInfoInstant = function(i) return i, "", "", "INVTYPE_2HWEAPON", 1, 2, 6 end
  if shaman() then fails = fails + 1; print("ÉCHEC : arme d'hast donnée au chaman") end
  C_Item.GetItemInfoInstant = real; ns._bisSpecs = nil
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
