-- FORGEVER — « Une idée ? » (22/12/2026, « ajouter un espace afin que les utilisateurs indiquent leurs propositions ») :
-- le joueur écrit son idée, la copie et la colle dans #ideas sur le Discord de FORGEVER. Un addon ne peut pas écrire sur
-- internet : rien ne part tout seul. Dans la guilde du créateur seulement, un bouton la lui envoie par le canal caché de
-- la guilde (message « X », sorte « I »), au clic. Ouverte par l'accueil, Réglages › Aide ou /wfo idee.
local _, ns = ...

local MAX_LEN, CHUNK, MAX_KEPT = 600, 150, 100
local CREATOR = "^Drakotan Hurlesang"

local function clean(s, n) return (tostring(s or ""):gsub("[|%^~%c]", " "):gsub("%s+", " "):sub(1, n)) end
-- Coupe sans casser une lettre accentuée (UTF-8)
local function cut(s, n)
  if #s <= n then return s, "" end
  while n > 1 and (s:byte(n + 1) or 0) >= 128 and (s:byte(n + 1) or 0) < 192 do n = n - 1 end
  return s:sub(1, n), s:sub(n + 1)
end
local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

-- Texte à coller sur Discord : l'idée, puis ce qui aide à la comprendre (version, langue, classe, niveau ; pas le nom)
function ns.IdeaText(idea)
  local _, class = UnitClass("player")
  local ok, loc = pcall(GetLocale)
  return trim(idea) .. "\n\n— FORGEVER " .. (ns.WFOVersion and ns.WFOVersion() or "?") .. " · " .. (ok and tostring(loc) or "?") .. " · "
    .. tostring(class or "?") .. " " .. tostring(UnitLevel and UnitLevel("player") or "?")
end

---------------------------------------------------------------------------
-- Vers le créateur, par la guilde (au clic)
---------------------------------------------------------------------------
function ns.CreatorInGuild()
  if not (ns._guildSend and IsInGuild and IsInGuild() and GetNumGuildMembers and GetGuildRosterInfo) then return false end
  local ok, n = pcall(GetNumGuildMembers)
  for i = 1, ok and ns.isNum(n) and n or 0 do
    local okR, name = pcall(GetGuildRosterInfo, i)
    if okR and ns.isStr(name) and name:find(CREATOR) then return true end
  end
  return false
