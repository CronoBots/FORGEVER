-- Aperçu au survol d'un réglage (Apercus.lua, 25/12/2026) : chaque aperçu correspond à un vrai réglage, se dessine sans
-- erreur en français et en anglais, suit l'infobulle du réglage et disparaît avec elle ; réglage coupé : rien.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, more) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and more) and ("  → " .. tostring(more)) or "")); if not ok then fails = fails + 1 end end

local keys = ns.PreviewKeys()
check("au moins 240 réglages ont un aperçu", #keys >= 240, #keys)
-- (chaque interrupteur principal a son aperçu : un nouveau réglage arrive avec le sien)
do
  local missing, n = {}, 0
  local function walk(t, depth)
    if type(t) ~= "table" or depth > 4 then return end
    if t.key and (t.label or t.desc) then
      if not t.parent and t.kind == nil and not t.cvar and t.key ~= "settingsPreview" then
        n = n + 1
        if not ns.PreviewSpec(t.key) then missing[#missing + 1] = t.key end
      end
      return
    end
    for _, v in pairs(t) do walk(v, depth + 1) end
  end
  walk(ns.CONFORT_ROWS, 0)
  check("chaque interrupteur principal a son aperçu (" .. n .. ")", n >= 150 and #missing == 0, table.concat(missing, " "))
end
local orphan, bad, same, long = {}, {}, {}, {}
local function flat(s)
  local out = { s.title or "", s.caption or "" }
  for _, v in ipairs(s.lines or s.rows or s.icons or s.bars or s.pins or {}) do
    if type(v) == "table" then for _, k in ipairs({ 1, 2, "text", "right", "tl", "tr", "bl", "br", "label" }) do if v[k] then out[#out + 1] = tostring(v[k]) end end
    else out[#out + 1] = v end
  end
  return table.concat(out, "\n")
end
for _, k in ipairs(keys) do
  if not ns.ConfortRow(k) then orphan[#orphan + 1] = k end
  ns.LANG = "fr"
  local fr = ns.PreviewSpec(k)
  ns.LANG = "en"
  local en = ns.PreviewSpec(k)
  ns.LANG = "fr"
  if not (fr and en) then bad[#bad + 1] = k
  else
    if flat(fr) == flat(en) then same[#same + 1] = k end
    local n = #(fr.lines or fr.rows or fr.icons or fr.bars or fr.pins)
    local MAXN = { icons = 6, bar = 4, map = 8 }
    if n > (MAXN[fr.kind] or 12) then long[#long + 1] = k end
    for _, lang in ipairs({ "fr", "en" }) do
      ns.LANG = lang
      local ok, shown = pcall(ns.ShowPreview, k, GameTooltip)
      if not (ok and shown == true) then bad[#bad + 1] = k .. ":" .. lang .. ":" .. tostring(shown) end
    end
    ns.LANG = "fr"
  end
end
check("chaque aperçu est celui d'un vrai réglage", #orphan == 0, table.concat(orphan, " "))
check("chaque aperçu se décrit et se dessine, en français et en anglais", #bad == 0, table.concat(bad, " "))
check("chaque aperçu a son texte anglais", #same == 0, table.concat(same, " "))
check("aucun aperçu ne dépasse la place du cadre", #long == 0, table.concat(long, " "))

local f = ns._PreviewFrame()
check("cadre : montré, à l'allure d'une infobulle, au-dessus du reste", f ~= nil and f:IsShown() == true)
ns.HidePreview()
check("fin du survol : le cadre se cache", f:IsShown() == false)
check("réglage sans aperçu : rien", ns.ShowPreview("lang", GameTooltip) == false and f:IsShown() == false)
check("clé inconnue ou aperçu mal fait : rien, sans erreur", ns.ShowPreview("nexistepas", GameTooltip) == false
  and (function() ns.Preview("tooltipBis_", function() return { kind = "tip" } end); local r = ns.PreviewSpec("tooltipBis_") == nil; ns.Preview("tooltipBis_", function() error("x") end); return r and ns.PreviewSpec("tooltipBis_") == nil end)())
check("réglage « Aperçu des réglages au survol » : présent, allumé", ns.ConfortRow("settingsPreview") ~= nil and ns:ConfortOn("settingsPreview") == true)
ns:SetConfort("settingsPreview", false)
check("… coupé : aucun aperçu", ns.ShowPreview("tooltip", GameTooltip) == false and f:IsShown() == false)
ns:SetConfort("settingsPreview", true)
check("… rallumé : l'aperçu revient", ns.ShowPreview("tooltip", GameTooltip) == true and f.key == "tooltip")
-- La page des réglages l'appelle au survol d'une ligne
local src = io.open("FORGEVER/HubConfort.lua", "rb"):read("a")
check("page Réglages : aperçu au survol d'une ligne, caché à la sortie", src:find("ns.ShowPreview, x.key, GameTooltip", 1, true) ~= nil and src:find("ns.HidePreview()", 1, true) ~= nil)

check("infobulle et aperçu : à gauche de la ligne, jamais sur les sous-options", src:find('GameTooltip:SetPoint("TOPRIGHT", self, "TOPLEFT", -6, 0)', 1, true) ~= nil)
print(fails == 0 and "OK aperçus" or ("ÉCHEC aperçus : " .. fails))
os.exit(fails == 0 and 0 or 1)
