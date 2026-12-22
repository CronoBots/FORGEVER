-- Familiers, fiche à droite : le modèle 3D même quand la scène du jeu refuse (capture du 22/12/2026)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local models, oCF = {}, CreateFrame
CreateFrame = function(kind, ...)
  local f = oCF(kind, ...)
  if kind == "PlayerModel" then models[#models + 1] = f; rawset(f, "SetDisplayInfo", function(s, id) rawset(s, "_disp", id) end) end
  return f
end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (v ~= nil and ("  · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
ns.SetScenePet = function() return nil end
ns:ShowHub("pets"); RunTimers()
local v = ns._EXTRA_VIEWS.petSheet
local m; for _, x in ipairs(models) do if rawget(x, "_disp") then m = x end end
check("scène refusée : le modèle simple charge l'apparence", m ~= nil and m._disp > 0, m and m._disp)
check("portrait en attendant", v.big:IsShown() and ns.db.pet3D == "portrait")
if m then m._scripts.OnModelLoaded(m) end
check("modèle arrivé : il remplace le portrait", m and m:IsShown() and not v.big:IsShown() and ns.db.pet3D == "modele")
ns.SetScenePet = function() return {} end
v.shown3D = false; ns:ShowHub("pets"); RunTimers()
check("scène acceptée : elle seule", v.scene:IsShown() and not v.big:IsShown() and not (m and m:IsShown()))
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
