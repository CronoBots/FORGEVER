-- Garde-fou (27/12/2026, « tout autre élément aussi sur la carte ? », « il faut un module map ») : tout fichier qui
-- dessine sur la carte du monde doit passer par le lien commun (ns.MapBridge, CarteOpenMap.lua) ou par l'outil commun
-- des points (ns.MapDots, Commun.lua), sinon son dessin manque quand la carte d'un seul tenant est à l'écran.
-- Un nouveau dessin de carte qui l'oublie fait échouer ce test.
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
-- Ceux qui touchent la carte sans y poser de point, avec la raison
local SAUF = {
  ["FORGEVER/CartePanneau.lua"] = "le panneau des réglages : une fenêtre, pas un point de carte",
  ["FORGEVER/ConfortExploration.lua"] = "zones inexplorées et niveau de la zone : le fond de la carte du jeu, que l'autre carte dessine elle-même",
  ["FORGEVER_JcJ/ChampAide.lua"] = "en champ de bataille : la carte montre le champ, pas le monde",
  ["FORGEVER/CarteOpenMap.lua"] = "le lien lui-même",
}
local function read(p) local f = io.open(p, "rb"); if not f then return nil end local s = f:read("a"); f:close(); return s end
dofile("tools/test/wowmock.lua") -- (pour la liste des modules)
local files = { "FORGEVER" }
for _, m in ipairs(FORGEVER_MODULES) do files[#files + 1] = m end
check("tous les modules sont parcourus", #files >= 12, #files)
local seen, bad, n = {}, {}, 0
for _, dir in ipairs(files) do
  local toc = read(dir .. "/" .. dir .. ".toc") or ""
  for line in toc:gmatch("[^\r\n]+") do
    local name = line:match("^([%w_]+%.lua)%s*$")
    local path = name and (dir .. "/" .. name)
    local s = path and read(path)
    if s and s:find("ScrollContainer", 1, true) then
      n = n + 1
      seen[path] = true
      local linked = s:find("ns.MapBridge", 1, true) or s:find("ns.MapDots(", 1, true)
      if not linked and not SAUF[path] then bad[#bad + 1] = path end
    end
  end
end
check("des fichiers de carte sont bien lus", n >= 10, n)
check("chaque dessin de carte passe par le lien commun", #bad == 0, table.concat(bad, ", "))
local stale = {}
for path in pairs(SAUF) do if path ~= "FORGEVER/CarteOpenMap.lua" and not seen[path] then stale[#stale + 1] = path end end
check("la liste des exceptions est à jour", #stale == 0, table.concat(stale, ", "))
-- Les deux fonctions communes existent
local link = read("FORGEVER/CarteOpenMap.lua") or ""
check("le lien offre zones() et watch()", link:find("function B.zones", 1, true) ~= nil and link:find("function B.watch", 1, true) ~= nil)
print(fails == 0 and "CARTE, UN SEUL CHEMIN : OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
