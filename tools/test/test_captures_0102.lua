-- Défauts vus sur les captures du 02/01/2027 : avertissement posé sur le menu de la fenêtre, faction haïe proposée comme
-- « au plus près du rang suivant », améliorations de l'hôtel des ventes rangées après les recettes, mot seul à droite trop bas.
dofile("tools/test/test_drakotan.lua")
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- 1) Mots à l'écran et fenêtre ouverte (écran 1365 × 768)
ns:ShowHub("home"); local hub = WFOHubFrame
UIParent.GetHeight = function() return 768 end; UIParent.GetWidth = function() return 1365 end; UIParent.GetEffectiveScale = function() return 1 end
local top, bottom, left, right, scale
hub.GetTop = function() return top end; hub.GetBottom = function() return bottom end; hub.GetLeft = function() return left end; hub.GetRight = function() return right end
hub.GetEffectiveScale = function() return scale end
local function put(t, b, l, r, s) top, bottom, left, right, scale = t, b, l, r, s or 1 end
local cf = CreateFrame
function CreateFrame(...) -- (le simulateur ne retient pas les points : notés ici)
  local f = cf(...)
  if select(4, ...) == "TooltipBackdropTemplate" then f.SetPoint = function(self, p, rel, rp, x, y) if p == "BOTTOM" and rel == UIParent then self._y = y end end end
  return f
end
local function spots(n)
  for i = #ns._Notes, 1, -1 do ns._Notes[i]:Hide(); table.remove(ns._Notes, i) end
  for i = 1, n do ns.Notice("Mot " .. i, true) end
  local lo, hi, last, clash = math.huge, -math.huge, nil, false
  for _, f in ipairs(ns._Notes) do
    local y = 768 + f._y
    if last and y < last then clash = true end
    last = y + f.h; lo, hi = math.min(lo, y), math.max(hi, y + f.h)
  end
  return lo, hi, clash
end
put(640, 380, 145, 1060); local lo, hi = spots(1)
check("place au-dessus de la fenêtre : juste au-dessus", lo >= 640 and hi <= 768, lo .. "-" .. hi)
lo, hi, clash = spots(3)
check("trois mots, pas la place au-dessus : sous la fenêtre", hi <= 380 and lo >= 0 and not clash, lo .. "-" .. hi)
put(640 * 2, 380 * 2, 145 * 2, 1060 * 2, 0.5); lo, hi = spots(1)
check("fenêtre à une autre échelle : même place", lo >= 640 and hi <= 768, lo .. "-" .. hi)
put(300, 20, 145, 1060); lo, hi = spots(1)
check("fenêtre plus bas que le mot : rien ne change", hi == 768 - 118, hi)
put(696, 137, 0, 300); lo, hi = spots(1)
check("fenêtre sur le côté : rien ne change", hi == 768 - 118, hi)
put(768, 0, 0, 1365); lo, hi = spots(1)
check("fenêtre plein écran : le mot reste visible", hi == 768 - 118, hi)
put(nil, nil, nil, nil); lo, hi = spots(1); check("place de la fenêtre inconnue : rien ne change", hi == 768 - 118, hi)
put(696, 137, 145, 1060); hub:Hide(); lo, hi = spots(1); check("fenêtre fermée : rien ne change", hi == 768 - 118, hi)

-- 2) Réputations : les plus proches du rang suivant, jamais une faction haïe ou hostile
local oHero, hero = ns._Hero, nil
ns._Hero = function(h) hero = h; return oHero(h) end
local STAND = 1
function GetFactionInfoByID(id) return "Faction" .. id, "", STAND, 0, 36000, 32000 end
ns:ShowHub("reps"); check("haï : pas proposé", hero and #hero.rows == 0, hero and #hero.rows)
STAND = 2; ns:ShowHub("reps"); check("hostile : pas proposé", #hero.rows == 0, #hero.rows)
STAND = 3; ns:ShowHub("reps"); check("inamical (Grumegueule) : proposé", #hero.rows == 3, #hero.rows)
STAND = 6; ns:ShowHub("reps"); check("honoré : proposé", #hero.rows == 3, #hero.rows)

-- 3) Hôtel des ventes › Acheter : pendant le calcul, pas de « 0 amélioration » ; ensuite les améliorations avant les recettes
local BUSY, UPS = true, {}
ns.AHUpgrades = function() return UPS, time(), BUSY end
ns.RecipesOnSale = function() return { { id = 2881, prof = "Forge", ready = true, skill = 1, gain = 0, price = 100 } } end
hub.ahVendor, hub.ahTrend, hub.ahWallet, hub.ahFor = false, false, false, false
ns:ShowHub("ah")
local function heads() local t = {}; for _, d in ipairs(hub.list) do if d.header then t[#t + 1] = plain(d.header) end end return t end
check("calcul en cours : la fiche le dit, sans zéro", hero.title == "Calcul en cours…" and #heads() == 1, hero.title .. " " .. table.concat(heads(), ", "))
BUSY, UPS = false, { { id = 2881, gain = 5, pct = 10, price = 100, where = "x" } }
ns:ShowHub("ah"); local h = heads()
check("les améliorations, puis les recettes", h[1] and h[1]:find("améliorations en vente", 1, true) and h[2] and h[2]:find("Recettes", 1, true), table.concat(h, ", "))
check("la fiche dit combien", plain(hero.title):find("^1 amélioration") ~= nil, hero.title)
for _, d in ipairs(hub.list) do if d.fold == "ahups" then d.onClick() break end end
local ids = 0; for _, d in ipairs(hub.list) do if d.id then ids = ids + 1 end end
check("un clic sur le titre replie les améliorations", ids == 1, ids)

-- 4) Tendances : jamais « −100 % »
ns.AHTrends = function() local x = { id = 2881, pct = -99.9, now = 2, usual = 582 }; return { n = 1, down = { x }, up = {}, fam = {} } end
hub.ahTrend = true; ns:ShowHub("ah")
check("prix presque nul : −99 %", hero.stats[2][1] == "−99 %", hero.stats[2][1]); hub.ahTrend = false

-- 5) Un mot seul à droite d'une ligne d'un seul texte : à sa hauteur
local seen = {}
for _, r in ipairs(hub.rows) do local w = r.right2; w.SetPoint = function(self, p) self._p = p end end
ns._ShowRows({ { title = "Boss", quality = 1, right2 = "Afficher ›" }, { title = "Boss", quality = 1, sub = "Lieu", right2 = "Afficher ›" }, { title = "Boss", quality = 1, right = "3", right2 = "Lieu" } }, "")
for _, r in ipairs(hub.rows) do if r._shown and r.data and r.at then seen[r.at] = r.right2._p end end
check("seul : centré ; sous un autre mot ou sur deux lignes : en bas", seen[1] == "RIGHT" and seen[2] == "BOTTOMRIGHT" and seen[3] == "BOTTOMRIGHT", tostring(seen[1]) .. " " .. tostring(seen[2]) .. " " .. tostring(seen[3]))
print(fails == 0 and "OK     Captures du 02/01" or ("ÉCHEC  " .. fails))
if fails > 0 then os.exit(1) end
