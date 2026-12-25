-- Personnage de la page Équipement : caméra d'origine remise à chaque réouverture (le gros plan d'un coup de
-- molette ne reste plus), molette pour zoomer puis revenir au personnage entier
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

ns:ShowHub("gear")
local m = WFOHubFrame.armory.model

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
check("page redessinée, rien de changé sur toi : personnage laissé tel quel", not seq():find("SetUnit", 1, true) and not seq():find("Camera", 1, true))
FireEvent("UNIT_MODEL_CHANGED", "player")
ns:ShowHub("gear")
check("mise à jour sans zoom : pas de gros plan", not seq():find("SetPortraitZoom", 1, true) and seq():find("RefreshCamera", 1, true) ~= nil)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("ARMURERIE OK") end
