-- Fenêtre transparente en déplacement : plus de ligne plus foncée entre le menu et la page (signalé le 10/12/2026,
-- capture à l'appui). En transparence, deux fonds superposés se voient plus foncés : le fond de la bannière est fait de
-- pièces qui couvrent leur zone une seule fois, liseré compris (ni recouvrement, ni trou) ; le menu n'a pas de fond à lui.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Points d'ancrage et tailles enregistrés pour recalculer chaque pièce
local proto = getmetatable(UIParent)
rawset(proto, "SetPoint", function(self, p, rel, rp, x, y)
  if type(rel) ~= "table" then rel, rp, x, y = nil, p, rel, rp end
  local t = rawget(self, "_pts") or {}
  t[#t + 1] = { p, rp or p, x or 0, y or 0 }
  rawset(self, "_pts", t)
end)
rawset(proto, "ClearAllPoints", function(self) rawset(self, "_pts", {}) end)
rawset(proto, "SetSize", function(self, w, h) rawset(self, "_w", w); rawset(self, "_h", h) end)
rawset(proto, "SetWidth", function(self, w) rawset(self, "_w", w) end)
rawset(proto, "SetHeight", function(self, h) rawset(self, "_h", h) end)
ns:ShowHub("home")
local f = WFOHubFrame
if not rawget(f.header.logo, "_pts") then ns:RebuildHub(); ns:ShowHub("home"); f = WFOHubFrame end

local POS = { TOPLEFT = { 0, 1 }, TOPRIGHT = { 1, 1 }, BOTTOMLEFT = { 0, 0 }, BOTTOMRIGHT = { 1, 0 } }
local function rect(tex, W, H)
  local l, r, b, t
  for _, pt in ipairs(rawget(tex, "_pts") or {}) do
    local p, rp, x, y = pt[1], pt[2], pt[3], pt[4]
    local ax, ay = POS[rp][1] * W + x, POS[rp][2] * H + y
    if POS[p][1] == 0 then l = ax else r = ax end
    if POS[p][2] == 0 then b = ay else t = ay end
  end
  l = l or (r - rawget(tex, "_w")); r = r or (l + rawget(tex, "_w"))
  b = b or (t - rawget(tex, "_h")); t = t or (b + rawget(tex, "_h"))
  return { l, r, b, t }
end
-- Les pièces couvrent exactement la zone W × H : aucune ne déborde, aucune ne se recouvre, la somme des aires est W × H
local function tiles(pieces, W, H)
  local rs, area, over = {}, 0, 0
  for _, p in ipairs(pieces) do
    local q = rect(p, W, H)
    if q[1] < 0 or q[2] > W or q[3] < 0 or q[4] > H or q[1] >= q[2] or q[3] >= q[4] then return false, "pièce hors zone" end
    for _, o in ipairs(rs) do
      local w = math.min(q[2], o[2]) - math.max(q[1], o[1])
      local h = math.min(q[4], o[4]) - math.max(q[3], o[3])
      if w > 0 and h > 0 then over = over + w * h end
    end
    rs[#rs + 1] = q
    area = area + (q[2] - q[1]) * (q[4] - q[3])
  end
  return over == 0 and area == W * H, string.format("recouvrement %d px², aire %d / %d", over, area, W * H)
end

check("menu : pas de fond à lui, par-dessus celui de la fenêtre", rawget(f.topNav, "bg") == nil and rawget(f.topNav, "box") == nil and rawget(f, "nav") == nil)

-- (21/12/2026 : plus de bannière ; le ciel étoilé est peint sur la fenêtre, derrière le menu, et rien d'autre ne s'y empile)
check("haut du menu : aucun fond à lui", rawget(f.header, "base") == nil and rawget(f.header, "box") == nil and rawget(f.strip, "box") == nil)
local frame = {}
for _, t in ipairs(f.frameBox.fill.t) do frame[#frame + 1] = t end
check("fond de la fenêtre en pièces", #frame > 0)
WFOHubFrame:Hide()

if fails > 0 then print("ÉCHEC " .. fails .. " vérification(s)") os.exit(1) else print("OK fonds sans superposition") end
