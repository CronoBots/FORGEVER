-- Vérification de la refonte du 01/01/2027 : chaque défaut trouvé à la relecture, pour qu'il ne revienne pas.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
ns:ShowHub("home"); RunTimers()
local hub, HX = WFOHubFrame, ns._HX or ns.HubEnv.HX
local function tab(k) local b = hub.tabButtons[k]; b._scripts.OnClick(b, "LeftButton") end
-- Ton prénom ramène toujours à l'accueil ; les autres onglets gardent leur dernière page
ns:ShowHub("bags"); ns:ShowHub("wish"); tab("home")
check("onglet à ton prénom : l'accueil", hub.page == "home", hub.page)
tab("gear"); check("Équipement : la dernière page ouverte", hub.page == "wish", hub.page)
-- « Les N autres métiers » se replie même quand l'un d'eux est affiché
local function line(k) for _, g in ipairs(ns._CraftLines()) do if g.key == k then return g end end end
local other; ns:ShowHub("craftsum")
hub.craftOthers = true
for _, g in ipairs(ns._CraftLines()) do if g.group == 3 and g.key ~= "more" then other = g end end
hub.craftOthers = nil; ns._CraftOpen(tonumber(other.key))
check("métier non appris affiché : le groupe s'ouvre", line("more").note == "–" and line(other.key))
line("more").click(); check("… et un clic le replie", line("more").note == "+" and not line(other.key) and line("more").on)
line("more").click(); check("… un autre le rouvre", line("more").note == "–")
-- Clic droit sur une ligne de l'hôtel des ventes : la page s'épingle
ns:ShowHub("ah"); local key
for k, b in pairs(hub.navButtons) do if k:find("^ah:") and b:IsShown() then key = b end end
ns.db.hubPins = ns.db.hubPins; local seen; local N = ns.Notice; ns.Notice = function(t) seen = t end
key._scripts.OnClick(key, "RightButton"); check("clic droit : épinglée", ns.isStr(seen) and seen:find("épinglée", 1, true), seen)
key._scripts.OnClick(key, "RightButton"); check("… et retirée", ns.isStr(seen) and seen:find("retirée", 1, true), seen); ns.Notice = N
-- L'accueil redessiné ne se cache pas (le personnage 3D se rechargerait)
ns:ShowHub("home"); RunTimers()
local hides, v = 0, hub.homeView; local H = v.Hide; v.Hide = function(...) hides = hides + 1; return H(...) end
ns:ShowHub("home"); ns:RefreshHubSoon("home"); RunTimers()
check("accueil redessiné : pas caché", hides == 0 and v:IsShown(), hides)
ns:ShowHub("gear"); check("autre page : caché", hides > 0 and not v:IsShown()); v.Hide = H
-- Talents : les explications qui parlent du PvP sont reconnues
local n, bad = 0, nil
for cls, trees in pairs(ns.TALENT_WHY) do for _, t in ipairs(trees) do for _, w in pairs(t) do
  if type(w) == "string" and w:find("PvP", 1, true) then n = n + 1; local ok, r = pcall(ns.TalentWhyContext, w, "group", 0, 5, 51, 0, false); if not ok or not tostring(r):find("PvP", 1, true) then bad = bad or (cls .. " : " .. w .. " → " .. tostring(r)) end end
end end end
check("talents de PvP dits comme tels (" .. n .. ")", n > 20 and bad == nil, bad)
-- « jcj », le mot d'avant, trouve toujours les pages PvP
local a, b = ns:FindAnything("jcj"), ns:FindAnything("pvp")
check("recherche « jcj » comme « pvp »", #a == #b and #a > 1, #a .. " / " .. #b)
if fails > 0 then error(fails .. " échec(s)") end
