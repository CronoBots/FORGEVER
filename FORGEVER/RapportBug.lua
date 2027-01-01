-- FORGEVER — Signaler un problème : une fenêtre qui montre les erreurs de l'addon notées sur cet ordinateur (Core.lua,
-- WFO_DB.errLog), avec la version, le jeu et le personnage en tête, prêtes à copier ; et le lien du Discord de
-- FORGEVER à copier pour les y coller. Rien n'est envoyé nulle part : le joueur copie et colle lui-même.
-- Ouverte par /wfo bug ou Réglages › Aide.
local _, ns = ...

local DISCORD = "https://discord.gg/K9qnddkSk6"
local MAX_ERRORS = 15
ns._BUG_DISCORD = DISCORD -- (tests)
-- Liens de FORGEVER, à copier (un addon ne peut pas ouvrir le navigateur) : Réglages › Aide, /wfo discord, /wfo page
ns.LINKS = { discord = { "Discord de FORGEVER", DISCORD }, page = { "Page de FORGEVER sur CurseForge", "https://www.curseforge.com/wow/addons/forgever" } }
ns.AUTHOR = "Drakotan Hurlesang"
function ns.AuthorText() return ns.FrEn("Créé par ", "Created by ") .. ns.AUTHOR end
function ns:ShowLink(which)
  local l = ns.LINKS[which]
  if l then ns:ShowText(l[1], "Ctrl+C pour copier le lien, puis colle-le dans ton navigateur.", l[2]) end
end

