-- Taille de la fenêtre à la souris (21/12/2026, « redimensionnement hauteur en coin ») et vue d'ensemble des métiers.
dofile("tools/test/wowmock.lua")
MockFrame.SetHeight = function(self, h) rawset(self, "_h", h) end
MockFrame.SetScale = function(self, s) rawset(self, "_s", s) end
MockFrame.GetScale = function(self) return rawget(self, "_s") or 1 end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, i) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and i ~= nil) and (" · " .. tostring(i)) or "")); if not ok then fails = fails + 1 end end
UIParent.GetHeight = function() return 1080 end
UIParent.GetWidth = function() return 1920 end
UIParent.GetEffectiveScale = function() return 1 end
ns:ShowHub("home")
local hub = WFOHubFrame
local corner, bar = hub.grips[1], hub.grips[2]
local L, T, X, Y = 100, 1000, 0, 0
hub.GetLeft = function(s) return L / s:GetScale() end
hub.GetTop = function(s) return T / s:GetScale() end
GetCursorPosition = function() return X, Y end
local NOW = 5000
GetTime = function() return NOW end
local W = 1400
local function drag(g, dx, dy)
  NOW = NOW + 5
  local h, s = (ns._HubSize()), hub:GetScale()
  X, Y = L + W * s, T - h * s
  g._scripts.OnMouseDown(g, "LeftButton")
  X, Y = X + dx, Y + dy
  if ns._HubDrag then ns._HubDrag() end
  g._scripts.OnMouseUp(g, "LeftButton")
end
check("au départ : 774", (ns._HubSize()) == 774 and ns.db.hubHeight == nil)
check("au départ : 90 % de la taille d'avant, affichée 100 %", hub:GetScale() == 0.9 and hub.scaleText._text == "100 %", hub.scaleText._text)
drag(bar, 0, -108)
check("poignée du bas : plus haute, même taille", (ns._HubSize()) == 894 and ns.db.hubHeight == 894 and hub:GetScale() == 0.9 and hub._h == 894, ns._HubSize())
drag(bar, 0, 2000); check("jamais plus basse que 680", (ns._HubSize()) == 680, ns._HubSize())
drag(bar, 0, -2000); check("jamais plus haute que l'écran", (ns._HubSize()) == 1178, ns._HubSize())
drag(corner, -140, 0); check("coin : la taille suit la largeur", math.abs(hub:GetScale() - 0.8) < 0.011 and ns.db.hubScale == hub:GetScale(), hub:GetScale())
check("la place est gardée, le haut ne bouge pas", ns.db.hubPos[1] == "TOPLEFT" and math.abs(ns.db.hubPos[4] * hub:GetScale() - T) < 0.01)
for _, h in ipairs({ 680, 774, 1050 }) do
  ns.db.hubHeight = h; ns.db.hubScale = 1; hub:SetScale(1); ns._HubSetH(h)
  for _, p in ipairs({ "home", "gear", "sets", "craftsum", "recipes", "shop", "camp", "favor", "instances", "pvp", "g:pvp", "g:overview", "transmog", "settings:perso" }) do
    ns:ShowHub(p); RunTimers()
    local bad = (tostring(hub.free._text or "")):find("pas pu s'afficher", 1, true)
    if bad then check(p .. " à " .. h .. " px", false, hub.free._text) end
  end
  check("toutes les pages à " .. h .. " px", (ns._HubSize()) == h, ns._HubSize())
end
-- Double-clic : comme au départ
NOW = NOW + 5
corner._scripts.OnMouseUp(corner, "LeftButton"); NOW = NOW + 0.2; corner._scripts.OnMouseUp(corner, "LeftButton")
check("double-clic : taille de départ", (ns._HubSize()) == 774 and ns.db.hubHeight == nil and ns.db.hubScale == nil and hub:GetScale() == 0.9, ns._HubSize())

-- Vue d'ensemble des métiers
ns.MyProfessions = function() return { { name = "Forge", icon = 1, rank = 150, max = 225, skillLine = 164 } } end
ns:ShowHub("craftsum")
local v = ns._CraftHomeView
local function find(name) for _, c in ipairs(v.cards) do if c:IsShown() and c.name:GetText() == name then return c end end end
check("tes métiers d'abord, avec ta compétence", v.cards[1].name:GetText() == "Forge" and v.cards[1].sub:GetText():find("150/225", 1, true) ~= nil, v.cards[1].sub:GetText())
local n = 0; for _, c in ipairs(v.cards) do if c:IsShown() then n = n + 1 end end
check("douze métiers (le tien une seule fois), campement et faveur", n == 14, n)
find("Couture"):GetScript("OnClick")(find("Couture"))
check("clic : les recettes du métier, sa ligne allumée à gauche", hub.page == "profs" and hub.navButtons["recipes:197"].bar:IsShown() and not v:IsShown())
ns:ShowHub("camp"); check("campement : sa ligne", hub.profView == "camp" and hub.navButtons.learn.bar:IsShown())
ns:ShowHub("favor"); check("faveur : sa ligne", hub.profSrc == "favor" and hub.navButtons.learn.bar:IsShown())
ns:ShowHub("learn"); check("à apprendre : la liste ordinaire", not hub.profView and not hub.profSrc and hub.navButtons.learn.bar:IsShown())
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) end
print("OK taille de la fenêtre")
