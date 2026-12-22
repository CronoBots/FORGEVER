-- Page « Récompenses » de l'onglet JcJ : objets contre honneur et marques (22/12/2026)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (v ~= nil and ("  · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local honor, bag = 15559, { [20559] = 30 }
C_CurrencyInfo = C_CurrencyInfo or {}
C_CurrencyInfo.GetCurrencyInfo = function(id) return id == 1792 and { quantity = honor, name = "Points d’honneur" } or nil end
C_Item.GetItemCount = function(id) return bag[id] or 0 end
ns.BigNum = function(n) return tostring(n) end
ns.PvPRank = function() return 10 end
-- Étal du vendeur : une monture, payée en honneur et en marques
GetMerchantNumItems = function() return 1 end
GetMerchantItemLink = function() return "|Hitem:29466::|h[Kodo]|h" end
GetMerchantItemCostInfo = function() return 2 end
GetMerchantItemCostItem = function(_, j) if j == 1 then return 1, 8000, nil, "Points d’honneur" end return 1, 30, nil, "Marque d'honneur du bassin d'Arathi" end
FireEvent("MERCHANT_SHOW"); RunTimers()
check("monture du vendeur relevée", ns.db.pvpShop and ns.db.pvpShop[29466] ~= nil, ns.db.pvpShop and ns.db.pvpShop[29466])
local function page()
  ns:ShowHub("pvpshop"); RunTimers()
  local g, cur = {}, nil
  for _, r in ipairs(WFOHubFrame.list) do if r.header then cur = {}; g[r.header] = cur elseif cur then cur[#cur + 1] = r end end
  return g
end
local NOW, SOON, LATER, OTHER = "Tu peux l'acheter maintenant", "Encore un peu d'honneur ou de marques", "À un rang plus haut", "Autres objets des vendeurs"
local g = page()
check("titre et réserves", WFOHubFrame.pageTitle._text == "Récompenses JcJ" and WFOHubFrame.pageSub._text:find("15559 honneur", 1, true) and WFOHubFrame.pageSub._text:find("Arathi 30", 1, true) ~= nil, WFOHubFrame.pageSub._text)
check("achetables, à compléter, rang plus haut", g[NOW] and g[SOON] and g[LATER] and true or false, (g[NOW] and #g[NOW] or 0) .. " / " .. (g[SOON] and #g[SOON] or 0) .. " / " .. (g[LATER] and #g[LATER] or 0))
local bad, wear = 0, 0
for _, r in ipairs(g[NOW] or {}) do local d = ns.DBItem(r.id); if not ns.PvPCanBuy(d) or ns:PvPRankRequired(d) > 10 then bad = bad + 1 end end
for _, l in ipairs({ g[NOW] or {}, g[SOON] or {}, g[LATER] or {} }) do for _, r in ipairs(l) do if not ns:CanWear(ns.DBItem(r.id), 60) then wear = wear + 1 end end end
check("« maintenant » : assez d'honneur, de marques et de rang", bad == 0, bad)
check("seulement ce que ta classe porte", wear == 0, wear)
check("le prix est sur la ligne", g[NOW] and g[NOW][1].sub:find("honneur", 1, true) ~= nil, g[NOW] and g[NOW][1].sub)
check("autres objets du vendeur : la monture, à ta portée", g[OTHER] and g[OTHER][1].id == 29466 and g[OTHER][1].right == "à ta portée")
honor = 0
g = page()
check("sans honneur : plus rien d'achetable", g[NOW] == nil and g[SOON] ~= nil)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
