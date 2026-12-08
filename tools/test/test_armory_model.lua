-- Vue armurerie : personnage en entier (cadre en hauteur, la caméra du jeu suit la largeur du cadre), caméra
-- d'origine remise à chaque réouverture (le gros plan d'un coup de molette ne reste plus)
dofile("tools/test/wowmock.lua")
-- Tailles posées sur les cadres (le simulateur ne les garde pas)
MockFrame.SetSize = function(self, w, h) rawset(self, "_w", w); rawset(self, "_h", h); return self end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

ns.db.armoryView = nil -- par défaut : vue armurerie
ns:ShowHub("gear")
local m = WFOHubFrame.armory.model
print("  cadre du personnage :", m._w, "x", m._h)
check("cadre en hauteur (largeur ≤ 65 % de la hauteur)", m._w and m._h and m._h > 200 and m._w <= m._h * 0.65)

-- Appels de caméra, dans l'ordre
local log = {}
for _, k in ipairs({ "SetUnit", "RefreshCamera", "SetPortraitZoom", "SetFacing" }) do
  rawset(m, k, function(_, v) log[#log + 1] = k .. (v ~= nil and ("(" .. tostring(v) .. ")") or "") end)
end
local function seq() return table.concat(log, " ") end

-- Zoom laissé par un coup de molette, puis fenêtre refermée et rouverte
m.zoom, m.facing = 0.3, 1.2
WFOHubFrame:Hide()
log = {}
ns:ShowHub("gear")
print("  réouverture :", seq())
check("réouverture : caméra d'origine (SetUnit puis RefreshCamera), de face, sans gros plan",
  seq():find("SetUnit%(player%) RefreshCamera SetFacing%(0%)") ~= nil and not seq():find("SetPortraitZoom", 1, true) and m.zoom == 0)

-- Molette : gros plan demandé, puis retour à la vue de départ
log = {}
m._scripts.OnMouseWheel(m, 1)
check("molette vers l'avant : gros plan", seq() == "SetPortraitZoom(0.1)")
log = {}
m._scripts.OnMouseWheel(m, -1)
print("  molette arrière :", seq())
check("molette en arrière jusqu'à 0 : personnage entier (SetUnit puis RefreshCamera)", seq():find("^SetUnit%(player%) RefreshCamera") ~= nil)

-- Mise à jour de la page (équipement changé) sans zoom : jamais de gros plan
log = {}
ns:ShowHub("gear")
check("mise à jour sans zoom : pas de gros plan", not seq():find("SetPortraitZoom", 1, true) and seq():find("RefreshCamera", 1, true) ~= nil)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("ARMURERIE OK") end
