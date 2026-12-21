-- Rendu virtuel des fenêtres de FORGEVER (18/12/2026) : par-dessus la simulation des tests (tools/test/wowmock.lua),
-- les cadres gardent leurs points d'ancrage, tailles, textes, couleurs et images ; Rendu(f) calcule les positions
-- comme le jeu et écrit une page HTML (cadres en blocs placés au pixel). Sert à regarder chaque page comme un joueur.
dofile("tools/test/wowmock.lua")
dofile("tools/rendu/largeurs.lua")
-- Ce que le jeu donne et que la simulation des tests n'a pas : noms des classes, version lue dans le .toc
LOCALIZED_CLASS_NAMES_MALE = { WARRIOR = "Guerrier", PALADIN = "Paladin", HUNTER = "Chasseur", ROGUE = "Voleur", PRIEST = "Prêtre",
  SHAMAN = "Chaman", MAGE = "Mage", WARLOCK = "Démoniste", DRUID = "Druide" }
do
  local v
  for l in io.lines("FORGEVER/FORGEVER.toc") do v = v or l:match("^## Version:%s*(%S+)") end
  local old = C_AddOns and C_AddOns.GetAddOnMetadata
  C_AddOns = C_AddOns or {}
  C_AddOns.GetAddOnMetadata = function(a, k) if k == "Version" then return v end return old and old(a, k) end
end
local F = MockFrame
local SEQ = 0
local W0, H0 = 1440, 900
local FONT_SIZE = { GameFontNormal = 12, GameFontHighlight = 12, GameFontNormalSmall = 10, GameFontHighlightSmall = 10,
  GameFontNormalLarge = 16, GameFontHighlightLarge = 16, GameFontNormalHuge = 20, GameFontDisable = 12, GameTooltipText = 12,
  GameFontNormalMed3 = 14, GameFontHighlightMedium = 14, NumberFontNormal = 12, SystemFont_Shadow_Med1 = 12 }
local YELLOW = { GameFontNormal = true, GameFontNormalSmall = true, GameFontNormalLarge = true, GameFontNormalHuge = true, GameFontNormalMed3 = true }

local function init(f, kind, parent, layer, template)
  SEQ = SEQ + 1
  rawset(f, "_kind", kind); rawset(f, "_seq", SEQ); rawset(f, "_pts", {}); rawset(f, "_kids", {})
  rawset(f, "_layer", layer); rawset(f, "_tpl", template); rawset(f, "_alpha", 1)
  rawset(f, "_shown", true) -- (comme en jeu : un cadre neuf est montré)
  if type(parent) == "table" then rawset(f, "_parent", parent); table.insert(rawget(parent, "_kids") or {}, f) end
  if template and FONT_SIZE[template] then rawset(f, "_fs", FONT_SIZE[template]); if YELLOW[template] then rawset(f, "_color", { 1, 0.82, 0, 1 }) end end
  if template and (template:find("Backdrop") or template:find("Tooltip")) then rawset(f, "_backdrop", true) end
  if template and template:find("UIPanelButton") then rawset(f, "_button", true) end
  return f
end
local oldNew = F.new
F.new = function(name) local f = oldNew(name); init(f, "Frame"); return f end
UIParent = F.new(); rawset(UIParent, "_shown", true); rawset(UIParent, "_w", W0); rawset(UIParent, "_h", H0)
rawset(UIParent, "_pts", {})
function CreateFrame(kind, name, parent, template)
  local f = oldNew(name)
  init(f, kind or "Frame", parent or UIParent, nil, template)
  if kind == "ScrollFrame" then rawset(f, "_clip", true) end
  return f
end
function F:CreateFontString(name, layer, template) local f = oldNew(name); init(f, "FontString", self, layer or "ARTWORK", template or "GameFontHighlight"); rawset(f, "_fs", rawget(f, "_fs") or 12); return f end
function F:CreateTexture(name, layer) local f = oldNew(name); init(f, "Texture", self, layer or "ARTWORK"); return f end
function F:CreateMaskTexture() return self:CreateTexture() end
function F:AddMaskTexture() end
function F:GetParent() return rawget(self, "_parent") end
function F:SetParent(p)
  local old = rawget(self, "_parent")
  if old and rawget(old, "_kids") then for i, k in ipairs(old._kids) do if k == self then table.remove(old._kids, i) break end end end
  rawset(self, "_parent", type(p) == "table" and p or nil)
  if type(p) == "table" then table.insert(rawget(p, "_kids") or {}, self) end
