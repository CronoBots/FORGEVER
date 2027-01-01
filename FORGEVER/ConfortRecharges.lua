local ADDON, ns = ...

-- Décompte en chiffres sur les recharges (01/01/2027, demandé : « au lieu de la barre noire qui avance en horloge, un
-- décompte professionnel, cela ne se voit pas bien » ; exemple : la potion de mana). Sur tes barres d'action, celles du
-- familier, des postures, et la barre de bijoux : le temps qui reste, en grand, blanc, jaune sous 10 secondes, rouge sous 5.
-- C'est le jeu qui compte et qui écrit (Cooldown:SetCountdownFormatter, client 12.0.5) : rien à relire à chaque image, et
-- les durées qu'il garde secrètes en combat s'affichent quand même. Le jeu sait montrer ses propres chiffres (Options ›
-- Barres d'action) : ici, ce qu'il ne fait pas — la taille, les couleurs, les minutes, et le voile noir retiré.
-- Rien n'est écrit dans les boutons du jeu : seulement le style de leur cadre de recharge, rendu tel quel si on coupe l'aide.

local FONT, CVAR = "FORGEVERRechargeFont", "countdownForCooldowns"
local SHORT = 2000 -- (ms : le temps d'attente commun à tous les sorts, 1,5 s, ne fait pas clignoter tes barres)
local SIZES = { small = 15, normal = 19, large = 23 }

ns.ConfortDefine("combat", "Barres d'action", {
  { key = "cdNumbers", label = "Décompte sur les recharges", desc = "Sur tes barres d'action : le temps qui reste avant de pouvoir relancer un sort, une potion ou un bijou, en grand. Jaune sous 10 secondes, rouge sous 5. Il remplace le voile noir qui tourne.", def = false,
    search = "recharge cooldown timer décompte chiffres horloge voile potion sort numbers countdown" },
  { key = "cdNumbersSize", parent = "cdNumbers", kind = "choice", label = "Taille du décompte", desc = "Les chiffres au milieu de l'icône.", def = "normal",
    options = { { "small", "Petite" }, { "normal", "Normale" }, { "large", "Grande" } } },
  { key = "cdNumbersVeil", parent = "cdNumbers", label = "Garder aussi le voile qui tourne", desc = "Le voile noir du jeu reste sous les chiffres.", def = false },
})

local function ask(fn, ...) if type(fn) ~= "function" then return nil end local ok, a = pcall(fn, ...); if ok then return a end end
local function do_(o, name, ...) if type(o[name]) == "function" then return (pcall(o[name], o, ...)) end return false end

-- « 45 », « 1:35 », « 12m », « 2h », « 3j » : toujours arrondi au-dessus, pour ne jamais annoncer prêt trop tôt
local function rules()
  local R = Enum and Enum.NumericRuleFormatRounding or {}
  local up, down = R.Up or 1, R.Down or 2
  local function unit(from, div, text) return { threshold = from, format = text, components = { { div = div, step = 1, rounding = up } } } end
  return {
    { threshold = 0, step = 1, rounding = up, format = "|cffff4030%d|r" },
    { threshold = 5, step = 1, rounding = up, format = "|cffffd633%d|r" },
    { threshold = 10, step = 1, rounding = up, format = "%d" },
    { threshold = 60, step = 1, rounding = up, format = "%d:%02d", components = { { div = 60, step = 1, rounding = down }, { mod = 60 } } },
    unit(600, 60, ns.FrEn("%dm", "%dm")), unit(3600, 3600, ns.FrEn("%dh", "%dh")), unit(86400, 86400, ns.FrEn("%dj", "%dd")),
  }
end
local formatter
local function style()
  if formatter == nil then
    local f = ask(C_StringUtil and C_StringUtil.CreateNumericRuleFormatter)
    formatter = f and pcall(f.SetBreakpoints, f, rules()) and f or false
    -- (relu sur un exemple : des règles que ce client comprendrait autrement laissent la place à son écriture à lui)
    if formatter and f.FormatNumber and not tostring(ask(f.FormatNumber, f, 95)):find("1:35", 1, true) then formatter = false end
  end
  return formatter or nil
end
local font
local function dressFont()
  font = font or CreateFont(FONT)
  local file = ask(NumberFontNormal and NumberFontNormal.GetFont, NumberFontNormal) or STANDARD_TEXT_FONT
  font:SetFont(file, SIZES[ns:Confort("cdNumbersSize")] or SIZES.normal, "THICKOUTLINE")
  font:SetTextColor(1, 1, 1)
  if font.SetShadowOffset then font:SetShadowOffset(1, -1); font:SetShadowColor(0, 0, 0, 1) end
end

-- Les boutons du jeu (Blizzard_ActionBar, branche forever) et les nôtres
local BARS = { { "ActionButton", 12 }, { "MultiBarBottomLeftButton", 12 }, { "MultiBarBottomRightButton", 12 }, { "MultiBarLeftButton", 12 }, { "MultiBarRightButton", 12 },
  { "MultiBar5Button", 12 }, { "MultiBar6Button", 12 }, { "MultiBar7Button", 12 }, { "PetActionButton", 10 }, { "StanceButton", 10 } }
local kept = setmetatable({}, { __mode = "k" }) -- [cadre de recharge] = son style d'avant
local ours = setmetatable({}, { __mode = "k" }) -- [cadre de recharge à nous] = true

local function put(cd)
  if not (cd.SetHideCountdownNumbers and cd.SetCountdownFont) or (cd.IsForbidden and cd:IsForbidden() == true) then return end
  if not kept[cd] then
    local s = ask(cd.GetCountdownFontString, cd)
    local o = type(s) == "table" and ask(s.GetFontObject, s)
    local swipe, edge, least = ask(cd.GetDrawSwipe, cd), ask(cd.GetDrawEdge, cd), ask(cd.GetMinimumCountdownDuration, cd)
    kept[cd] = { font = type(o) == "table" and ask(o.GetName, o) or nil, swipe = swipe ~= false, edge = edge == true, least = ns.isNum(least) and least or 0 }
  end
  local was, veil = kept[cd], ns:ConfortOn("cdNumbersVeil")
  do_(cd, "SetCountdownFont", FONT)
  if style() then do_(cd, "SetCountdownFormatter", style()) else do_(cd, "SetCountdownAbbrevThreshold", 600) end
  do_(cd, "SetMinimumCountdownDuration", SHORT)
  do_(cd, "SetHideCountdownNumbers", false)
  do_(cd, "SetDrawSwipe", veil and was.swipe); do_(cd, "SetDrawEdge", veil and was.edge)
end
local function back(cd, was)
  if was.font and _G[was.font] then do_(cd, "SetCountdownFont", was.font) end
  if style() then do_(cd, "SetCountdownFormatter", nil) else do_(cd, "SetCountdownAbbrevThreshold", 0) end
  do_(cd, "SetMinimumCountdownDuration", was.least)
  do_(cd, "SetHideCountdownNumbers", tostring(ns.ConfortGetCVar(CVAR)) ~= "1")
  do_(cd, "SetDrawSwipe", was.swipe); do_(cd, "SetDrawEdge", was.edge)
end
local function all()
  if not ns:ConfortOn("cdNumbers") then return end
  dressFont()
  for _, b in ipairs(BARS) do
    for i = 1, b[2] do
      local f = _G[b[1] .. i]
      local cd = type(f) == "table" and (rawget(f, "cooldown") or _G[b[1] .. i .. "Cooldown"])
      if type(cd) == "table" then put(cd) end
    end
  end
  for cd in pairs(ours) do put(cd) end
end
-- Une recharge à nous (barre de bijoux) : même décompte que tes barres
function ns.CooldownNumbers(cd)
  ours[cd] = true
  if ns:ConfortOn("cdNumbers") then dressFont(); put(cd) end
end

ns.ConfortWhen({ "cdNumbers", "cdNumbersSize", "cdNumbersVeil" }, function()
  ns.ConfortCalm("cdNumbers", function()
    if ns:ConfortOn("cdNumbers") then all() else for cd, was in pairs(kept) do back(cd, was); kept[cd] = nil end end
  end)
end)
-- Barres arrivées plus tard ; et l'option du jeu changée : il recache alors ses chiffres, on les remet juste après
ns.ConfortEvent("cdNumbers", { "PLAYER_ENTERING_WORLD", "CVAR_UPDATE" }, function(event, name)
  if event == "CVAR_UPDATE" and name ~= CVAR then return end
  C_Timer.After(0, function() ns.ConfortCalm("cdNumbers", all) end)
end)
ns._CooldownNumbers = { rules = rules, kept = kept } -- (tests)
