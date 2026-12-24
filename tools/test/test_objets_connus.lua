-- Clés et objets d'accès (24/12/2026) : nos explications écrites à la main, chacune vérifiée contre le nom de l'objet ;
-- la ligne générale des clés ; jamais « aucun usage », jamais proposés à jeter d'abord.
dofile("tools/test/test_drakotan.lua")
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local ns = FORGEVER_NS
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end

-- La forme de chaque explication (les numéros sont vérifiés contre les noms du jeu par tools/check_objets_connus.py)
local n, bad = 0, {}
for id, k in pairs(ns.ITEM_KNOWN) do
  n = n + 1
  if not (ns.isNum(id) and ({ k = true, a = true, s = true })[k[1]] and ns.isStr(k[2]) and ns.isStr(k[3]) and ns.isStr(k[4]) and #k[2] <= 110 and #k[3] <= 110
    and not k[2]:find("%.$") and not k[3]:find("%.$")) then bad[#bad + 1] = id end
end
check("chaque explication a sa sorte, ses deux textes courts et le nom de l'objet", n >= 30 and #bad == 0, table.concat(bad, " ; "))

local function tip(id)
  local t = {}
  local X = { AddLine = function(_, s) t[#t + 1] = s end, AddDoubleLine = function(_, a, b) t[#t + 1] = a .. " > " .. b end }
  for _, fn in ipairs(ns.TOOLTIP_EXTRA) do pcall(fn, X, id, "item:" .. id, function() end) end
  return (table.concat(t, "\n"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
ns:SetConfort("useSpecial", true); RunTimers()
check("clé écarlate : ce qu'elle ouvre", tip(7146):find("Clé : Ouvre l'Armurerie et la Cathédrale du Monastère écarlate", 1, true) ~= nil, tip(7146))
check("amulette drakefeu : un accès", tip(16309):find("Accès : À avoir sur toi pour entrer dans le Repaire d'Onyxia", 1, true) ~= nil, tip(16309))
check("marteau de Zul'Farrak : fait venir un boss", tip(9240):find("Fait venir un boss : Frappe le gong", 1, true) ~= nil, tip(9240))
check("clé sans explication : la ligne générale", tip(4882):find("Clé > ouvre quelque chose : garde-la", 1, true) ~= nil, tip(4882))
check("une étoffe qu'une serrure consomme n'est pas une clé", ns.ItemKnown(2589) == nil and not tip(2589):find("Clé", 1, true))
check("objet rangé au trousseau mais sans serrure : pas une clé", ns.ItemKnown(221191) == nil)
check("objet ordinaire : rien", ns.ItemKnown(2592) == nil and ns.ItemKnown(nil) == nil)
ns.LANG = "en"
check("en anglais : le texte anglais", select(2, ns.ItemKnown(7146)) == "Opens the Armory and the Cathedral of the Scarlet Monastery")
ns.LANG = "fr"
ns:SetConfort("useSpecial", false); RunTimers()
check("option éteinte : pas de ligne", not tip(7146):find("Armurerie", 1, true))
-- Le verdict : une raison forte de garder
local function strong(id) for _, r in ipairs(ns.ItemReasons(id)) do if r[2] and (r[1]:find("clé", 1, true) or r[1]:find("accès", 1, true) or r[1]:find("boss", 1, true)) then return r[1] end end end
check("raison forte : une clé", strong(7146) ~= nil and strong(4882) ~= nil)
check("raison forte : un accès, une invocation", strong(16309) ~= nil and strong(9240) ~= nil)
check("jamais « aucun usage »", ns.ItemNoUse(7146) ~= true and ns.ItemNoUse(210323) ~= true)
check("la fiche le montre même option éteinte", (function() for _, l in ipairs(ns.ItemSheetLines(7146)) do if l[1]:find("Armurerie", 1, true) then return true end end end)() == true)

print(fails == 0 and "TOUT EST BON" or (fails .. " échec(s)"))
os.exit(fails == 0 and 0 or 1)
