-- Ouvre chaque page de la fenêtre FORGEVER dans le rendu virtuel et l'écrit en HTML (tools/rendu/sortie/)
-- Lancer : python tools/test/runlua.py tools/rendu/pages.lua
dofile("tools/rendu/moteur.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan", surname = "Hurlesang" }
WFO_DB = { optsV = 10, usageMode = "all" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
-- RENDU_SETUP : fichier Lua lancé avant les pages (données d'exemple : parties notées, etc.)
if os.getenv("RENDU_SETUP") then RENDU_NS = ns; dofile(os.getenv("RENDU_SETUP")); RunTimers() end
local OUT = os.getenv("RENDU_OUT") or "tools/rendu/sortie"
if package.config:sub(1, 1) == "\\" then os.execute('mkdir "' .. OUT:gsub("/", "\\") .. '" 2>nul')
else os.execute('mkdir -p "' .. OUT .. '"') end
local PAGES = os.getenv("RENDU_PAGES")
local list = {}
if PAGES == "reglages" then for _, c in ipairs(ns.CONFORT_CATS) do list[#list + 1] = "set:" .. c.key end
elseif PAGES then for p in PAGES:gmatch("[^,]+") do list[#list + 1] = p end
else list = { "home", "gear", "sets", "transmog", "talents", "trainer", "upgrades", "wish", "upcoming", "lookup", "bags", "ah",
  "instances", "pvp", "profs", "learn", "chars", "settings:perso" } end
local done = {}
for _, p in ipairs(list) do
  local ok, err = pcall(function()
    if p:sub(1, 4) == "set:" then ns:ShowSettings(p:sub(5)) else ns:ShowHub(p) end
    RunTimers()
  end)
  local f = WFOHubFrame
  local name = p:gsub("[:/]", "_")
  if ok and f then
    local ok2, err2 = pcall(Rendu, f, OUT .. "/" .. name .. ".html", "FORGEVER · " .. p, f)
    done[#done + 1] = name .. (ok2 and "" or (" (rendu : " .. tostring(err2) .. ")"))
    for _, x in ipairs(ok2 and RENDU_ISSUES or {}) do done[#done + 1] = "   " .. x end
  else done[#done + 1] = name .. " (erreur : " .. tostring(err) .. ")" end
end
print(table.concat(done, "\n"))