end
function ns:SendIdea(idea)
  local s = cut(clean(trim(idea), 4000), MAX_LEN)
  if s == "" or not ns.CreatorInGuild() then return false end
  local parts = {}
  while s ~= "" do parts[#parts + 1], s = cut(s, CHUNK) end
  local id = tostring((time and time() or 0) % 1000000)
  for i, p in ipairs(parts) do ns._guildSend("X", table.concat({ "I", id, i, #parts, p }, "^")) end
  return true
end
-- Réception (GuildErrors.lua) : morceaux réunis, gardés sans rien afficher
local coming = {}
function ns:IdeaMessage(sender, payload)
  local _, id, i, n, text = strsplit("^", payload)
  i, n = tonumber(i), tonumber(n)
  if not (self.db and id and i and n and text and i >= 1 and i <= n and n <= 8) then return end
  sender = clean(sender, 60)
  local k = sender .. ":" .. clean(id, 8)
  local c = coming[k] or { n = 0, t = {} }
  coming[k] = c
  if not c.t[i] then c.t[i] = clean(text, 200):gsub("^$", " "); c.n = c.n + 1 end
  if c.n < n then return end
  coming[k] = nil
  local list = type(self.db.ideasIn) == "table" and self.db.ideasIn or {}
  self.db.ideasIn = list
  local whole = table.concat(c.t)
  for _, x in ipairs(list) do if x.who == sender and x.text == whole then return end end
  list[#list + 1] = { who = sender, t = time and time() or 0, text = whole }
  while #list > MAX_KEPT do table.remove(list, 1) end
end
function ns.IdeasReceivedText()
  local out, list = {}, ns.db and ns.db.ideasIn or {}
  for i = #list, 1, -1 do
    local x = list[i]
    out[#out + 1] = (date and date("%d/%m", x.t) or "?") .. " · " .. tostring(x.who) .. "\n" .. tostring(x.text) .. "\n"
  end
  return table.concat(out, "\n")
end

---------------------------------------------------------------------------
-- La fenêtre
---------------------------------------------------------------------------
local win
local function build()
  local E = ns.HubEnv
  local W = 560
  local f = CreateFrame("Frame", "FORGEVERIdea", UIParent)
  f:SetSize(W, 380); f:SetPoint("CENTER", 0, 40); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetClampedToScreen(true)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  E.shadow(f); f.box = E.box(f, "BACKGROUND", 10)
  f.title = E.text(f, "GameFontNormal", 14, "bold"); f.title:SetPoint("TOPLEFT", 14, -12); f.title:SetText("Une idée ?")
  f.hint = E.text(f, "GameFontHighlightSmall", 11); f.hint:SetPoint("TOPLEFT", 14, -34); f.hint:SetWidth(W - 28); f.hint:SetJustifyH("LEFT")
  f.hint:SetText("Écris ce que tu aimerais voir dans FORGEVER, ou ce qui te gêne. Toutes les idées sont lues.")
  f.close = E.makeButton(f, "×", 26, 24, function() f:Hide() end, "ghost"); f.close:SetPoint("TOPRIGHT", -8, -8)
  f.well = CreateFrame("Frame", nil, f); f.well:SetPoint("TOPLEFT", 14, -58); f.well:SetPoint("BOTTOMRIGHT", -14, 138)
  f.wellBox = E.box(f.well, "BACKGROUND", 6)
  local sf = CreateFrame("ScrollFrame", nil, f.well, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 8, -6); sf:SetPoint("BOTTOMRIGHT", -28, 6)
  local eb = CreateFrame("EditBox", nil, sf)
  eb:SetMultiLine(true); eb:SetAutoFocus(false); eb:SetFontObject(ChatFontNormal); eb:SetWidth(W - 72); eb:SetMaxLetters(2000)
  eb:SetScript("OnEscapePressed", function(self) self:ClearFocus(); f:Hide() end)
  -- (gardée au fil de l'écriture : fermer la fenêtre ne perd rien)
  eb:SetScript("OnTextChanged", function(self, user) if user and ns.db then ns.db.ideaDraft = self:GetText() end end)
  sf:SetScrollChild(eb); f.idea = eb
  f.well:EnableMouse(true); f.well:SetScript("OnMouseDown", function() eb:SetFocus() end)
  -- 1. Copier le texte ; 2. le coller sur le Discord
  f.copy = E.makeButton(f, "Préparer le texte à copier", 210, 26, function() ns._IdeaCopy() end, "primary")
  f.copy:SetPoint("TOPLEFT", f.well, "BOTTOMLEFT", 0, -10)
  f.send = E.makeButton(f, "Envoyer au créateur", 170, 26, function()
    if ns:SendIdea(eb:GetText()) then
      eb:SetText(""); ns.db.ideaDraft = nil
      f.state:SetText("Merci ! Ton idée est partie par la guilde.")
    else f.state:SetText("Écris d'abord ton idée.") end
  end, "secondary")
  f.send:SetPoint("LEFT", f.copy, "RIGHT", 8, 0)
  f.read = E.makeButton(f, "Idées reçues", 120, 26, function() ns:ShowText("Idées reçues", "Envoyées par ta guilde", ns.IdeasReceivedText()) end, "ghost")
  f.read:SetPoint("LEFT", f.send, "RIGHT", 8, 0)
  f.state = E.text(f, "GameFontHighlightSmall", 11); f.state:SetPoint("BOTTOMLEFT", 14, 68); f.state:SetWidth(W - 28); f.state:SetJustifyH("LEFT")
  f.dLabel = E.text(f, "GameFontHighlight", 12, "medium"); f.dLabel:SetPoint("BOTTOMLEFT", 14, 44)
  f.dLabel:SetText("Discord de FORGEVER, salon #ideas : copie le lien, ouvre-le dans ton navigateur")
  f.dWell = CreateFrame("Frame", nil, f); f.dWell:SetSize(W - 28, 26); f.dWell:SetPoint("BOTTOMLEFT", 14, 12)
  f.dBox = E.box(f.dWell, "BACKGROUND", 6)
  local d = CreateFrame("EditBox", nil, f.dWell)
  d:SetAutoFocus(false); d:SetFontObject(ChatFontNormal); d:SetPoint("TOPLEFT", 8, -3); d:SetPoint("BOTTOMRIGHT", -8, 3)
  d:SetScript("OnEscapePressed", function(self) self:ClearFocus(); f:Hide() end)
  d:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
  d:SetScript("OnTextChanged", function(self, user) if user then self:SetText(ns._BUG_DISCORD); self:HighlightText() end end)
  f.discord = d
  f:Hide()
  if UISpecialFrames then table.insert(UISpecialFrames, "FORGEVERIdea") end
  return f
end
-- Le texte prêt (idée et version), tout sélectionné : il reste Ctrl+C
function ns._IdeaCopy()
  local s = trim(win.idea:GetText())
  if s == "" then win.state:SetText("Écris d'abord ton idée."); win.idea:SetFocus() return end
  if not s:find("— FORGEVER ", 1, true) then s = ns.IdeaText(s) end
  win.idea:SetText(s); win.idea:SetFocus(); win.idea:HighlightText()
  win.state:SetText("Ctrl+C pour copier, puis colle-le dans #ideas sur le Discord.")
end

function ns:ShowIdea()
  local E = ns.HubEnv
  if not (E and E.makeButton) then return end
  win = win or build()
  local s = E.skin()
  win.box:SetColors(s.panel, s.border)
  win.wellBox:SetColors(s.row or s.bg, s.border); win.dBox:SetColors(s.row or s.bg, s.border)
  win.title:SetTextColor(E.rgb(E.accent())); win.hint:SetTextColor(E.rgb(s.muted)); win.state:SetTextColor(E.rgb(s.text))
  win.state:SetText("")
  win.send:SetShown(ns.CreatorInGuild())
  win.read:SetShown(type(ns.db.ideasIn) == "table" and #ns.db.ideasIn > 0)
  for _, b in ipairs({ win.close, win.copy, win.send, win.read }) do b:Restyle() end
  win.idea:SetText(ns.db.ideaDraft or ""); win.discord:SetText(ns._BUG_DISCORD)
  win:Show(); win.idea:SetFocus()
end
ns._IdeaWindow = function() return win end -- (tests)
