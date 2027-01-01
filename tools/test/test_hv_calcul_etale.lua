-- Page « HV » de la fenêtre : améliorations en vente gardées, et gros relevé calculé un peu à chaque image
-- (13/12/2026 : « quand on clique sur HV il y a un micro arrêt du jeu très léger » ; 5 700 prix et 38 000 variantes
-- après un scan complet demandaient 130 ms d'un coup à chaque clic).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local clock = 1000
function GetTime() return clock end
-- Horloge fine du jeu : chaque lecture avance d'un quart de milliseconde (une image a droit à 4 ms de calcul)
local ms = 0
debugprofilestop = function() ms = ms + 0.25; return ms end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

-- Gros relevé : 4 000 prix, dont des pièces que le chasseur peut porter
local d = ns:AHData()
local ids, wear = {}, 0
for id in pairs(ns.ITEMS_NAME) do ids[#ids + 1] = id end
table.sort(ids)
d.prices = {}
for i = 1, math.min(4000, #ids) do
  local id = ids[i]
  d.prices[id] = { p = 100 + i, n = 1 }
  local x = ns.DBItem(id)
  if x and ns:CanWear(x) then wear = wear + 1 end
end
d.t = time() - 600
check("relevé de test : plus de 3 000 prix, des pièces portables (" .. wear .. ")", wear > 20)

-- Liste attendue, calculée d'un coup (comme avant)
local want = #ns:AHUpgrades()
ns._AHUpgradesReset()
local steps = 0
local function pending() return ns._AHUpgradesJobs() end -- (calculs en cours)
local H
local function sub() return (WFOHubFrame.pageSub._text or "") end
local function rows()
  local n = 0
  for _, r in ipairs(WFOHubFrame.list or {}) do if not r.header and r.id then n = n + 1 end end
  return n
end

-- 1) Premier clic : la page s'affiche tout de suite, la liste se calcule ensuite, image par image
local before = ms
ns:ShowHub("ah")
check("clic sur HV : la page s'affiche sans attendre la liste (« Calcul des améliorations en vente… »)",
  sub():find("Calcul des améliorations en vente", 1, true) ~= nil and rows() == 0)
check("une seule image de calcul au plus pendant le clic", ms - before < 60, ms - before)
local oAfter = C_Timer.After
local slices = 0
C_Timer.After = function(dl, fn) slices = slices + 1; return oAfter(dl, fn) end
local refresh, oRefresh = 0, ns.RefreshHubSoon
ns.RefreshHubSoon = function(self, only) refresh = refresh + 1; return oRefresh(self, only) end
RunTimers()
C_Timer.After = oAfter
check("calcul étalé sur plusieurs images (" .. slices .. ")", slices >= 3)
RunTimers()
check("liste prête : la page se refait d'elle-même, sans « Calcul… »", refresh >= 1 and not sub():find("Calcul des", 1, true) and rows() > 0)
check("même liste que le calcul d'un coup (" .. want .. ")", #ns:AHUpgrades() == want)

-- 2) Clics suivants : rien n'est recalculé
local t0 = ms
ns:ShowHub("ah")
check("2e clic : liste gardée, rien à calculer", pending() == 0 and ms - t0 < 20 and not sub():find("Calcul des", 1, true))
ns:ShowHub("bags"); ns:ShowHub("ah")
check("autre page puis HV : liste gardée", pending() == 0 and rows() > 0)

-- 3) Nouvelle lecture des prix : l'ancienne liste reste affichée pendant le calcul
local shownBefore = rows()
d.t = d.t + 60
ns:ShowHub("ah")
check("prix relus : ancienne liste affichée pendant le calcul, « Calcul… »", rows() == shownBefore and sub():find("Calcul des", 1, true) ~= nil)
RunTimers(); RunTimers()
check("prix relus : liste refaite", not sub():find("Calcul des", 1, true) and #ns:AHUpgrades() == want)

-- 4) Équipement changé : refaite aussi
ns:InvalidateCaches("equip")
local _, _, busy = ns:AHUpgrades({ soon = true })
check("équipement changé : liste à refaire", busy == true)
RunTimers(); RunTimers()
local _, _, busy2 = ns:AHUpgrades({ soon = true })
check("équipement changé : liste refaite", busy2 == false)

-- 5) Cinq minutes plus tard : refaite sans rien dire (la page n'attend pas)
clock = clock + 301
local list, _, busy3 = ns:AHUpgrades({ soon = true })
check("cinq minutes plus tard : refaite en arrière-plan, la page garde sa liste", busy3 == false and #list == want and pending() > 0)
RunTimers(); RunTimers()

-- 6) Pendant une lecture des prix : rien n'est lancé (la fin de la lecture redemande la page)
local oScan = ns.IsScanning
ns.IsScanning = function() return true end
d.t = d.t + 60
local l4 = ns:AHUpgrades({ soon = true })
check("pendant une lecture : dernière liste, aucun calcul lancé", #l4 == want and pending() == 0)
ns.IsScanning = oScan

-- 7) Petit relevé : d'un coup, comme avant
local small = {}
for i = 1, 50 do small[ids[i]] = { p = 100 + i, n = 1 } end
d.prices, d.variants = small, {}
d.t = d.t + 60
local l5, _, busy5 = ns:AHUpgrades({ soon = true })
check("petit relevé : calculé d'un coup", busy5 == false and pending() == 0 and #l5 == #ns:AHUpgrades())

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("CALCUL ÉTALÉ OK") end
