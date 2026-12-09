-- Nouveautés : à la première connexion après une mise à jour, une fenêtre montre tout ce qui est nouveau ou modifié
-- depuis la version que le joueur avait, dans la langue de l'interface (notes tirées des journaux : UpdateNotes.lua,
-- généré par tools/notes/notes.py). Une seule fois par version ; /wfo notes ou un clic sur le numéro de version
-- en bas du menu la rouvrent. Nouvelle installation : rien (la fenêtre de bienvenue s'ouvre déjà).
local ADDON, ns = ...

local function installed()
  local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  if not get then return nil end
  local ok, v = pcall(get, ADDON, "Version")
  return ok and ns.isStr(v) and v ~= "" and v or nil
end
local function parts(v) local t = {}; for d in tostring(v or ""):gmatch("%d+") do t[#t + 1] = tonumber(d) end; return t end
-- a plus récente que b (« 3.9.10 » après « 3.9.9 »)
local function newer(a, b)
  local x, y = parts(a), parts(b)
  for i = 1, math.max(#x, #y) do
    local p, q = x[i] or 0, y[i] or 0
    if p ~= q then return p > q end
  end
  return false
end
ns._NotesNewer = newer

-- Notes à montrer, la plus récente d'abord : celles d'après « since » jusqu'à la version installée ; sans « since »,
-- celles de la version installée (ou, s'il n'y en a pas, les dernières parues avant elle)
local function pick(cur, since)
  local out = {}
  for _, n in ipairs(ns.UPDATE_NOTES or {}) do
    if not newer(n.v, cur) then
      if since then
        if newer(n.v, since) then out[#out + 1] = n end
      elseif #out == 0 then
        out[1] = n
      end
    end
  end
  return out
end
ns._PickNotes = pick

---------------------------------------------------------------------------
-- Fenêtre
---------------------------------------------------------------------------
local W, H, PAD = 660, 560, 24
local CW = W - PAD - 44 -- largeur du texte (barre de défilement à droite)
local frame

local function build()
  local f = CreateFrame("Frame", "WFOUpdateNotesFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(W, H); f:SetPoint("CENTER", 0, 30); f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton"); f:SetClampedToScreen(true)
  f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  if f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    f:SetBackdropColor(0.06, 0.07, 0.1, 0.97); f:SetBackdropBorderColor(0.36, 0.69, 1, 0.5)
  end
  tinsert(UISpecialFrames, "WFOUpdateNotesFrame")
  local logo = f:CreateTexture(nil, "ARTWORK"); logo:SetSize(56, 56); logo:SetPoint("TOPLEFT", PAD - 8, -12)
  logo:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\logo_big")
  f.title = ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge"))
  f.title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 12, -2); f.title:SetJustifyH("LEFT")
  f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -6); f.sub:SetJustifyH("LEFT")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", -4, -4)
  local line = f:CreateTexture(nil, "ARTWORK"); line:SetColorTexture(0.36, 0.69, 1, 0.25); line:SetHeight(1)
  line:SetPoint("TOPLEFT", PAD, -78); line:SetPoint("TOPRIGHT", -PAD, -78)
  local sf = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", PAD, -90); sf:SetPoint("BOTTOMRIGHT", -34, 58)
  local content = CreateFrame("Frame", nil, sf); content:SetSize(CW, 10); sf:SetScrollChild(content)
  f.scroll, f.content, f.pool = sf, content, {}
  local hint = ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"))
  hint:SetPoint("BOTTOMLEFT", PAD, 24); hint:SetText("Relis ces notes à tout moment : /wfo notes")
  local ok = ns.TrFS(CreateFrame("Button", nil, f, "UIPanelButtonTemplate")); ok:SetSize(130, 26); ok:SetPoint("BOTTOMRIGHT", -PAD, 18)
  ok:SetText("Fermer"); ok:SetScript("OnClick", function() f:Hide() end)
  f.okButton = ok
  return f
end

-- Une ligne du texte (titre de version, groupe ou puce), reprise d'une fenêtre à l'autre
local function piece(f, i, font)
  local p = f.pool[i]
  if not p then
    p = { text = f.content:CreateFontString(nil, "OVERLAY", font), dot = f.content:CreateFontString(nil, "OVERLAY", "GameFontHighlight") }
    p.text:SetJustifyH("LEFT"); p.text:SetJustifyV("TOP"); p.text:SetSpacing(3)
    p.dot:SetText("|cff5cb0ff•|r")
    f.pool[i] = p
  end
  p.text:SetFontObject(font); p.text:Show(); p.dot:Hide()
  return p
end

local function fill(f, list)
  local lang = ns.LANG == "en" and "en" or "fr"
  local n, y = 0, -4
  local function add(font, txt, indent, gap)
    n = n + 1
    local p = piece(f, n, font)
    y = y - (gap or 0)
    p.text:ClearAllPoints(); p.text:SetPoint("TOPLEFT", indent, y); p.text:SetWidth(CW - indent)
    p.text:SetText(txt)
    if indent > 0 then p.dot:ClearAllPoints(); p.dot:SetPoint("TOPLEFT", indent - 14, y); p.dot:Show() end
    y = y - (p.text:GetStringHeight() or 14) - 8
  end
  for vi, note in ipairs(list) do
    if #list > 1 then add("GameFontNormalLarge", "|cff5cb0ffVersion " .. note.v .. "|r", 0, vi > 1 and 14 or 0) end
    for _, item in ipairs(note[lang] or note.fr or {}) do
      if type(item) == "table" and item.h then
        add("GameFontNormal", "|cffffd100" .. item.h .. "|r", 0, 8)
      elseif type(item) == "table" and item.p then
        add("GameFontHighlight", item.p, 0)
      elseif type(item) == "string" then
        add("GameFontHighlight", item, 18)
      end
    end
  end
  for i = n + 1, #f.pool do f.pool[i].text:Hide(); f.pool[i].dot:Hide() end
  f.content:SetHeight(math.max(10, -y + 10))
  if f.scroll.SetVerticalScroll then f.scroll:SetVerticalScroll(0) end
end

-- list : notes à montrer (sinon celles de la version installée) ; since : version que le joueur avait
function ns:ShowUpdateNotes(list, since)
  if InCombatLockdown and InCombatLockdown() then C_Timer.After(5, function() ns:ShowUpdateNotes(list, since) end) return end
  local cur = installed()
  list = list or pick(cur or "999", nil)
  if not list or #list == 0 then ns.Print("Pas de notes de mise à jour pour cette version.") return end
  frame = frame or build()
  frame.title:SetText("Nouveautés de |cff5cb0ffFORGEVER|r")
  local sub = "Version " .. (list[1].v or cur or "")
  if since and since ~= list[1].v then sub = sub .. "  ·  " .. ns.Tr("Depuis ta version") .. " " .. since end
  frame.sub:SetText(sub)
  fill(frame, list)
  frame:Show()
end
function ns:HideUpdateNotes() if frame then frame:Hide() end end

-- À la connexion : décidé tout de suite (la fenêtre de bienvenue d'une nouvelle installation compte), montré un peu
-- après le chargement. La version vue est notée même si la fenêtre est coupée dans les réglages.
function ns:CheckUpdateNotes()
  local db = self.db
  local cur = installed()
  if not db or not cur then return end
  local seen = db.notesSeen
  if seen == cur then return end
  db.notesSeen = cur
  if seen and not newer(cur, seen) then return end -- retour à une version plus ancienne
  if not seen and not db.usageMode then return end -- nouvelle installation : la bienvenue suffit
  if self.opts and self.opts.updateNotes == false then return end
  local list = pick(cur, seen)
  if #list == 0 then return end
  C_Timer.After(8, function() pcall(ns.ShowUpdateNotes, ns, list, seen) end)
end
