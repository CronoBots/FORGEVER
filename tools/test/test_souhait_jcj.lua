-- Récompenses JcJ dans la liste de souhaits (22/12/2026) : honneur et marques à réunir, ce que tu as, ce qui manque
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (v ~= nil and ("  · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local function plain(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local honor, bag = 14300, { [20560] = 15 }
C_CurrencyInfo = C_CurrencyInfo or {}
C_CurrencyInfo.GetCurrencyInfo = function(id) return id == 1792 and { quantity = honor, name = "Points d’honneur" } or nil end
C_Item.GetItemCount = function(id) return bag[id] or 0 end
ns.BigNum = function(n) return tostring(n) end
local D = ns.DBItem
ns.db.pvpCosts = nil
-- Prix par emplacement
local c = ns.PvPCost(D(272601))
check("arme à deux mains : 22 500 et 20 marques d'Alterac, « ~ » tant que le vendeur n'est pas lu", c.honor == 22500 and c.marks[1][1] == 20560 and c.marks[1][2] == 20 and c.est)
-- Prix lu chez le vendeur : apostrophes typographiques comprises, plus de « ~ »
ns.db.pvpCosts = { [272601] = "20 Marque d'honneur de la vallée d'Alterac + 22500 Points d’honneur", [272681] = "10 Marque d’honneur des îles des Sombrelances + 12000 Points d’honneur", [272483] = "10 |T132:0|t" }
c = ns.PvPCost(D(272601))
check("prix du vendeur lu", c.honor == 22500 and c.marks[1][1] == 20560 and not c.est)
check("ligne : ce que tu as sur ce qu'il faut", plain(ns.PvPCostShort(D(272601))) == "14300/22500 honneur · 15/20 marques Alterac", plain(ns.PvPCostShort(D(272601))))
local t = plain(table.concat(ns.PvPCostLines(D(272601)), " / "))
check("détail : ce qui manque, et en victoires", t:find("il t'en manque 8200", 1, true) and t:find("il t'en manque 5 (2 victoires)", 1, true), t)
check("monnaie sans nom : le prix de l'emplacement sert", ns.PvPCost(D(272483)).honor == 4500)
check("autre personnage : seulement le prix", plain(ns.PvPCostShort(D(272601), true)) == "22500 honneur · 20 marques Alterac")
-- Armure épique : la bleue, puis le sceau
t = plain(ns.PvPCostShort(D(272498)))
check("armure épique : pièce bleue puis sceau", t:find("^~ ") and t:find("11650 honneur", 1, true) and t:find("pièce bleue + sceau", 1, true), t)
do -- Bleue déjà prise : il ne reste que le sceau ; les deux : à utiliser ; autre personnage : le prix entier
  local d = D(272498); local blue = ns._PvPBlueOf(d)
  check("la bleue de la même famille", blue and ns.ITEMS_NAME[blue.id]:find("^Premier Magus") and blue.loc == d.loc, blue and ns.ITEMS_NAME[blue.id])
  bag[blue.id] = 1
  local x = ns.PvPCost(d)
  check("bleue déjà là : 2 650 honneur, aucune marque", x.honor == 2650 and #x.marks == 0 and plain(ns.PvPCostShort(d)):find("il reste le sceau", 1, true), plain(ns.PvPCostShort(d)))
  check("autre personnage : prix entier", ns.PvPCost(d, true).honor == 11650)
  bag[275241] = 1
  check("bleue et sceau : à utiliser", plain(ns.PvPCostShort(d)):find("utilise le sceau", 1, true) and ns.PvPCost(d).honor == 0)
  bag[blue.id], bag[275241] = nil, nil
  local sum = 0; for _, s in ipairs(ns.PvPSeals()) do sum = sum + s.honor end
  check("huit sceaux, 16 650 honneur", #ns.PvPSeals() == 8 and sum == 16650, sum)
  local none = 0
  for id, en in pairs(ns.ITEMS_NAME) do if en:find("^Premier ") then local e = D(id); if e and ns.PvPCost(e) and ns.PvPCost(e).seal and not ns._PvPBlueOf(e) then none = none + 1 end end end
  check("chaque épique a sa pièce bleue", none == 0, none)
end
-- (24/12/2026) ancienne pièce de rang : pas une récompense tant qu'aucun vendeur ne l'a montrée ; ensuite, avec le rang
-- écrit sur l'objet dans les fichiers du jeu (10 pour « Lieutenant Commander's »)
check("ancienne pièce de rang jamais vue chez un vendeur : pas une récompense", D(16416).src == "" and D(16416).pvpOld == true and ns:PvPRankRequired(D(16416)) == 0)
ns.db.pvpCosts = ns.db.pvpCosts or {}
ns.db.pvpCosts[16416] = "5000 Points d'honneur"
ns.DBForget(16416)
check("vue chez un vendeur : récompense, rang 10 (fichiers du jeu)", D(16416).src == "p" and ns:PvPRankRequired(D(16416)) == 10, ns:PvPRankRequired(D(16416)))
ns.db.pvpCosts[16416] = nil; ns.DBForget(16416)
check("vraie pièce de rang de Forever : toujours une récompense", D(272494).src == "p" and D(272494).fac == 2 and not D(272494).pvpOld)
check("butin de donjon : rien", ns.PvPCost(D(15062)) == nil and ns.PvPCostLines(D(15062)) == nil)
-- Toutes les pièces « Premier » ont un prix
local none = 0
for id, n in pairs(ns.ITEMS_NAME) do if n:find("^Premier ") then local d = D(id); if d and d.src and d.src:sub(1, 1) == "p" and not ns.PvPCost(d).honor then none = none + 1 end end end
check("toutes les pièces « Premier » ont un prix", none == 0, none)
-- Règle et prix relevés d'accord
local total = plain(ns.PvPCostTotal({ D(272601), D(272681) }))
check("total des souhaits, ce que tu as déduit", total == "À farmer : 20200 honneur · 5 marques Alterac · 10 marques Sombrelances", total)
check("une seule pièce : pas de total", ns.PvPCostTotal({ D(272601) }) == nil)
honor, bag = 99999, { [20560] = 30, [274895] = 30 }
check("tout réuni", ns.PvPCostTotal({ D(272601), D(272681) }):find("^Tu as de quoi"))
honor, bag = 14300, { [20560] = 15 }
-- Dans la page
ns.db.wish = {}; ns:Wishlist()[272601] = true; ns:Wishlist()[272681] = true
ns:ShowHub("gear"); RunTimers()
local got = ns._PlanLists and ns._PlanLists.wish() or {}
local r1, r2
for _, r in ipairs(got) do if r.header then r1 = r.header elseif r.id == 272601 then r2 = plain(r.sub) end end
check("liste de souhaits : total en tête, prix sur la ligne", r1 and r1:find("^À farmer") and r2 and r2:find("14300/22500 honneur", 1, true) and r2:find("rang 14", 1, true), tostring(r2))
local tip = {}
for _, fn in ipairs(ns.TOOLTIP_EXTRA) do pcall(fn, { AddDoubleLine = function(_, a, b) tip[#tip + 1] = tostring(a) .. "=" .. tostring(b) end, AddLine = function() end }, 272601, nil, function() end) end
check("infobulle : prix JcJ", table.concat(tip, "|"):find("Prix JcJ=", 1, true))
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
