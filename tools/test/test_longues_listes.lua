-- Longues listes de la fenêtre (sets de transmo, objets…) : seules les lignes à l'écran existent, elles servent à nouveau
-- quand la liste défile, chacune garde les bonnes données, et une page sans liste n'en laisse aucune.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, got) print((ok and "OK     " or "ÉCHEC  ") .. label .. (ok and "" or " : " .. tostring(got))); if not ok then fails = fails + 1 end end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); for _ = 1, 5 do RunTimers() end

-- Hauteur pas encore donnée par le jeu : toute la liste, rien ne manque
ns:ShowHub("transmog")
local f = WFOHubFrame
local total = #f.list
check("hauteur inconnue : toutes les lignes (" .. total .. ")", total > 200 and #f.rows == total, #f.rows)

-- Fenêtre refaite comme en jeu : 560 de haut
WFOHubFrame = nil
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); for _ = 1, 5 do RunTimers() end
ns:ShowHub("home")
f = WFOHubFrame
local OFF, H = 0, 560
f.scroll.GetHeight = function() return H end
f.scroll.GetVerticalScroll = function() return OFF end
ns:ShowHub("transmog")
local function state()
  local seen, shown, wrong, missing = {}, 0, 0, 0
  for _, r in ipairs(f.rows) do
    if r._shown then
      shown = shown + 1
      if seen[r.at] or f.list[r.at] ~= r.data then wrong = wrong + 1 end
      seen[r.at] = true
    end
  end
  for i = 1, #f.list do if f.list.y[i] + f.list.h[i] > OFF and f.list.y[i] < OFF + H and not seen[i] then missing = missing + 1 end end
  return shown, wrong, missing
end
local shown, wrong, missing = state()
check("seulement les lignes à l'écran, et quelques-unes autour", shown < 30 and shown > 12, shown)
check("rien ne manque, rien en double", wrong == 0 and missing == 0, wrong .. " / " .. missing)
local worst, bad = 0, 0
for _, o in ipairs({ 40, 120, 900, 12000, 3, 500, 13000, 0 }) do
  OFF = o; ns._DrawRows()
  shown, wrong, missing = state()
  worst = math.max(worst, #f.rows); bad = bad + wrong + missing
end
check("défilement : les mêmes lignes resservent (" .. worst .. " créées en tout)", worst < 35, worst)
check("défilement : toujours les bonnes données", bad == 0, bad)
local l = f.list[2]
check("textes préparés pour une ligne montrée", l.sub ~= nil and l.late == nil)
check("pas pour une ligne jamais montrée", (function() for _, d in ipairs(f.list) do if d.late then return true end end end)())
OFF = 2000; ns._DrawRows()
local far = f.list[#f.list]
ns.ShowTransmogSet(far.key:match("^tmog:(.+)$"))
check("set demandé : choisi", f.selKey == far.key, f.selKey)
ns:ShowHub("settings")
local left = 0
for _, r in ipairs(f.rows) do if r._shown then left = left + 1 end end
OFF = 700; ns._DrawRows()
for _, r in ipairs(f.rows) do if r._shown then left = left + 1 end end
check("page sans liste : aucune ligne, même en défilant", left == 0 and f.list == false, left)
-- Butin des monstres d'un donjon : jamais compté comme un boss qui donne des Réaux
check("monstres d'une instance : pas de Réal de Terremine", ns:RealGives(0, 1583) == nil)
if fails > 0 then error(fails .. " échec(s)") end
