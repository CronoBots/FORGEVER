-- Carte d'instance (rapport de guilde du 23/12/2026, 3.12.0 : « HubPerso.lua: attempt to concatenate a nil value ») :
-- dans le jeu, GetText rend nil quand le texte d'une ligne est vide. Raid fait cette semaine, sans « Nouveau » ni
-- territoire sous son nom : son état s'ajoutait à nil et la page Donjons et raids ne s'affichait plus.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
UnitFactionGroup = function() return "Horde", "Horde" end
C_Map.GetMapInfo = function(m) return { name = "Carte" .. m } end

-- Comme le jeu : texte vide → nil
local Fs = _G.MockFrame
local oldGet = Fs.GetText
Fs.GetText = function(self) local t = oldGet(self); if t == "" then return nil end return t end
-- Tous les raids faits cette semaine : chaque carte de raid a un état à écrire
local oldSave = ns.SaveOf
ns.SaveOf = function(_, _, r) if r then return { at = ns.ServerNow() + 3600 } end end

ns.db.errLog = {}
ns:ShowHub("home")
local hub = WFOHubFrame
hub.instSel = false; hub.query = nil; hub.instFilter = "all"; hub.instSort = false; hub.instOff = 0
ns.db.instFold, ns.db.instHidden, ns.db.instLayout = nil, nil, nil
local seen, raids = {}, 0
for off = 0, 60 do
  hub.instOff = off; ns:ShowHub("instances")
  for _, c in ipairs(hub.instView and hub.instView.cards or {}) do
    if c._shown and c.zid and not seen[c.zid] then
      seen[c.zid] = clean(c.new._text)
      if seen[c.zid]:find("Fait", 1, true) then raids = raids + 1 end
    end
  end
end
local errs = {}
for m in pairs(ns.db.errLog or {}) do if m:find("HubPerso", 1, true) or m:find("concatenate", 1, true) then errs[#errs + 1] = m end end
check("page Donjons et raids : aucune erreur avec un texte vide rendu nil", #errs == 0, errs[1])
check("cartes de raid : « Fait · libre dans … » écrit sous le nom", raids > 0, raids)

Fs.GetText = oldGet; ns.SaveOf = oldSave
if fails > 0 then print("ÉCHEC : " .. fails) os.exit(1) end
print("Tout est bon")
