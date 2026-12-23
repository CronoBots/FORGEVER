-- La fiche en tête des pages (23/12/2026, « je veux cette qualité pour tous les onglets ») : où tu en es, puis quoi faire
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
WFO_DB = { optsV = 10, usageMode = "all" }
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (v ~= nil and ("  · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local ns = LoadAddon("FORGEVER"); FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
ns:ShowHub("home"); RunTimers()
local hub = WFOHubFrame
ns:SetConfort("achievements", true)
ns.GuildProfessions = function() return { { name = "Autre-Hurlesang", n = "Forge", r = 210 }, { name = "Autre-Hurlesang", n = "Minage", r = 300 } } end
ns.DungeonRanking = function() return { { name = "Stratholme", list = { { name = "Autre-Hurlesang", s = 1800 }, { name = "Drakotan-Hurlesang", s = 1950, me = true } } } } end
-- Une guilde, une sortie à venir, un journal de banque
local g, now = ns:GuildDB(), time()
g.events = { e1 = { id = "e1", raid = "Zul'Gurub", date = now + 90000, by = "Autre-Hurlesang", signups = { ["Autre-Hurlesang"] = { st = "Y", role = "T" } } } }
local bank = ns:GBank(); bank.log = { { kind = "deposit", who = "Autre-Hurlesang", item = 2589, qty = 20, t = now - 3600 } }
ns:Wishlist()[252605] = true; ns:Wishlist()[272594] = true
for _, k in ipairs({ "sets", "wish", "trainer", "chars", "saves", "attune", "reals", "books", "cquests", "reps", "g:gear", "g:att", "lookup", "upcoming", "bags", "ah", "crates", "g:events", "g:artisans", "g:classes", "g:specs", "g:banklog", "g:speed", "g:me", "g:ach" }) do
  if k == "lookup" then ns._LookFilters.slot = "head" elseif k == "bags" then hub.bagView = "chars" end
  ns:ShowHub(k); RunTimers()
  if hub.detailShown then -- (à côté du panneau de détail : la largeur de la liste, sans la partie droite)
    check(k .. " : la fiche laisse la place au détail", not ns._HeroFrame.side:IsShown())
  end
  local H = ns._HeroFrame
  local shown = H and H:IsShown()
  local title, n = shown and tostring(H.title:GetText()) or "", 0
  for _, r in ipairs(shown and H.side.rows or {}) do if r:IsShown() then n = n + 1 end end
  check(k .. " : la fiche, avec un titre et de quoi faire", shown and title ~= "" and (n > 0 or tostring(H.side.none:GetText()) ~= ""), title .. " · " .. n)
  -- Un clic sur chaque ligne de droite : jamais d'erreur
  for i = 1, 3 do
    local r = shown and H.side.rows[i]
    if r and r:IsShown() then
      local ok, e = pcall(r._scripts.OnClick, r); RunTimers()
      if not ok then check(k .. " : clic sur la ligne " .. i, false, e) end
      ns:ShowHub(k); RunTimers()
      ok, e = pcall(function() local x = H.side.rows[i]; if x:IsShown() then x._scripts.OnEnter(x); x._scripts.OnLeave(x) end end)
      if not ok then check(k .. " : survol de la ligne " .. i, false, e) end
    end
  end
end
for _, k in ipairs({ "upgrades", "pvp", "g:members", "home" }) do
  ns:ShowHub(k); RunTimers(); check(k .. " : pas de fiche d'une autre page", not ns._HeroFrame:IsShown())
end
ns:ShowHub("attune"); RunTimers(); local r = ns._HeroFrame.side.rows[1]
r._scripts.OnClick(r); local open = false; for _, v in pairs(hub.attOpen) do open = open or v end
check("harmonisations : un clic ouvre la chaîne", open)
wipe(ns:Wishlist()); ns:ShowHub("wish"); RunTimers(); check("souhaits vides : la page explique, sans fiche", not ns._HeroFrame:IsShown())
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