end
function F:GetChildren()
  local t = {}
  for _, k in ipairs(rawget(self, "_kids") or {}) do if rawget(k, "_kind") ~= "Texture" and rawget(k, "_kind") ~= "FontString" then t[#t + 1] = k end end
  return table.unpack(t)
end
function F:GetRegions()
  local t = {}
  for _, k in ipairs(rawget(self, "_kids") or {}) do if rawget(k, "_kind") == "Texture" or rawget(k, "_kind") == "FontString" then t[#t + 1] = k end end
  return table.unpack(t)
end
function F:GetName() return rawget(self, "_name") end
-- Ancrages et tailles
local function rel(r) if type(r) == "string" then return _G[r] end return r end
function F:SetPoint(p, a, b, c, d)
  local relTo, rp, x, y
  if type(a) == "number" or a == nil then relTo, rp, x, y = rawget(self, "_parent") or UIParent, p, a or 0, b or 0
  else relTo = rel(a); if type(b) == "string" then rp, x, y = b, c or 0, d or 0 else rp, x, y = p, b or 0, c or 0 end end
  local pts = rawget(self, "_pts") or {}
  rawset(self, "_pts", pts)
  for i, q in ipairs(pts) do if q[1] == p then table.remove(pts, i) break end end
  pts[#pts + 1] = { p, relTo or UIParent, rp, x, y }
end
function F:ClearAllPoints() rawset(self, "_pts", {}) end
function F:SetAllPoints(r) r = rel(r) or rawget(self, "_parent") or UIParent; self:ClearAllPoints(); self:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0); self:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, 0) end
function F:GetNumPoints() return #(rawget(self, "_pts") or {}) end
function F:GetPoint(i) local q = (rawget(self, "_pts") or {})[i or 1]; if q then return q[1], q[2], q[3], q[4], q[5] end end
function F:SetSize(w, h) rawset(self, "_w", w); rawset(self, "_h", h or w) end
function F:SetWidth(w) rawset(self, "_w", w) end
function F:SetHeight(h) rawset(self, "_h", h) end
function F:SetScale(s) rawset(self, "_scale", s) end
function F:GetScale() return rawget(self, "_scale") or 1 end
function F:GetEffectiveScale() return 1 end
-- Textes
local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "WW"):gsub("|H.-|h(.-)|h", "%1"):gsub("|A.-|a", "WW")) end
function F:SetText(t) rawset(self, "_text", t ~= nil and tostring(t) or nil) end
function F:SetFormattedText(fmt, ...) self:SetText(string.format(fmt, ...)) end
function F:GetText() return rawget(self, "_text") end
function F:SetFont(path, size)
  if tonumber(size) then rawset(self, "_fs", size) end
  local p = tostring(path or "")
  rawset(self, "_face", p:find("SemiBold") and "bold" or p:find("Medium") and "medium" or p:find("Inter") and "regular" or "friz")
  return true
end
function F:GetFont() return "Fonts\\FRIZQT__.TTF", rawget(self, "_fs") or 12, "" end
function F:SetFontObject(o) if type(o) == "string" and FONT_SIZE[o] then rawset(self, "_fs", FONT_SIZE[o]) end end
function F:SetShadowColor(r, g, b, a) rawset(self, "_noShadow", a == 0) end
function F:SetTextColor(r, g, b, a) rawset(self, "_color", { r or 1, g or 1, b or 1, a or 1 }) end
function F:GetTextColor() local c = rawget(self, "_color") or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] end
function F:SetJustifyH(j) rawset(self, "_jh", j) end
function F:SetJustifyV(j) rawset(self, "_jv", j) end
function F:SetWordWrap(v) rawset(self, "_wrap", v) end
function F:SetMaxLines(n) rawset(self, "_maxl", n) end
function F:SetNonSpaceWrap() end
function F:SetSpacing() end
-- Largeur d'une ligne : celles des caractères de la police (Inter), sinon une moyenne (police du jeu)
local function lineW(f, l)
  local size = rawget(f, "_fs") or 12
  local t = RENDU_LARGEURS[rawget(f, "_face") or "friz"]
  local w = 0
  for _, cp in utf8.codes(l) do w = w + ((t and t[cp]) or (cp >= 65 and cp <= 90 and 0.68) or 0.52) end
  return w * size
