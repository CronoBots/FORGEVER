-- Menu du haut (01/01/2027) : portrait devant le prénom, icône de classe devant la classe, rien devant les autres ; se coupe
dofile("tools/test/wowmock.lua")
local fails = 0
local function check(l, ok, e) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and e ~= nil) and (" : " .. tostring(e)) or "")); if not ok then fails = fails + 1 end end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local faces = 0
SetPortraitTexture = function(tex, unit) if unit == "player" then faces = faces + 1 end end
WFO_DB = { usageMode = "all" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
-- (le simulateur ne rend ni les images ni les tailles : elles sont notées au passage)
local setTex, setSize = MockFrame.SetTexture, MockFrame.SetSize
MockFrame.SetTexture = function(self, x) rawset(self, "_img", x); if setTex then return setTex(self, x) end end
MockFrame.SetSize = function(self, w, h) rawset(self, "_w", w); if setSize then return setSize(self, w, h) end end
ns:ShowHub("home"); RunTimers()
local function tabs() local o = {}; for _, b in ipairs(WFOHubFrame.tabRow) do o[b.subject[1]] = b end return o end
local function pic(b) local p = rawget(b, "pic"); return p and p:IsShown() and p or nil end
local t = tabs()
check("portrait devant ton prénom", pic(t.home) ~= nil and faces > 0)
check("icône devant ta classe", pic(t.class) ~= nil and tostring(pic(t.class).face._img):find("ClassIcon_Hunter", 1, true) ~= nil, pic(t.class) and pic(t.class).face._img)
local others = 0
for k, b in pairs(t) do if k ~= "home" and k ~= "class" and pic(b) then others = others + 1 end end
check("les autres onglets restent en texte", others == 0, others)
local w = t.home._w
ns:SetConfort("tabIcons", false); RunTimers()
t = tabs()
check("coupé : plus d'image, et l'onglet reprend sa largeur", not pic(t.home) and not pic(t.class) and t.home._w == w - 33, tostring(t.home._w) .. " / " .. tostring(w))
ns:SetConfort("tabIcons", true); RunTimers()
check("rallumé : les deux reviennent", pic(tabs().home) ~= nil and pic(tabs().class) ~= nil)
SetPortraitTexture = nil
check("portrait absent du jeu : le logo, sans erreur", pcall(ns._HubLook))
if fails > 0 then os.exit(1) end
print("MENU PORTRAIT OK")
