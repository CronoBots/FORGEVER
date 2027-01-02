-- FORGEVER — Une capture de chaque page (23/12/2026, « une capture automatique sur mon PC de toutes les pages, afin de
-- l'optimiser au mieux »). « /wfo captures » ouvre les pages une à une et demande au jeu sa propre capture d'écran ; les
-- images restent sur le PC, dans le dossier Screenshots du jeu. Rien n'est envoyé. S'arrête en combat, si la fenêtre est
-- fermée ou en retapant la commande. L'ordre et l'heure de chaque page : WFO_DB.pageShots ; les pages sautées parce
-- qu'identiques à une autre : WFO_DB.pageShotsSame.
local _, ns = ...
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local WAIT = 2.5          -- le temps que les images et les personnages 3D arrivent
local todo, seen, back, turn = nil, {}, nil, 0
local signs, same = {}, 0 -- ce que chaque page photographiée écrivait, et le nombre de pages identiques sautées
local ev = CreateFrame("Frame")
local nextPage

local function stop(why)
  local n = #(ns.db.pageShots or {})
  todo = nil; turn = turn + 1
  ev:UnregisterAllEvents()
  if hub then hub.attView = "tree" end
  if hub and hub:IsShown() and back then ns:ShowHub(back) end
  local skipped = same > 0 and ns.FrEn(" " .. same .. (same > 1 and " pages identiques à une autre sautées." or " page identique à une autre sautée."),
    " " .. same .. (same > 1 and " pages identical to another skipped." or " page identical to another skipped.")) or ""
  ns.Print(why or (ns.FrEn(n .. " captures prises, dans le dossier Screenshots du jeu.", n .. " screenshots taken, in the game's Screenshots folder.") .. skipped))
end

-- Deux pages identiques (27/12/2026, « fais cela aussi, ça doit être parfait » : dans BiS, « Ma spé », la classe et sa
-- première spé donnent la même page) : tout ce que la fenêtre écrit, bout à bout. Même texte partout, menu de gauche
-- compris : même image, une seule capture. Au moindre doute (lecture refusée, texte protégé, presque rien d'écrit,
-- trop de texte), pas de signature : la page est photographiée. Une page dont le texte bouge (discussion de guilde,
-- compte à rebours) n'est jamais prise pour une autre.
local function texts(f, out, depth, done)
  if depth > 16 or done[f] then return end
  done[f] = true
  if not f:IsShown() then return end
  for _, r in ipairs({ f:GetRegions() }) do
    if type(r) == "table" and not done[r] then
      done[r] = true
      if r:GetObjectType() == "FontString" and r:IsShown() then
        local t = r:GetText()
        if issecretvalue and issecretvalue(t) then error("secret") end
        if type(t) == "string" and t ~= "" then out[#out + 1] = t end
      end
    end
  end
  if #out > 6000 then error("trop") end
  for _, c in ipairs({ f:GetChildren() }) do
    if type(c) == "table" then texts(c, out, depth + 1, done) end
  end
end
function ns._ShotSign()
  local out = {}
  if not pcall(texts, hub, out, 1, {}) or #out < 5 then return nil end
  return table.concat(out, "\n")
end
-- (les familiers se rouvrent là où on les a laissés : « Familles » passait pour une page déjà prise)
local function add(at, key, open)
  if seen[key] then return at end
  seen[key] = true
  table.insert(todo, at, { key = key, open = open or key == "pets" and ns._PetHome or key == "attune" and function() hub.attView = "tree"; ns:ShowHub("attune") end or function() ns:ShowHub(key) end })
  return at + 1
end
-- Les lignes de gauche que la page ouverte vient de montrer (ses parties), et ses autres vues : juste après elle
local function more(key)
  local at = 1
  for _, k in ipairs(hub.topNav and hub.topNav.kids or {}) do
    at = add(at, k, function()
      local b = hub.navButtons[k]
      local fn = b and b:GetScript("OnClick")
      if fn then fn(b, "LeftButton") else ns:ShowHub(k) end
    end)
  end
  if key == "settings" and ns._SettingsRow then
    for i, b in ipairs(ns._SettingsRow()) do at = add(at, "settings:" .. i, function() b:GetScript("OnClick")(b, "LeftButton") end) end
  end
  -- (accès aux raids : ses quatre vues, l'arbre d'abord)
  if key == "attune" then
    for _, v in ipairs({ "left", "chars", "group" }) do at = add(at, "attune:" .. v, function() hub.attView, hub.attAsked = v, false; ns:ShowHub("attune") end) end
  end
  for _, v in ipairs(HX.VIEWS[key] or {}) do if v[1] ~= key and ns.PageOn(v[1]) then at = add(at, v[1]) end end
end
local function shot(x)
  if not todo then return end
  if not hub:IsShown() then return stop(ns.FrEn("Captures arrêtées : fenêtre fermée.", "Screenshots stopped: window closed.")) end
  GameTooltip:Hide()
  local sign = ns._ShotSign()
  if sign and signs[sign] then
    same = same + 1
    ns.db.pageShotsSame[#ns.db.pageShotsSame + 1] = { x.key, signs[sign] } -- (la page sautée, et celle qui la montre déjà)
    return nextPage()
  end
  if sign then signs[sign] = x.key end
  ns.db.pageShots[#ns.db.pageShots + 1] = { x.key, date("%H:%M:%S") }
  turn = turn + 1
  local mine = turn
  if not pcall(Screenshot) then return stop(ns.FrEn("Le jeu refuse la capture d'écran.", "The game refuses the screenshot.")) end
  -- (le jeu dit quand l'image est écrite ; sans réponse, on continue)
  C_Timer.After(4, function() if turn == mine then nextPage() end end)
end
nextPage = function()
  turn = turn + 1
  if not todo then return end
  local x = table.remove(todo, 1)
  if not x then return stop() end
  local ok, err = pcall(x.open)
  if not ok then
    if ns.LogError then pcall(ns.LogError, ns, err) end
    return nextPage()
  end
  more(x.key)
  C_Timer.After(WAIT, function() shot(x) end)
end
ev:SetScript("OnEvent", function(_, e)
  if not todo then return end
  if e == "PLAYER_REGEN_DISABLED" then return stop(ns.FrEn("Captures arrêtées : combat.", "Screenshots stopped: combat.")) end
  local mine = turn
  C_Timer.After(0.3, function() if turn == mine then nextPage() end end)
end)

function ns.PageShots()
  if todo then return stop(ns.FrEn("Captures arrêtées.", "Screenshots stopped.")) end
  if type(Screenshot) ~= "function" then return ns.Print(ns.FrEn("Le jeu ne permet pas la capture d'écran ici.", "The game does not allow screenshots here.")) end
  if InCombatLockdown and InCombatLockdown() then return ns.Print(ns.FrEn("Pas en combat.", "Not in combat.")) end
  ns:ShowHub("home")
  back = "home"
  todo, seen, ns.db.pageShots = {}, {}, {}
  signs, same, ns.db.pageShotsSame = {}, 0, {}
  for _, e in ipairs({ "SCREENSHOT_SUCCEEDED", "SCREENSHOT_FAILED", "PLAYER_REGEN_DISABLED" }) do pcall(ev.RegisterEvent, ev, e) end
  for _, s in ipairs(HX.subjects()) do
    for _, k in ipairs((HX.pagesOf(s))) do if not HX.isMark(k) then add(#todo + 1, k) end end
  end
  add(#todo + 1, "settings")
  nextPage()
end
