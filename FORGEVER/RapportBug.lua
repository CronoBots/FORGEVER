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
