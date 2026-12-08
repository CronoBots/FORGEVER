-- Guilde : deux joueurs peuvent avoir le même prénom (Forever : prénom + nom de famille). Un autre joueur qui a le
-- même prénom qu'un de tes personnages n'est pas pris pour toi : ses cooldowns, ses recettes et sa place dans le
-- groupe restent à lui ; tes personnages vus dans la guilde ne sont toujours comptés qu'une fois.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan", surname = "Hurlesang" }
function GetTime() return NOW end
GetRealmName = function() return "" end
GetNormalizedRealmName = function() return "" end
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local ME = ns.charKey

-- Tes fiches : toi au nom complet, un reroll mage encore gardé au prénom seul (pas reconnecté)
local chars = ns:MyChars()
chars["Drakotan Hurlesang"] = { class = "HUNTER" }
chars["Zork"] = { class = "MAGE" }
local MEMBERS = {
  ["Drakotan Hurlesang"] = { class = "HUNTER", cds = { transmute = { e = 0 } }, recipes = { ["Alchimie"] = "i9061" } },
  ["Drakotan Fendlaroche"] = { class = "HUNTER", cds = { transmute = { e = 0 } }, recipes = { ["Alchimie"] = "i9061" } },
  ["Zork Ombrelune"] = { class = "MAGE", cds = { transmute = { e = 0 } } },
  ["Zork Lefou"] = { class = "WARRIOR", cds = { transmute = { e = 0 } } },
}
ns.GuildMembers = function() return MEMBERS end

-- 1) Reconnaissance de tes personnages
check("toi (nom complet) : à toi", ns:IsMyCharName("Drakotan Hurlesang", "HUNTER"))
check("autre joueur, même prénom et même classe que toi : pas à toi", not ns:IsMyCharName("Drakotan Fendlaroche", "HUNTER"))
check("ton reroll gardé au prénom seul, même classe : à toi", ns:IsMyCharName("Zork Ombrelune", "MAGE"))
check("autre joueur, même prénom que ton reroll mais autre classe : pas à toi", not ns:IsMyCharName("Zork Lefou", "WARRIOR"))
chars["Zork Ombrelune"] = { class = "MAGE" }
check("reroll déjà connu au nom complet : un autre « Zork » mage n'est pas lui", not ns:IsMyCharName("Zork Autre", "MAGE"))
chars["Zork Ombrelune"] = nil

-- 2) Cooldowns : le tien une fois, celui de l'autre Drakotan affiché, celui de l'autre Zork aussi
ns.db.cds = { [ME] = { transmute = { e = 0 } }, ["Zork-"] = { transmute = { e = 0 } } }
local by = {}
for _, r in ipairs(ns:AllCooldowns()) do if r.key == "transmute" then by[r.who] = (by[r.who] or 0) + 1 end end
local names = {}
for k, v in pairs(by) do names[#names + 1] = k .. "×" .. v end
table.sort(names); print("  cooldowns :", table.concat(names, ", "))
check("ton cooldown : une seule ligne", by["Drakotan Hurlesang"] == 1)
check("l'autre Drakotan : sa ligne est là", by["Drakotan Fendlaroche"] == 1)
check("ton reroll : une seule ligne (pas aussi comme membre)", (by["Zork Ombrelune"] or 0) + (by["Zork"] or 0) == 1)
check("l'autre Zork : sa ligne est là", by["Zork Lefou"] == 1)

-- 3) Artisans : toi et l'autre Drakotan, chacun une fois
ns.db.crafts = { [9061] = { n = "Huile", p = "Alchimie", by = { [ME] = true } } }
local who = ns.HubCraftersOf(9061)
print("  artisans :", table.concat(who, ", "))
local n = {}
for _, x in ipairs(who) do n[x] = (n[x] or 0) + 1 end
check("artisans : toi une fois, l'autre Drakotan à son nom complet", #who == 2 and n["toi"] == 1 and n["Drakotan Fendlaroche"] == 1)

-- 4) Groupe : membre retrouvé par son nom complet, pas par le prénom
IsInGroup = function() return true end
IsInRaid = function() return false end
UnitExists = function(u) return u == "party1" end
UnitIsUnit = function() return false end
local realUnitName = UnitName
UnitName = function(u) if u == "party1" then return "Drakotan", "Fendlaroche" end return realUnitName(u) end
local g = ns:GroupMembersWithAddon()
check("groupe : l'autre Drakotan reconnu (pas confondu avec toi)", #g == 1 and ns.ShortName(g[1].name) == "Drakotan Fendlaroche")
-- Nom de famille pas rendu et deux joueurs possibles : on ne devine pas
UnitName = function(u) if u == "party1" then return "Drakotan" end return realUnitName(u) end
MEMBERS["Drakotan Troisième"] = { class = "HUNTER" }
g = ns:GroupMembersWithAddon()
check("groupe : prénom seul ambigu → personne de deviné", #g == 0)
UnitName = realUnitName

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("MÊME PRÉNOM OK") end