end
local function utf8ok(l) return utf8.len(l) ~= nil end
function F:GetUnboundedStringWidth()
  local best = 0
  for l in (plain(rawget(self, "_text")) .. "\n"):gmatch("(.-)\n") do best = math.max(best, utf8ok(l) and lineW(self, l) or #l * 6) end
  return best
end
function F:GetStringWidth() local w = self:GetUnboundedStringWidth(); local m = rawget(self, "_w"); if m and m > 0 then return math.min(w, m) end return w end
local function lines(f, width)
  local t = plain(rawget(f, "_text"))
  if t == "" then return 0 end
  local n = 0
  for l in (t .. "\n"):gmatch("(.-)\n") do
    local w = utf8ok(l) and lineW(f, l) or #l * 6
    n = n + ((rawget(f, "_wrap") ~= false and width and width > 0) and math.max(1, math.ceil((w - 0.5) / width)) or 1)
  end
  local m = rawget(f, "_maxl"); if m and m > 0 then n = math.min(n, m) end
  return n
end
function F:GetNumLines() return lines(self, self:GetWidth()) end
function F:GetStringHeight() return lines(self, self:GetWidth()) * (rawget(self, "_fs") or 12) * 1.2 end
function F:IsTruncated() return false end
-- Images
function F:SetColorTexture(r, g, b, a) rawset(self, "_fill", { r, g, b, a or 1 }); rawset(self, "_tex", nil) end
function F:SetTexture(t) if type(t) == "string" or type(t) == "number" then rawset(self, "_tex", t); rawset(self, "_fill", nil) elseif t == nil then rawset(self, "_tex", nil) end end
function F:GetTexture() return rawget(self, "_tex") end
function F:SetAtlas(a) rawset(self, "_atlas", a); return true end
function F:SetVertexColor(r, g, b, a) rawset(self, "_vc", { r or 1, g or 1, b or 1, a or 1 }) end
function F:SetGradient() end
function F:SetTexCoord(l, r, t, b) rawset(self, "_tc", { l, r, t, b }) end
function F:SetBlendMode() end
function F:SetDrawLayer(l) rawset(self, "_layer", l) end
function F:SetAlpha(a) rawset(self, "_alpha", a or 1) end
function F:GetAlpha() return rawget(self, "_alpha") or 1 end
function F:SetNormalTexture(t) if t then local x = self:CreateTexture(); x:SetAllPoints(); x:SetTexture(t) end end
function F:SetFrameLevel(l) rawset(self, "_level", l) end
function F:GetFrameLevel() return rawget(self, "_level") or 1 end
function F:SetFrameStrata(s) rawset(self, "_strata", s) end
function F:SetClipsChildren(v) rawset(self, "_clip", v) end
function F:SetScrollChild(c) rawset(self, "_child", c); c:SetParent(self); c:ClearAllPoints(); c:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0); rawset(c, "_shown", true) end
function F:GetScrollChild() return rawget(self, "_child") end
function F:SetVerticalScroll(v) rawset(self, "_vs", v or 0) end
function F:GetVerticalScroll() return rawget(self, "_vs") or 0 end
function F:GetVerticalScrollRange() local c = rawget(self, "_child"); return c and math.max(0, c:GetHeight() - self:GetHeight()) or 0 end
function F:IsVisible() local f = self; while f do if not rawget(f, "_shown") then return false end f = rawget(f, "_parent") end return true end
function F:IsMouseOver() return false end
function F:IsEnabled() return true end
function F:GetObjectType() return rawget(self, "_kind") or "Frame" end
function F:IsObjectType(t) return (rawget(self, "_kind") or "Frame") == t end
function F:SetBackdrop(b) if b then rawset(self, "_backdrop", true) end end
function F:SetBackdropColor(r, g, b, a) rawset(self, "_bdc", { r, g, b, a or 1 }) end
function F:SetBackdropBorderColor(r, g, b, a) rawset(self, "_bdb", { r, g, b, a or 1 }) end
function F:GetFontString() local fs = rawget(self, "_fsChild"); if not fs then fs = self:CreateFontString(nil, "OVERLAY", "GameFontNormal"); fs:SetPoint("CENTER"); rawset(self, "_fsChild", fs) end return fs end
function F:SetNormalFontObject() end
function F:SetHighlightFontObject() end
function F:SetDisabledFontObject() end