-- Texte du rapport : en-tête, puis les erreurs, la plus récente d'abord (pile courte)
function ns.BugReportText()
  local out = {}
  local ok, ver, build = pcall(GetBuildInfo)
  local _, class = UnitClass("player")
  local lvl = UnitLevel and UnitLevel("player") or 0
  local okL, loc = pcall(GetLocale)
  out[1] = string.format("FORGEVER %s · %s %s (%s) · %s %s · %s · %s", ns.WFOVersion and ns.WFOVersion() or "?", ns.FrEn("jeu", "game"),
    ok and tostring(ver or "?") or "?", ok and tostring(build or "?") or "?", tostring(class or "?"), tostring(lvl or "?"),
    okL and tostring(loc or "?") or "?", ns.UsageMode and ns:UsageMode() or "?")
  local list = {}
  for msg, e in pairs(ns.db and ns.db.errLog or {}) do
    if type(msg) == "string" and type(e) == "table" then list[#list + 1] = { msg = msg, e = e } end
  end
  table.sort(list, function(a, b) return (tonumber(a.e.t) or 0) > (tonumber(b.e.t) or 0) end)
  if #list == 0 then
    out[#out + 1] = ns.Tr("Aucune erreur de FORGEVER notée sur cet ordinateur.")
  else
    out[#out + 1] = string.format(ns.FrEn("Erreurs notées : %d", "Errors noted: %d"), #list)
  end
  for i = 1, math.min(MAX_ERRORS, #list) do
    local x = list[i]
    local when = (tonumber(x.e.t) or 0) > 0 and date and date("%d/%m %H:%M", x.e.t) or "?"
    out[#out + 1] = ""
    out[#out + 1] = string.format("%d× %s · v%s · %s", tonumber(x.e.n) or 1, x.msg, tostring(x.e.v or "?"), when)
    if type(x.e.stack) == "string" and x.e.stack ~= "" then
      local n = 0
      for line in x.e.stack:gmatch("[^\n]+") do
        n = n + 1
        if n > 4 then break end
        out[#out + 1] = "   " .. line:sub(1, 160)
      end
    end
  end
  local more = ns.CheckReportText and ns.CheckReportText() or ""
  if more ~= "" then out[#out + 1] = ""; out[#out + 1] = more end
  return table.concat(out, "\n")
end

local win
-- Zone de texte à copier : un clic sélectionne tout ; ce qu'on y tape est annulé (le texte reste celui du rapport)
local function copyBox(parent, multi)
  local eb = CreateFrame("EditBox", nil, parent)
  eb:SetMultiLine(multi and true or false); eb:SetAutoFocus(false); eb:SetFontObject(ChatFontNormal)
  eb:SetScript("OnEscapePressed", function(self) self:ClearFocus(); win:Hide() end)
  eb:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
  eb:SetScript("OnMouseUp", function(self) self:SetFocus(); self:HighlightText() end)
  eb:SetScript("OnTextChanged", function(self, user) if user and self.value then self:SetText(self.value); self:HighlightText() end end)
  return eb
end

local function build()
  local E = ns.HubEnv
  local W = 600
  local f = CreateFrame("Frame", "FORGEVERBugReport", UIParent)
  f:SetSize(W, 420); f:SetPoint("CENTER", 0, 40); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetClampedToScreen(true)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  E.shadow(f); f.box = E.box(f, "BACKGROUND", 10)
  f.title = E.text(f, "GameFontNormal", 14, "bold"); f.title:SetPoint("TOPLEFT", 14, -12); f.title:SetText("Signaler un problème")
  f.hint = E.text(f, "GameFontHighlightSmall", 11); f.hint:SetPoint("TOPLEFT", 14, -34); f.hint:SetWidth(W - 28)
  f.hint:SetText("Copie ce texte (Ctrl+C) et colle-le sur le Discord de FORGEVER, avec ce que tu faisais à ce moment. Rien n'est envoyé tout seul.")
  f.close = E.makeButton(f, "×", 26, 24, function() f:Hide() end, "ghost"); f.close:SetPoint("TOPRIGHT", -8, -8)
  -- Le rapport, dans un cadre qui défile
  f.well = CreateFrame("Frame", nil, f); f.well:SetPoint("TOPLEFT", 14, -72); f.well:SetPoint("BOTTOMRIGHT", -14, 104)
  f.wellBox = E.box(f.well, "BACKGROUND", 6)
  local sf = CreateFrame("ScrollFrame", nil, f.well, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 8, -6); sf:SetPoint("BOTTOMRIGHT", -28, 6)
  f.report = copyBox(sf, true); f.report:SetWidth(W - 72); sf:SetScrollChild(f.report)
  f.select = E.makeButton(f, "Tout sélectionner", 150, 24, function() f.report:SetFocus(); f.report:HighlightText() end, "secondary")
  f.select:SetPoint("TOPLEFT", f.well, "BOTTOMLEFT", 0, -8)
  -- Le lien du Discord
  f.dLabel = E.text(f, "GameFontHighlight", 12, "medium"); f.dLabel:SetPoint("BOTTOMLEFT", 14, 44); f.dLabel:SetText("Discord de FORGEVER")
  f.dWell = CreateFrame("Frame", nil, f); f.dWell:SetSize(W - 28, 26); f.dWell:SetPoint("BOTTOMLEFT", 14, 12)
  f.dBox = E.box(f.dWell, "BACKGROUND", 6)
  f.discord = copyBox(f.dWell, false); f.discord:SetPoint("TOPLEFT", 8, -3); f.discord:SetPoint("BOTTOMRIGHT", -8, 3)
  f.dHint = E.text(f, "GameFontHighlightSmall", 11); f.dHint:SetPoint("LEFT", f.dLabel, "RIGHT", 10, 0)
  f.dHint:SetText("Clique sur le lien, Ctrl+C, puis colle-le dans ton navigateur.")
  f:Hide()
  if UISpecialFrames then table.insert(UISpecialFrames, "FORGEVERBugReport") end -- Échap ferme
  return f
end

function ns:ShowBugReport()
  local text = ns.BugReportText()
  if not (ns.HubEnv and ns.HubEnv.makeButton) then
    ns:ShowText("Signaler un problème", "Ctrl+C pour copier, puis colle-le sur le Discord de FORGEVER", text .. "\n\n" .. DISCORD)
    return
  end
  win = win or build()
  local E = ns.HubEnv
  win.box:SetColors(E.skin().panel, E.skin().border)
  win.wellBox:SetColors(E.skin().row or E.skin().bg, E.skin().border); win.dBox:SetColors(E.skin().row or E.skin().bg, E.skin().border)
  win.title:SetTextColor(E.rgb(E.accent())); win.hint:SetTextColor(E.rgb(E.skin().muted)); win.dHint:SetTextColor(E.rgb(E.skin().muted))
  win.close:Restyle(); win.select:Restyle()
  win.report.value = text; win.report:SetText(text)
  win.discord.value = DISCORD; win.discord:SetText(DISCORD)
  win:Show()
  win.report:SetFocus(); win.report:HighlightText()
end
ns._BugReportWindow = function() return win end -- (tests)

---------------------------------------------------------------------------
-- La mémoire de tous tes addons (01/01/2027, « est-ce possible de surveiller la mémoire que chaque addon utilise ? ») : du plus
-- lourd au plus léger, et ce que chacun a pris depuis la première mesure de la session. Le jeu ne la recompte que sur
-- demande, pour tous les addons d'un coup, et ça peut le figer un instant : mesurée à l'ouverture et sur le bouton,
-- jamais toute seule, jamais en combat.
---------------------------------------------------------------------------
local first = {} -- { [nom] = Ko à la première mesure }
-- Le titre d'un addon sans ses couleurs ni ses images
local function plain(t)
  t = tostring(t or ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:|]*:", ""):gsub("|r", "")
  return (t:gsub("^%s+", ""):gsub("%s+$", ""))
end
local function got(fn, ...) if type(fn) ~= "function" then return nil end local ok, a, b = pcall(fn, ...); if ok then return a, b end end
-- Le jeu compte aussi ce que les addons ont jeté et qu'il n'a pas encore effacé (02/01/2027 : 129 Mo affichés pour
-- FORGEVER, qui en garde une quarantaine) : ces restes sont effacés d'abord, sinon les chiffres ne veulent rien dire.
-- { { name, kb, grew, parts = { { name, kb, grew, main }, … } }, … } du plus lourd au plus léger, total ; nil : le jeu ne le dit pas.
-- Les morceaux d'un même addon (« Group » de leur fiche, comme dans la liste du jeu) font une seule ligne.
function ns.AddonMemory()
  local A = C_AddOns
  if not (A and A.GetNumAddOns and UpdateAddOnMemoryUsage and GetAddOnMemoryUsage) then return nil end
  local okB, before = pcall(collectgarbage, "count")
  pcall(collectgarbage, "collect")
  local okA, after = pcall(collectgarbage, "count")
  local freed = okB and okA and ns.isNum(before) and ns.isNum(after) and math.max(0, before - after) or 0
  if not pcall(UpdateAddOnMemoryUsage) then return nil end
  local by, out, total = {}, {}, 0
  for i = 1, tonumber((got(A.GetNumAddOns))) or 0 do
    local name, title = got(A.GetAddOnInfo, i)
    local kb = ns.isStr(name) and got(A.IsAddOnLoaded, name) and got(GetAddOnMemoryUsage, name)
    if ns.isNum(kb) and kb > 0 then
      local group = got(A.GetAddOnMetadata, name, "Group")
      group = ns.isStr(group) and group ~= "" and group or name
      title = plain(title); if title == "" then title = name end
      local g = by[group]
      if not g then g = { key = group, name = group, kb = 0, grew = 0, parts = {} }; by[group] = g; out[#out + 1] = g end
      if first[name] == nil then first[name] = kb end
      g.kb, g.grew, total = g.kb + kb, g.grew + kb - first[name], total + kb
      g.parts[#g.parts + 1] = { name = title, kb = kb, grew = kb - first[name], main = name == group }
      if name == group then g.name = title end
    end
  end
  local function heavy(a, b) if a.kb ~= b.kb then return a.kb > b.kb end return a.name < b.name end
  for _, g in ipairs(out) do
    table.sort(g.parts, heavy)
    if #g.parts == 1 then g.name = g.parts[1].name end
  end
  table.sort(out, heavy)
  return out, total, freed
end
local function size(kb)
  if kb >= 1000 then return string.format(ns.FrEn("%.1f Mo", "%.1f MB"), kb / 1024) end
  return string.format(ns.FrEn("%d Ko", "%d KB"), math.max(1, math.floor(kb + 0.5)))
end
local MW, MROW, MSEE, MMIN = 520, 28, 17, 6
local mem -- la fenêtre
-- Un clic sur un addon en plusieurs morceaux les montre sous lui (02/01/2027, « développer pour voir quel module ») ; un
-- deuxième les replie. Le nom de l'addon n'est pas répété devant chaque module, et son morceau principal le dit.
local opened = {} -- { [groupe] = vrai }
local function partName(g, p)
  if p.main then return ns.FrEn("L'addon lui-même", "The addon itself") end
  local cut = p.name:sub(1, #g.name) == g.name and p.name:sub(#g.name + 1):match("^%s*[:%-_|]%s*(.+)$")
  return cut or p.name
end
local function memoryLines()
  local out = {}
  for _, g in ipairs(mem.list or {}) do
    out[#out + 1] = g
    if opened[g.key] and #g.parts > 1 then
      for _, p in ipairs(g.parts) do out[#out + 1] = { part = true, name = partName(g, p), kb = p.kb, grew = p.grew, parts = {} } end
    end
  end
  return out
end
local function drawMemory()
  local f, E = mem, ns.HubEnv
  local list = memoryLines()
  f:SetHeight(116 + MROW * math.max(MMIN, math.min(#list, MSEE)) + 44)
  f.off = math.max(0, math.min(f.off, #list - MSEE))
  local s, top = E.skin(), list[1] and list[1].kb or 1
  for i, b in ipairs(f.rows) do
    local g = list[i + f.off]
    b.g = g or false
    if g then
      local many = #g.parts > 1
      b.fold:SetShown(many)
      if many then b.fold:SetTexture(opened[g.key] and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up") end
      b.name:SetPoint("LEFT", many and 26 or g.part and 40 or 8, 0)
      b.name:SetText(g.name .. (#g.parts > 1 and "  |cff8a8a8a" .. string.format(ns.FrEn("%d modules", "%d modules"), #g.parts) .. "|r" or ""))
      b.size:SetText(size(g.kb))
      -- (moins de 100 Ko de plus : rien à dire ; le jeu fait le ménage de temps en temps, le chiffre peut donc baisser)
      b.grew:SetText(g.grew >= 100 and "+" .. size(g.grew) or ""); b.grew:SetTextColor(1, g.grew >= 2048 and 0.6 or 0.82, g.grew >= 2048 and 0.25 or 0.4)
      b.bar:SetWidth(math.max(2, (MW - 28) * g.kb / math.max(top, 1))); b.bar:SetVertexColor(E.rgb(E.accent())); b.bar:SetAlpha(g.part and 0.1 or 0.22)
      b.name:SetTextColor(E.rgb(g.part and s.muted or s.text)); b.size:SetTextColor(E.rgb(s.text))
      b:Show()
    else b:Hide() end
  end
  f.more:SetText(#list > MSEE and string.format("%d–%d / %d", f.off + 1, math.min(#list, f.off + MSEE), #list) or "")
end
local function measure()
  local f = mem
  if InCombatLockdown and InCombatLockdown() then
    f.total:SetText(ns.FrEn("En combat, je ne mesure pas : le jeu pourrait se figer un instant.", "No measuring in combat: the game could freeze for a moment."))
    return
  end
  local list, total, freed = ns.AddonMemory()
  f.list = list or {}
  f.total:SetText(list and string.format(ns.FrEn("%s en tout, pour %d addons", "%s in all, for %d addons"), size(total), #list) .. (freed >= 1000 and "|cff8a8a8a" .. string.format(ns.FrEn(" · %s de restes effacés", " · %s of leftovers cleared"), size(freed)) .. "|r" or "")
    or ns.FrEn("Le jeu ne donne pas la mémoire des addons.", "The game does not give addon memory."))
  drawMemory()
end
local function buildMemory()
  local E = ns.HubEnv
  local f = CreateFrame("Frame", "FORGEVERMemoire", UIParent)
  f:SetSize(MW, 116 + MROW * MSEE + 44); f:SetPoint("TOP", 0, -70); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetClampedToScreen(true)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  -- (tenue par le haut : en dépliant, elle s'allonge vers le bas et la ligne cliquée ne bouge pas)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local x, y = self:GetLeft(), self:GetTop()
    if ns.isNum(x) and ns.isNum(y) then self:ClearAllPoints(); self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y) end
  end)
  f.off, f.list, f.rows = 0, false, {}
  E.shadow(f); f.box = E.box(f, "BACKGROUND", 10)
  f.title = E.text(f, "GameFontNormal", 14, "bold"); f.title:SetPoint("TOPLEFT", 14, -12); f.title:SetText(ns.FrEn("Mémoire de tes addons", "Your addons' memory"))
  f.close = E.makeButton(f, "×", 26, 24, function() f:Hide() end, "ghost"); f.close:SetPoint("TOPRIGHT", -8, -8)
  f.total = E.text(f, "GameFontHighlight", 13, "medium"); f.total:SetPoint("TOPLEFT", 14, -38); f.total:SetWidth(MW - 28); f.total:SetJustifyH("LEFT")
  f.hint = E.text(f, "GameFontHighlightSmall", 11); f.hint:SetPoint("TOPLEFT", 14, -60); f.hint:SetWidth(MW - 28); f.hint:SetJustifyH("LEFT")
  f.hint:SetText(ns.FrEn("Ce que chaque addon garde vraiment, une fois les restes effacés. En jaune, ce qu'il a pris depuis ta première mesure : s'il grossit sans arrêt, c'est lui qu'il faut regarder.",
    "What each addon really keeps, once leftovers are cleared. In yellow, what it has taken since your first measure: if it keeps growing, that is the one to look at."))
  for i = 1, MSEE do
    local b = CreateFrame("Button", nil, f)
    b:SetSize(MW - 28, MROW - 2); b:SetPoint("TOPLEFT", 14, -104 - (i - 1) * MROW)
    b.g = false
    b.bar = b:CreateTexture(nil, "BORDER"); b.bar:SetTexture("Interface\\Buttons\\WHITE8x8"); b.bar:SetPoint("LEFT"); b.bar:SetHeight(MROW - 4)
    b.fold = b:CreateTexture(nil, "ARTWORK"); b.fold:SetSize(14, 14); b.fold:SetPoint("LEFT", 7, 0); b.fold:Hide()
    b.size = E.text(b, "GameFontHighlight", 12, "medium"); b.size:SetPoint("RIGHT", -8, 0); b.size:SetWidth(76); b.size:SetJustifyH("RIGHT")
    b.grew = E.text(b, "GameFontHighlightSmall", 11); b.grew:SetPoint("RIGHT", b.size, "LEFT", -6, 0); b.grew:SetWidth(76); b.grew:SetJustifyH("RIGHT")
    b.name = E.text(b, "GameFontHighlight", 12); b.name:SetPoint("LEFT", 8, 0); b.name:SetPoint("RIGHT", b.grew, "LEFT", -6, 0); b.name:SetJustifyH("LEFT")
    if b.name.SetWordWrap then b.name:SetWordWrap(false) end
    b:SetScript("OnEnter", function(self)
      local g = self.g
      if not (g and GameTooltip) then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddDoubleLine(g.name, size(g.kb), 1, 0.82, 0, 1, 1, 1)
      if #g.parts > 1 then
        GameTooltip:AddLine(opened[g.key] and ns.FrEn("Clic : replier ses modules", "Click: hide its modules") or ns.FrEn("Clic : voir ses modules", "Click: show its modules"), 0.6, 0.6, 0.6)
      end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    b:SetScript("OnClick", function(self)
      local g = self.g
      if not (g and #g.parts > 1) then return end
      opened[g.key] = not opened[g.key] or nil
      if GameTooltip then GameTooltip:Hide() end
      drawMemory()
    end)
    f.rows[i] = b
  end
  f.again = E.makeButton(f, ns.FrEn("Mesurer de nouveau", "Measure again"), 170, 26, function() measure() end, "primary"); f.again:SetPoint("BOTTOMLEFT", 14, 12)
  f.more = E.text(f, "GameFontHighlightSmall", 11); f.more:SetPoint("BOTTOMRIGHT", -14, 18)
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(self, d) self.off = self.off - d * 3; drawMemory() end)
  f:Hide()
  if UISpecialFrames then table.insert(UISpecialFrames, "FORGEVERMemoire") end
  return f
end
function ns:ShowMemory()
  local E = ns.HubEnv
  if not (E and E.makeButton) then return end
  mem = mem or buildMemory()
  local s = E.skin()
  mem.box:SetColors(s.panel, s.border)
  mem.title:SetTextColor(E.rgb(E.accent())); mem.total:SetTextColor(E.rgb(s.text)); mem.hint:SetTextColor(E.rgb(s.muted)); mem.more:SetTextColor(E.rgb(s.muted))
  for _, b in ipairs({ mem.close, mem.again }) do b:Restyle() end
  mem.off = 0
  mem:Show(); drawMemory(); measure()
end
ns._MemoryWindow = function() return mem end -- (tests)
