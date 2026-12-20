-- Plans et patrons de donjon (20/12/2026, relecture « Butin et boss ») : toutes les créatures qui les lâchent, d'après les
-- listes « Lâché par » de Wowhead Forever, boss d'abord ; les 7 PNJ ajoutés ont leur nom.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, info)
  print((ok and "OK     " or "ÉCHEC  ") .. label .. (info ~= nil and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end
end
local function list(spell)
  local total, rest = tostring(ns.RECIPE_DROPS[spell] or ""):match("^(%d+)|(.+)$")
  local t, seen = {}, {}
  for kind, id in (rest or ""):gmatch("([bz]?)(%d+)") do t[#t + 1] = { kind, tonumber(id) }; seen[tonumber(id)] = kind end
  return tonumber(total), t, seen
end
-- Cottes et armures de cuir : Mortemines, Cavernes des Lamentations, Ombrecroc, Gouffre de Ragefeu
for _, sp in ipairs({ 1252237, 1252239, 1252240, 1252241, 1255131, 1255132, 1255133, 1255134, 1255135, 1255136 }) do
  local total, t, seen = list(sp)
  check(sp .. " : Gilnid, Kresh, Rethilgore et Taragaman", total == #t and total >= 18 and seen[1763] == "b" and seen[3653] == "b" and seen[3914] == "b" and seen[11520] == "b", total)
end
-- Jambières : VanCleef, Targorr, Verdan, Arugal…
for _, sp in ipairs({ 1252242, 1252243, 1252244, 1252245, 1252246, 1255110, 1255111, 1255112, 1255113, 1255114, 1255115 }) do
  local total, t, seen = list(sp)
  check(sp .. " : VanCleef, Targorr, Verdan, Arugal", total == #t and total >= 18 and seen[639] == "b" and seen[1696] == "b" and seen[5775] == "b" and seen[4275] == "b", total)
end
-- Heaumes : 31 créatures, Bruegal et Halmgar compris ; le baron Aquanis n'est pas un boss de la base
for _, sp in ipairs({ 1252247, 1252248, 1252249, 1252250, 1252251, 1255088, 1255089, 1255090, 1255091, 1255092, 1255093 }) do
  local total, t, seen = list(sp)
  check(sp .. " : 31 créatures, Bruegal et Halmgar", total >= 31 and seen[1720] == "b" and seen[4842] == "b" and seen[12876] == "", total)
end
-- Boss d'abord
local _, t = list(1252237)
local lastB = 0
for i, x in ipairs(t) do if x[1] == "b" then lastB = i end end
check("boss d'abord", t[lastB + 1] and t[lastB + 1][1] == "" and t[1][1] == "b")
for id, name in pairs({ [3927] = "Maître-loup Nandos", [4275] = "Archimage Arugal", [4279] = "Odo l'Aveugle", [4842] = "Implorateur de la terre Halmgar",
  [5775] = "Verdan l'Immortel", [255699] = "Capitaine de Lordaeron", [1720] = "Bruegal Ironknuckle" }) do
  local n = ns.RecipeNpc(id)
  check("PNJ " .. id .. " : " .. name, n and n.name == name, n and n.name)
end
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) end