-- Positions : chaque bord vient des ancrages ; une largeur ou hauteur seule centre sur l'unique point
local cache
local busy = 0
local X = { LEFT = 0, CENTER = 0.5, RIGHT = 1 }
local Y = { TOP = 0, CENTER = 0.5, BOTTOM = 1 }
local function axes(p) local v = p:match("^(TOP)") or p:match("^(BOTTOM)") or "CENTER"; local h = p:match("(LEFT)$") or p:match("(RIGHT)$") or "CENTER"; return X[h], Y[v] end
local rect
local function size(f, axis)
  if axis == "w" then
    local w = rawget(f, "_w")
    if (not w or w == 0) and rawget(f, "_kind") == "FontString" then return f:GetUnboundedStringWidth() end
    return w or 0
  else
    local h = rawget(f, "_h")
    if (not h or h == 0) and rawget(f, "_kind") == "FontString" then return nil end
    return h or 0
  end
end
local rect0
function rect(f)
  if f == UIParent then return 0, 0, W0, H0 end
  local c = cache[f]
  if c then return c[1], c[2], c[3], c[4] end
  busy = busy + 1
  local ok, l, t, w, h = pcall(rect0, f)
  busy = busy - 1
  if not ok then error(l, 0) end
  return l, t, w, h
end
function rect0(f)
  cache[f] = { 0, 0, 0, 0 } -- (boucle d'ancrages : rien)
  local l, r, cx, t, b, cy
  local pts = rawget(f, "_pts") or {}
  if #pts == 0 then local pl, pt, pw, ph = rect(rawget(f, "_parent") or UIParent); l, t, r, b = pl, pt, pl + pw, pt + ph end
  for _, q in ipairs(pts) do
    local ax, ay = axes(q[1])
    local rx, ry = axes(q[3])
    local L, T, Wd, Ht = rect(q[2])
    local px, py = L + rx * Wd + q[4], T + ry * Ht - q[5]
    if ax == 0 then l = px elseif ax == 1 then r = px else cx = px end
    if ay == 0 then t = py elseif ay == 1 then b = py else cy = py end
  end
  local w = size(f, "w")
  local bothX = (l and r) and true or false
  if l and r then w = r - l elseif l then r = l + w elseif r then l = r - w elseif cx then l = cx - w / 2; r = l + w else l = 0; r = w end
  local h = size(f, "h")
  if h == nil then h = lines(f, bothX and w or rawget(f, "_w")) * (rawget(f, "_fs") or 12) * 1.2 end
  if t and b then h = b - t elseif t then b = t + h elseif b then t = b - h elseif cy then t = cy - h / 2; b = t + h else t = 0; b = h end
  -- (contenu d'une liste qui défile : décalé de son défilement)
  local p = rawget(f, "_parent")
  if p and rawget(p, "_child") == f then t = t - (rawget(p, "_vs") or 0) end
  cache[f] = { l, t, r - l, b - t }
  return l, t, r - l, b - t
end
local function fresh() if busy == 0 then cache = setmetatable({}, { __mode = "k" }) end end
fresh()
function F:GetWidth() fresh(); local _, _, w = rect(self); return w end
function F:GetHeight() fresh(); local _, _, _, h = rect(self); return h end
function F:GetSize() return self:GetWidth(), self:GetHeight() end
function F:GetLeft() fresh(); local l = rect(self); return l end
function F:GetRight() fresh(); local l, _, w = rect(self); return l + w end
function F:GetTop() fresh(); local _, t = rect(self); return H0 - t end
function F:GetBottom() fresh(); local _, t, _, h = rect(self); return H0 - t - h end
function F:GetCenter() fresh(); local l, t, w, h = rect(self); return l + w / 2, H0 - t - h / 2 end
function F:GetRect() fresh(); local l, t, w, h = rect(self); return l, H0 - t - h, w, h end
function UIParent:GetWidth() return W0 end
function UIParent:GetHeight() return H0 end

-- Page HTML : les cadres visibles, dans l'ordre (calque, puis création)
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 9 }
local function hex(c) return string.format("rgba(%d,%d,%d,%.2f)", math.floor((c[1] or 1) * 255), math.floor((c[2] or 1) * 255), math.floor((c[3] or 1) * 255), c[4] or 1) end
local function esc(s) return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
local function markup(s, base)
  s = esc(tostring(s or ""))
  s = s:gsub("|T([^:|]+)[^|]*|t", function(p)
    local icon = p:match("[Ii]cons\\(.+)$")
    if icon then return '<img class="ic" src="https://wow.zamimg.com/images/wow/icons/small/' .. icon:lower() .. '.jpg">' end
    return '<span class="tx"></span>'
  end)
  s = s:gsub("|A[^|]*|a", '<span class="tx"></span>')
  s = s:gsub("|H.-|h(.-)|h", "%1")
  local open = 0
  s = s:gsub("|c(%x%x)(%x%x)(%x%x)(%x%x)", function(_, r, g, b) open = open + 1; return '<span style="color:#' .. r .. g .. b .. '">' end)
  s = s:gsub("|r", function() if open > 0 then open = open - 1; return "</span>" end return "" end)
  s = s .. string.rep("</span>", open)
  return (s:gsub("\n", "<br>"))
end
function Rendu(root, path, title, crop)
  fresh()
  local cx, cy, cw, ch = 0, 0, W0, H0
  if crop then cx, cy, cw, ch = rect(crop); cx, cy, cw, ch = cx - 16, cy - 16, cw + 32, ch + 32 end
  local out = {}
  TEXTS = {}
  local clipNow
  local function emit(f, depth, clipBox)
    if not rawget(f, "_shown") then return end
    local l, t, w, h = rect(f)
    local a = rawget(f, "_alpha") or 1
    local kind = rawget(f, "_kind")
    local style = string.format("left:%.0fpx;top:%.0fpx;width:%.0fpx;height:%.0fpx;", l, t, math.max(0, w), math.max(0, h))
    if a < 1 then style = style .. string.format("opacity:%.2f;", a) end
    if kind == "Texture" then
      if rawget(f, "_layer") == "HIGHLIGHT" then return end
      local fill, vc, tex = rawget(f, "_fill"), rawget(f, "_vc"), rawget(f, "_tex")
      if fill then
        local c = { fill[1] * (vc and vc[1] or 1), fill[2] * (vc and vc[2] or 1), fill[3] * (vc and vc[3] or 1), (fill[4] or 1) * (vc and vc[4] or 1) }
        out[#out + 1] = '<div class="t" style="' .. style .. "background:" .. hex(c) .. '"></div>'
      elseif type(tex) == "string" and tex:find("Media\\stars") then -- (stars.png : le dessin couché, fait à la main)
        out[#out + 1] = '<img class="t" style="' .. style .. string.format("opacity:%.2f;", vc and vc[4] or 1) .. '" src="stars.png">'
      elseif type(tex) == "string" and tex:find("[Ii]cons\\") then
        out[#out + 1] = '<img class="t" style="' .. style .. '" src="https://wow.zamimg.com/images/wow/icons/large/' .. tex:match("[Ii]cons\\(.+)$"):lower() .. '.jpg">'
      elseif type(tex) == "string" and (tex:find("WHITE8x8", 1, true) or tex:find("Media\\circle") or tex:find("Media\\round")) then
        local c = vc or { 1, 1, 1, 1 }
        if not tex:find("WHITE8x8", 1, true) then -- (quart de disque : son coin ; disque entier : rond)
          local q, rad = rawget(f, "_tc"), "50%"
          if q and q[2] and (q[2] - q[1]) < 0.6 then
            rad = (q[1] == 0 and q[3] == 0) and "100% 0 0 0" or (q[3] == 0) and "0 100% 0 0" or (q[1] == 0) and "0 0 0 100%" or "0 0 100% 0"
          end
          style = style .. "border-radius:" .. rad .. ";"
        end
        out[#out + 1] = '<div class="t" style="' .. style .. "background:" .. hex(c) .. '"></div>'
      elseif type(tex) == "string" and (tex:find("Media\\shadow") or tex:find("Media\\motif") or tex:find("Media\\glow")) then
        return
      elseif tex or rawget(f, "_atlas") then
        local c = vc or { 0.6, 0.6, 0.65, 0.35 }
        out[#out + 1] = '<div class="t img" title="' .. esc(tostring(tex or rawget(f, "_atlas"))) .. '" style="' .. style .. "background:" .. hex({ c[1], c[2], c[3], (c[4] or 1) * 0.35 }) .. '"></div>'
      end
      return
    end
    if kind == "FontString" then
      local txt = rawget(f, "_text")
      if not txt or txt == "" then return end
      TEXTS[#TEXTS + 1] = { f = f, l = l, t = t, w = w, h = h, need = f:GetUnboundedStringWidth(), wrap = rawget(f, "_wrap") ~= false, clip = clipNow }
      local c = rawget(f, "_color") or { 1, 1, 1, 1 }
      local jh = rawget(f, "_jh") or "CENTER"
      local nowrap = rawget(f, "_wrap") == false and ";white-space:nowrap;overflow:hidden;text-overflow:ellipsis" or ""
      -- (texte d'une ligne pour le jeu : jamais coupé en deux par le navigateur, dont les largeurs sont arrondies)
      if nowrap == "" and lines(f, w) <= 1 then nowrap = ";white-space:nowrap" end
      if rawget(f, "_noShadow") then nowrap = nowrap .. ";text-shadow:none" end
      out[#out + 1] = string.format('<div class="f %s" style="%sfont-size:%dpx;color:%s;text-align:%s%s">%s</div>', rawget(f, "_face") or "friz", style, rawget(f, "_fs") or 12, hex(c),
        jh == "LEFT" and "left" or jh == "RIGHT" and "right" or "center", nowrap, markup(txt))
      return
    end
    if rawget(f, "_backdrop") then
      local bg, bd = rawget(f, "_bdc") or { 0.06, 0.06, 0.08, 0.94 }, rawget(f, "_bdb") or { 0.5, 0.5, 0.55, 1 }
      out[#out + 1] = '<div class="t bd" style="' .. style .. "background:" .. hex(bg) .. ";border-color:" .. hex(bd) .. '"></div>'
    end
    if rawget(f, "_button") then out[#out + 1] = '<div class="t btn" style="' .. style .. '"></div>' end
    local kids = {}
    for _, k in ipairs(rawget(f, "_kids") or {}) do kids[#kids + 1] = k end
    table.sort(kids, function(x, y)
      local fx, fy = rawget(x, "_kind") == "Texture" or rawget(x, "_kind") == "FontString", rawget(y, "_kind") == "Texture" or rawget(y, "_kind") == "FontString"
      if fx ~= fy then return fx end -- (dessins du cadre sous ses cadres enfants)
      if fx then local lx, ly = LAYER[rawget(x, "_layer") or "ARTWORK"] or 3, LAYER[rawget(y, "_layer") or "ARTWORK"] or 3; if lx ~= ly then return lx < ly end
      else local lx, ly = rawget(x, "_level") or 0, rawget(y, "_level") or 0; if lx ~= ly then return lx < ly end end
      return rawget(x, "_seq") < rawget(y, "_seq")
    end)
    local clip = rawget(f, "_clip")
    local saved = clipNow
    if clip then clipNow = { l, t, w, h } end
    if clip then out[#out + 1] = '<div class="clip" style="' .. style .. '"><div style="position:absolute;left:' .. string.format("%.0f", -l) .. "px;top:" .. string.format("%.0f", -t) .. 'px">' end
    for _, k in ipairs(kids) do emit(k, depth + 1) end
    if clip then out[#out + 1] = "</div></div>" end
    clipNow = saved
  end
  emit(root, 0)
  -- Contrôles : textes coupés, qui se chevauchent, ou qui sortent de la fenêtre
  local rl, rt, rw, rh = rect(root)
  local issues = {}
  local function short(x) return plain(rawget(x.f, "_text")):gsub("\n", " "):sub(1, 60) end
  local function inClip(x) local c = x.clip; if not c then return true end return x.t + x.h > c[2] and x.t < c[2] + c[4] end
  for i, a in ipairs(TEXTS) do
    if inClip(a) then
      if not a.wrap and a.w > 0 and a.need > a.w + 2 then issues[#issues + 1] = string.format("coupé (%.0f/%.0f px) : %s", a.w, a.need, short(a)) end
      if a.l < rl - 1 or a.l + math.min(a.w, a.need) > rl + rw + 1 or a.t < rt - 1 or a.t + a.h > rt + rh + 1 then issues[#issues + 1] = "hors de la fenêtre : " .. short(a) end
      for j = i + 1, #TEXTS do
        local b = TEXTS[j]
        if inClip(b) then
          -- (zone vraiment écrite : la largeur du texte, calée selon l'alignement)
          local function ink(x) local wd = math.min(x.w > 0 and x.w or x.need, x.need); local jh = rawget(x.f, "_jh") or "CENTER"
            local l0 = jh == "LEFT" and x.l or jh == "RIGHT" and (x.l + x.w - wd) or (x.l + (x.w - wd) / 2); local hh = math.min(x.h > 0 and x.h or 999, lines(x.f, x.w) * (rawget(x.f, "_fs") or 12)); local top = x.t + (x.h - hh) / 2; return l0, top, wd, hh end
          local al, at, aw, ah = ink(a); local bl, bt, bw, bh = ink(b)
          local ox = math.min(al + aw, bl + bw) - math.max(al, bl)
          local oy = math.min(at + ah, bt + bh) - math.max(at, bt)
          if ox > 3 and oy > 3 then issues[#issues + 1] = string.format("chevauchement : « %s » / « %s »", short(a), short(b)) end
        end
      end
    end
  end
  for _, x in ipairs(TEXTS) do
    local t = plain(rawget(x.f, "_text"))
    if t:find("n'a pas pu s'afficher", 1, true) or t:find("%.lua:%d+:") then issues[#issues + 1] = "ERREUR DE PAGE : " .. t:gsub("\n", " ") end
  end
  RENDU_ISSUES = issues
  local fh = io.open(path, "w")
  fh:write('<!DOCTYPE html><html><head><meta charset="utf-8"><title>' .. esc(title or "FORGEVER") .. '</title><style>'
    .. 'body{margin:0;width:100vw;height:100vh;position:relative;overflow:hidden;font-family:"Friz Quadrata TT","Frizqt",Georgia,serif;'
    .. 'background:linear-gradient(160deg,#4d5d3f,#2c3628 60%,#1d2419)}'
    .. '.t,.f,.clip{position:absolute;box-sizing:border-box}.f{line-height:1.2;text-shadow:1px 1px 0 #000;overflow:visible}'
    .. '.bd{border:2px solid;border-radius:4px}.btn{background:linear-gradient(#8b1a10,#5a0c06);border:1px solid #c9a34a;border-radius:3px}'
    .. '.clip{overflow:hidden}.ic{width:1.1em;height:1.1em;vertical-align:-0.2em}.tx{display:inline-block;width:.9em;height:.9em;background:#777;vertical-align:-0.1em}'
    .. '#s{position:absolute;transform-origin:0 0}'
    .. '@font-face{font-family:IR;src:url(../../../FORGEVER/Media/Fonts/Inter-Regular.ttf)}@font-face{font-family:IM;src:url(../../../FORGEVER/Media/Fonts/Inter-Medium.ttf)}'
    .. '@font-face{font-family:IB;src:url(../../../FORGEVER/Media/Fonts/Inter-SemiBold.ttf)}.regular{font-family:IR}.medium{font-family:IM}.bold{font-family:IB}.friz{font-family:Georgia,serif}'
    .. '.f{white-space:pre-wrap}'
    .. '</style></head><body><div id="s" style="left:' .. -cx .. 'px;top:' .. -cy .. 'px;width:' .. W0 .. 'px;height:' .. H0 .. 'px">' .. table.concat(out, "\n") .. '</div>'
    .. '<script>function fit(){var k=Math.min(innerWidth/' .. cw .. ',innerHeight/' .. ch .. ');var s=document.getElementById("s");s.style.transform="scale("+k+") translate(' .. -cx .. 'px,' .. -cy .. 'px)";s.style.left="0";s.style.top="0"}fit();onresize=fit</script></body></html>')
  fh:close()
end
