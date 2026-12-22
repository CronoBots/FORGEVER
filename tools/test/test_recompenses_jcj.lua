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
local OTHER = "Autres objets des vendeurs"
local function rank(g, r) for h, l in pairs(g) do if h:find("^Rang " .. r .. " ") then return l, h end end end
local g = page()
check("titre et réserves", WFOHubFrame.pageTitle._text == "Récompenses JcJ" and WFOHubFrame.pageSub._text:find("15559 honneur", 1, true) and WFOHubFrame.pageSub._text:find("Arathi 30", 1, true) ~= nil, WFOHubFrame.pageSub._text)
local heads = {}
for _, r in ipairs(WFOHubFrame.list) do if r.header and r.header:find("^Rang") then heads[#heads + 1] = tonumber(r.header:match("%d+")) end end
check("un titre par rang, du plus haut au plus bas", table.concat(heads, " ") == "14 13 12 10 9 8 4 3" or table.concat(heads, " ") == "14 13 12 10 9 8 4 3 2", table.concat(heads, " "))
local r13, h13 = rank(g, 13)
local _, h10 = rank(g, 10)
check("rang 13 : les sceaux de tête et de torse d'abord, puis les pièces", r13[1].id == 275238 and r13[2].id == 275241 and r13[1].sub:find("2650", 1, true) and r13[3] ~= nil)
check("rang atteint ou non", h10:find("atteint", 1, true) and not h13:find("atteint", 1, true), h10)
local bad, wear, near = 0, 0, 0
for h, l in pairs(g) do
  for _, r in ipairs(l) do
    local d = r.id and ns.DBItem(r.id)
    if d and h ~= OTHER then
      if r.right == "à ta portée" then near = near + 1; if not ns.PvPCanBuy(d) or ns:PvPRankRequired(d) > 10 then bad = bad + 1 end end
      if not ns:CanWear(d, 60) then wear = wear + 1 end
    end
  end
end
check("« à ta portée » : assez d'honneur, de marques et de rang", bad == 0 and near > 0, near)
check("seulement ce que ta classe porte", wear == 0, wear)
check("autres objets du vendeur : la monture, à ta portée", g[OTHER] and g[OTHER][1].id == 29466 and g[OTHER][1].right == "à ta portée")
-- En tête : ce qu'il reste à réunir pour l'armure épique et les armes choisies
local goal = g["Ce qu'il te reste à réunir"]
check("armure épique : 0/8, tout le prix", goal and goal[1].right == "0/8" and goal[1].sub:find("60291 honneur", 1, true), goal and goal[1].sub)
check("aucune arme choisie : comment faire", goal[2].sub:find("Clic droit", 1, true))
ns:Wishlist()[272594] = true; bag[272531] = 1; g = page(); goal = g["Ce qu'il te reste à réunir"]
check("arme choisie : son prix ; casque épique eu : 1/8", goal[2].right == "1" and goal[2].sub:find("10 marques Sombrelances", 1, true) and goal[1].right == "1/8", goal[2].sub)
goal[2].onClick(); g = {}
for _, r in ipairs(WFOHubFrame.list) do if r.header then g[#g + 1] = r.header end end
check("clic : les armes du rang 14 seulement", g[1]:find("^Rang 14") and (g[2] == nil or not g[2]:find("^Rang")), table.concat(g, " / "))
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
