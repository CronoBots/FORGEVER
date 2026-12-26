-- Réputations rangées dans le module « Quêtes et réputations » (26/12/2026 : « il faut grouper le module quête et
-- réputation »). Module décoché dans la liste des addons du jeu : FORGEVER marche, sans la page ni sa tuile d'accueil.
local fails = 0
local function check(name, ok, got)
  if not ok then fails = fails + 1; print("ÉCHEC  " .. name .. (got ~= nil and (" · " .. tostring(got)) or "")) end
end
-- 1) rangement : les quatre fichiers sont dans le module, plus dans FORGEVER
local function lines(path) local t = {}; for l in io.lines(path) do t[(l:gsub("\r", ""))] = true end return t end
local core, mod = lines("FORGEVER/FORGEVER.toc"), lines("FORGEVER_Quetes/FORGEVER_Quetes.toc")
for _, f in ipairs({ "ReputationsData.lua", "ReputationsGuideData.lua", "ReputationsOuData.lua", "HubReputations.lua" }) do
  check(f .. " : chargé par le module, pas par FORGEVER", mod[f] and not core[f])
  local h = io.open("FORGEVER_Quetes/" .. f); check(f .. " : dans le dossier du module", h ~= nil); if h then h:close() end
end
check("le module s'appelle « Quêtes et réputations »", mod["## Title-frFR: FORGEVER : Quêtes et réputations"])
-- 2) module décoché
MODULES_OFF = { FORGEVER_Quetes = true }
dofile("tools/test/test_drakotan.lua")
check("décoché : pas de données de réputation", ns.REP_CATALOG == nil and ns.REP_GUIDE == nil and ns.RepCatalog == nil)
check("décoché : la page Réputations n'est pas proposée", ns.PageOn("reps") == false)
local ok, err = pcall(function()
  ns:ShowHub("home"); RunTimers()
  ns:ShowHub("chars"); RunTimers()
  ns:ShowHub("reps"); RunTimers()
end)
check("décoché : l'accueil et les pages s'ouvrent sans erreur", ok, err)
check("décoché : demander la page Réputations ne l'ouvre pas", WFOHubFrame.page ~= "reps", WFOHubFrame.page)
local tile = false
for _, t in ipairs(ns._HomeStats()) do if t.key == "stat:rep" then tile = true end end
check("décoché : pas de tuile Réputation à l'accueil", not tile)
check("décoché : un PNJ inconnu du reste ne casse rien", pcall(ns.RecipeNpc, 3144))
if fails == 0 then print("OK réputations dans le module Quêtes") else print("ÉCHEC " .. fails .. " vérification(s)") end
