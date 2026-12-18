-- Modules de FORGEVER (18/12/2026) : JcJ, Hôtel des ventes et Guilde sont des addons à part, décochables dans la liste
-- du jeu. Décoché, un module ne charge rien : FORGEVER démarre, ses pages s'ouvrent, l'hôtel des ventes, les jets de
-- butin et les messages de la guilde passent sans erreur ; les entrées du module disparaissent.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local ERR = {}
geterrorhandler = function() return function(e) ERR[#ERR + 1] = tostring(e) end end
local function session(off)
  MODULES_OFF = off
  WFO_DB, ERR, EVENT_FRAMES = nil, {}, {}
  WFOHubFrame, WFOAuctionPanel, WFOAuctionTab = nil, nil, nil
  ns = LoadAddon("FORGEVER")
  local logged = {}
  local log = ns.LogError
  ns.LogError = function(self, msg, ...) logged[#logged + 1] = tostring(msg); if log then return log(self, msg, ...) end end
  FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
  local function try(label, fn) local ok, e = pcall(fn); if not ok then ERR[#ERR + 1] = label .. " : " .. tostring(e) end end
  for _, page in ipairs({ "home", "pvp", "guild", "g:members", "g:events", "g:pvp", "g:speed", "g:ach", "g:map", "settings:perso", "settings:guild" }) do
    try(page, function() ns:ShowHub(page); RunTimers() end)
  end
  AuctionHouseFrame = MockFrame.new("AuctionHouseFrame"); AuctionHouseFrame._shown = true
  try("hôtel des ventes", function() FireEvent("AUCTION_HOUSE_SHOW"); RunTimers(); FireEvent("AUCTION_HOUSE_CLOSED"); RunTimers() end)
  try("message de guilde", function() ns:OnGuildMessage("WFOG", "1~H~d^1^2589.1a.0", "GUILD", "Orizine-Hurlesang"); RunTimers() end)
  try("champ de bataille", function() FireEvent("UPDATE_BATTLEFIELD_STATUS", 1); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers() end)
  for _, e in ipairs(logged) do ERR[#ERR + 1] = "noté : " .. e end
  return ns
end
for _, case in ipairs({ { "tous cochés", nil }, { "JcJ décoché", { FORGEVER_JcJ = true } }, { "Hôtel des ventes décoché", { FORGEVER_HV = true } },
  { "Guilde décoché", { FORGEVER_Guilde = true } }, { "Hauts faits décoché", { FORGEVER_HautsFaits = true } },
  { "tous décochés", { FORGEVER_JcJ = true, FORGEVER_HV = true, FORGEVER_Guilde = true, FORGEVER_HautsFaits = true } } }) do
  local n = session(case[2])
  check(case[1] .. " : aucune erreur", #ERR == 0, table.concat(ERR, " | "))
  local off = case[2] or {}
  check(case[1] .. " : page JcJ là seulement avec son module", (n._Pvp ~= nil) == not off.FORGEVER_JcJ)
  check(case[1] .. " : onglet de l'hôtel des ventes là seulement avec son module", (WFOAuctionTab ~= nil) == not off.FORGEVER_HV)
  check(case[1] .. " : espace guilde là seulement avec son module", (n._GuildTabs ~= nil) == not off.FORGEVER_Guilde)
  check(case[1] .. " : hauts faits (et leur réglage) là seulement avec leur module", (n.ACHIEVEMENTS ~= nil) == not off.FORGEVER_HautsFaits
    and (n.ConfortRow("achievements") ~= nil) == not off.FORGEVER_HautsFaits)
  check(case[1] .. " : page des hauts faits seulement avec Guilde et Hauts faits", ((n._GuildTabs or {}).ach ~= nil) == (not off.FORGEVER_HautsFaits and not off.FORGEVER_Guilde))
end
MODULES_OFF = nil
-- Le zip de CurseForge emporte chaque module
local pkg = io.open(".pkgmeta"):read("a")
for _, m in ipairs(FORGEVER_MODULES) do check(m .. " dans le zip (.pkgmeta)", pkg:find("FORGEVER/" .. m .. ": " .. m, 1, true) ~= nil) end
print(fails == 0 and "OK" or "")
if fails > 0 then error(fails .. " échec(s)") end
