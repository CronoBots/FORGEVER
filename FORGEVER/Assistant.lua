-- FORGEVER — Réglages guidés : quelques écrans pour choisir tes aides une à une. Ouverts une fois après la fenêtre de
-- bienvenue (première installation), puis quand tu veux (Réglages › Général, /wfo assistant). Rien n'est coché
-- d'avance : tout reste coupé tant que tu ne l'allumes pas. Chaque case change le réglage tout de suite, le même que
-- dans Réglages. Les aides d'une partie de l'addon que tu n'utilises pas (choix d'utilisation), ou qui ne concernent
-- pas ce personnage (familier d'un non-chasseur), ne sont pas proposées.
local _, ns = ...

local PAGES = {
  { title = "Butin et marchands", keys = { "quickLoot", "sellJunk", "autoRepair", "bagView", "bagsFull", "lootToast", "nodeGlow" } },
  { title = "Quêtes et carte", keys = { "questTarget", "questMarks", "questAreas", "questReward", "arrow", "mapLandmarks", "mapFog", "questXP" } },
  { title = "Champs de bataille", keys = { "bgHelper", "bgStats", "honorCap" } },
  { title = "Équipement et infobulles", keys = { "tooltip", "bagArrows", "charSheet", "itemCounts", "npcLoot", "durability" } },
  { title = "Donjons et rappels", keys = { "dungeonWindow", "bossAlert", "buffReminder", "trainerAlert", "petAlert", "bookAlert" } },
  { title = "Écran et discussion", keys = { "infoBar", "cameraZoom", "copyChat", "chatHistory", "hideErrors", "classColors" } },
}
ns._SETUP_PAGES = PAGES -- (tests)

-- Réglages d'une page qu'on peut proposer ici : un interrupteur simple, présent, pas caché pour ce personnage
local function rowsOf(page)
  local out = {}
  for _, k in ipairs(page.keys) do
    local r = ns.ConfortRow and ns.ConfortRow(k)
    local hidden = false
    if r and r.hide then local ok, h = pcall(r.hide); hidden = not ok or h end
    if r and r.label and not r.kind and not r.parent and not hidden then out[#out + 1] = r end
  end
  return out
end
-- Icône d'un réglage : celle de son sujet dans Réglages
local function catIcon(key)
  local icons = {}
  for _, c in ipairs(ns.CONFORT_CATS or {}) do icons[c.key] = c.icon end
  for _, g in ipairs(ns.CONFORT_ROWS or {}) do
    for _, r in ipairs(g.rows) do if r.key == key then return icons[g.cat] or "Interface\\Icons\\INV_Misc_Gear_01" end end
  end
  return "Interface\\Icons\\INV_Misc_Gear_01"
end
local function pages()
  local out = {}
  for _, p in ipairs(PAGES) do
    local rows = rowsOf(p)
    if #rows > 0 then out[#out + 1] = { title = p.title, rows = rows } end
  end
  return out
end

local win, step, list, turned
local function on(r) local v = ns:Confort(r.key); return v ~= nil and v ~= false and v ~= 0 and v ~= "off" end
local function finish()
  if win then win:Hide() end
  local n = 0
  for k in pairs(turned or {}) do local r = ns.ConfortRow(k); if r and on(r) then n = n + 1 end end
  if n == 0 then
    ns.Notice(ns.FrEn("Rien n'est allumé : tout reste coupé. Tout se trouve dans Réglages.", "Nothing turned on: everything stays off. It is all in Settings."))
  elseif n == 1 then
    ns.Notice(ns.FrEn("Réglages guidés : une aide allumée. Tout se change dans Réglages.", "Guided setup: one helper turned on. Everything can be changed in Settings."))
  else
    ns.Notice(string.format(ns.FrEn("Réglages guidés : %d aides allumées. Tout se change dans Réglages.",
      "Guided setup: %d helpers turned on. Everything can be changed in Settings."), n))
  end
end

local redraw
local function build()
  local E = ns.HubEnv
  win = ns.ToolWindow("FORGEVERSetupGuide", "Réglages guidés", 520, 64, 6, function() redraw() end)
  win.back = E.makeButton(win, "Retour", 96, 26, function() step = math.max(1, step - 1); redraw() end, "secondary")
  win.back:SetPoint("BOTTOMLEFT", 14, 12)
  win.next = E.makeButton(win, "Suivant", 120, 26, function()
    if step >= #list then finish() else step = step + 1; win.off = 0; redraw() end
  end, "primary")
  win.next:SetPoint("BOTTOMRIGHT", -14, 12)
  win.step = E.text(win, "GameFontHighlightSmall", 11); win.step:SetPoint("BOTTOM", 0, 19)
end

function redraw()
  if not (win and win:IsShown()) then return end
  local E, p = ns.HubEnv, list[step]
  win.title:SetText(ns.Tr("Réglages guidés") .. " · " .. ns.Tr(p.title))
  win.hint:SetText("Coche ce qui te sert, rien n'est allumé sans toi. Survole une ligne pour le détail.")
  win:List(p.rows, function(row, r)
    row:Fill(r, { check = on(r), icon = r.icon or catIcon(r.key), name = ns.Tr(r.label), tip = r.desc and ns.Tr(r.desc) or nil,
      click = function()
        local want = not on(r)
        if ns:SetConfort(r.key, want) and want then turned[r.key] = true end
        redraw()
      end })
  end, "", 44)
  win.back:SetShown(step > 1)
  win.next.text:SetText(ns.Tr(step >= #list and "Terminer" or "Suivant")); win.next:Restyle(); win.back:Restyle()
  win.step:SetText(string.format(ns.FrEn("Étape %d sur %d", "Step %d of %d"), step, #list))
  win.step:SetTextColor(E.rgb(E.skin().muted))
end

function ns:ShowSetupGuide()
  if InCombatLockdown and InCombatLockdown() then ns.Notice("Les réglages guidés s'ouvrent hors combat.") return end
  if not (ns.HubEnv and ns.ToolWindow and ns.ConfortRow) then return end
  if ns.db then ns.db.setupGuideDue = nil end
  list = pages()
  if #list == 0 then ns.Notice("Aucune aide à régler pour ce que tu utilises.") return end
  if not win then build() end
  step, turned, win.off = 1, {}, 0
  win:Show()
  redraw()
end
ns._SetupGuideWindow = function() return win end -- (tests)

-- Première installation : après le choix d'utilisation (Usage.lua pose setupGuideDue), une fois, un peu après la
-- connexion (le choix a pu demander de recharger l'interface)
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
  if ns.db and ns.db.setupGuideDue and C_Timer then
    C_Timer.After(6, function() if ns.db and ns.db.setupGuideDue then pcall(ns.ShowSetupGuide, ns) end end)
  end
end)
