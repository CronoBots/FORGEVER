local ADDON, ns = ...

-- Décompte en chiffres sur les recharges (01/01/2027, demandé : « au lieu de la barre noire qui avance en horloge, un
-- décompte professionnel, cela ne se voit pas bien » ; exemple : la potion de mana). Sur tes barres d'action, celles du
-- familier, des postures, et la barre de bijoux : le temps qui reste, en grand : rouge sous 5 secondes, doré sous une minute, gris clair au-delà,
-- sur l'icône assombrie (« décompte pas très pro » : police étroite, et rien ne disait que le sort attendait).
-- C'est le jeu qui compte et qui écrit (Cooldown:SetCountdownFormatter, client 12.0.5) : rien à relire à chaque image, et
-- les durées qu'il garde secrètes en combat s'affichent quand même. Le jeu sait montrer ses propres chiffres (Options ›
-- Barres d'action) : ici, ce qu'il ne fait pas — la taille, les couleurs, les minutes, et le voile noir retiré.
-- Rien n'est écrit dans les boutons du jeu : seulement le style de leur cadre de recharge, rendu tel quel si on coupe l'aide.

local FONT, LITTLE, CVAR = "FORGEVERRechargeFont", "FORGEVERRechargeFontPetite", "countdownForCooldowns"
local SHORT = 2000 -- (ms : le temps d'attente commun à tous les sorts, 1,5 s, ne fait pas clignoter tes barres)
local SIZES = { small = 14, normal = 18, large = 22 }

ns.ConfortDefine("combat", "Barres d'action", {
  { key = "cdNumbers", label = "Décompte sur les recharges", desc = "Sur tes barres d'action : le temps qui reste avant de pouvoir relancer un sort, une potion ou un bijou, en grand, sur l'icône assombrie. Rouge sous 5 secondes, doré sous une minute, gris clair au-delà. Il remplace le voile noir qui tourne.", def = true,
    search = "recharge cooldown timer décompte chiffres horloge voile potion sort numbers countdown" },
  { key = "cdNumbersSize", parent = "cdNumbers", kind = "choice", label = "Taille du décompte", desc = "Les chiffres au milieu de l'icône.", def = "normal",
    options = { { "small", "Petite" }, { "normal", "Normale" }, { "large", "Grande" } } },
  { key = "cdNumbersGrey", parent = "cdNumbers", label = "Icône en gris en attendant", desc = "Un sort en recharge perd ses couleurs, et les retrouve dès qu'il est prêt.", def = true },
  { key = "cdNumbersVeil", parent = "cdNumbers", label = "Garder aussi le voile qui tourne", desc = "Le voile noir du jeu reste sous les chiffres.", def = false },
})

local function ask(fn, ...) if type(fn) ~= "function" then return nil end local ok, a = pcall(fn, ...); if ok then return a end end
local function do_(o, name, ...) if type(o[name]) == "function" then return (pcall(o[name], o, ...)) end return false end

-- « 45 », « 1:35 », « 12m », « 2h », « 3j » : toujours arrondi au-dessus, pour ne jamais annoncer prêt trop tôt
local function rules()
  local R = Enum and Enum.NumericRuleFormatRounding or {}
  local up, down = R.Up or 1, R.Down or 2
  local function unit(from, div, text) return { threshold = from, format = "|cffc8ccd8" .. text .. "|r", components = { { div = div, step = 1, rounding = up } } } end
  return {
    { threshold = 0, step = 1, rounding = up, format = "|cffff5544%d|r" },
    { threshold = 5, step = 1, rounding = up, format = "|cffffd24a%d|r" },
    { threshold = 60, step = 1, rounding = up, format = "|cffc8ccd8%d:%02d|r", components = { { div = 60, step = 1, rounding = down }, { mod = 60 } } },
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
  font = font or { [FONT] = CreateFont(FONT), [LITTLE] = CreateFont(LITTLE) }
  local size = SIZES[ns:Confort("cdNumbersSize")] or SIZES.normal
  for name, f in pairs(font) do -- (la police des titres du jeu ; plus petite sur les petits boutons du familier et des postures)
    f:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", name == LITTLE and math.floor(size * 0.72 + 0.5) or size, "OUTLINE")
    f:SetTextColor(1, 1, 1)
    if f.SetShadowOffset then f:SetShadowOffset(1, -1); f:SetShadowColor(0, 0, 0, 0.9) end
  end
end

-- Les boutons du jeu (Blizzard_ActionBar, branche forever) et les nôtres
local BARS = { { "ActionButton", 12 }, { "MultiBarBottomLeftButton", 12 }, { "MultiBarBottomRightButton", 12 }, { "MultiBarLeftButton", 12 }, { "MultiBarRightButton", 12 },
  { "MultiBar5Button", 12 }, { "MultiBar6Button", 12 }, { "MultiBar7Button", 12 }, { "PetActionButton", 10 }, { "StanceButton", 10 } }
local kept = setmetatable({}, { __mode = "k" }) -- [cadre de recharge] = son style d'avant
local ours = setmetatable({}, { __mode = "k" }) -- [cadre de recharge à nous] = true

-- L'icône assombrie tant que le sort attend. Le temps d'attente commun (1,5 s après chaque sort) ne l'allume pas : tes
-- barres ne clignotent pas. Le voile est posé sur le BOUTON, juste au-dessus de l'icône : posé sur le cadre de recharge, le
-- jeu ne le dessinait pas (mesuré sur les captures du joueur : icône à 100 % au lieu de 36 %). Il s'efface donc à la fin de
-- la recharge (OnCooldownDone, OnHide), pas tout seul. L'icône passe aussi en gris
-- (« bien ressortir et voir quel sort est en attente ») : en couleurs, il est prêt. Un peu moins noir que le jeu : on
-- reconnaît encore le sort sous le chiffre.
local DARK = 0.55
local greyed = setmetatable({}, { __mode = "k" }) -- [cadre de recharge] = icône mise en gris par nous
local function grey(cd, want)
  local b = kept[cd] and kept[cd].button
  local icon = type(b) == "table" and type(b.icon) == "table" and b.icon or nil
  if want and icon and ns:ConfortOn("cdNumbersGrey") then
    do_(icon, "SetDesaturated", true); greyed[cd] = icon -- (redit à chaque fois : le jeu remet la couleur quand il redessine le bouton)
  elseif greyed[cd] then do_(greyed[cd], "SetDesaturated", false); greyed[cd] = nil end
end
local shades = setmetatable({}, { __mode = "k" }) -- [cadre de recharge] = voile
local function plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end
local function shade(cd, want)
  grey(cd, want)
  local t = shades[cd]
  if not t then
    local b = kept[cd] and kept[cd].button
    if not want or type(b) ~= "table" or not b.CreateTexture then return end
    local icon = type(b.icon) == "table" and b.icon or nil
    local layer, sub = "BACKGROUND", 0
    if icon and icon.GetDrawLayer then
      local ok, l, s = pcall(icon.GetDrawLayer, icon)
      if ok and ns.isStr(l) then layer, sub = l, ns.isNum(s) and s or 0 end
    end
    t = b:CreateTexture(nil, layer, nil, math.min(7, sub + 1))
    t:SetAllPoints(icon or cd); t:SetColorTexture(0, 0, 0, DARK)
    if type(b.IconMask) == "table" then do_(t, "AddMaskTexture", b.IconMask) end -- (les coins arrondis de l'icône)
    shades[cd] = t
    local function off() t:Hide(); grey(cd, false) end
    do_(cd, "HookScript", "OnCooldownDone", off)
    -- (toute la barre cachée, Alt + Z ou véhicule : le sort attend encore, le voile reste)
    do_(cd, "HookScript", "OnHide", function() local up = ask(cd.IsShown, cd); if plain(up) and up == false then off() end end)
  end
  t:SetShown(want and true or false)
end
-- isActive et isOnGCD ne sont jamais secrets (documentation du client) ; la durée, elle, peut l'être en combat
local function waits(info)
  if type(info) ~= "table" or not plain(info.isActive) or info.isActive ~= true then return false end
  if plain(info.duration) and ns.isNum(info.duration) then return info.duration * 1000 > SHORT end
  return not (plain(info.isOnGCD) and info.isOnGCD == true)
end
-- L'attente commune (1,5 s après chaque sort) n'a ni chiffre ni icône assombrie, et le voile du jeu est retiré : le sort avait
-- l'air prêt alors que le jeu refusait encore le clic (02/01/2027, « le sort est prêt, je clique, il ne part pas toujours »).
-- Pour elle, et elle seule, le voile du jeu revient.
local function common(cd, want)
  local was = kept[cd]
  want = want and true or false
  if not was or was.common == want then return end
  was.common = want
  local veil = want or ns:ConfortOn("cdNumbersVeil")
  do_(cd, "SetDrawSwipe", veil and was.swipe); do_(cd, "SetDrawEdge", veil and was.edge)
end
local function onButton(b)
  local cd = type(b) == "table" and rawget(b, "cooldown")
  if not (cd and kept[cd]) then return end
  local on = ns:ConfortOn("cdNumbers") and not ns:ConfortOn("cdNumbersVeil")
  local info
  if on then
    if plain(b.spellID) and b.spellID then info = ask(C_Spell and C_Spell.GetSpellCooldown, b.spellID)
    elseif plain(b.action) and b.action then info = ask(C_ActionBar and C_ActionBar.GetActionCooldown, b.action) end
  end
  local long = on and waits(info)
  shade(cd, long)
  if on then common(cd, not long and type(info) == "table" and plain(info.isActive) and info.isActive == true) end
end
local function onSet(cd, _, duration, enable)
  if not kept[cd] or shades[cd] == nil and not ns:ConfortOn("cdNumbers") then return end
  local on = ns:ConfortOn("cdNumbers") and not ns:ConfortOn("cdNumbersVeil") and not (plain(enable) and (enable == 0 or enable == false))
  local long = on and (not plain(duration) or ns.isNum(duration) and duration * 1000 > SHORT)
  shade(cd, long)
  if on then common(cd, not long and ns.isNum(duration) and duration > 0) end
end
local hooked = false
local function hook()
  if hooked or not hooksecurefunc then return end
  hooked = true
  if type(_G.ActionButton_UpdateCooldown) == "function" then hooksecurefunc("ActionButton_UpdateCooldown", onButton) end
  -- (case vidée : sa recharge est effacée sans passer par la ligne du dessus)
  if type(_G.ClearActionButtonCooldowns) == "function" then hooksecurefunc("ClearActionButtonCooldowns", function(cd) if shades[cd] then shade(cd, false) end end) end
  if type(_G.CooldownFrame_Set) == "function" then hooksecurefunc("CooldownFrame_Set", onSet) end -- (familier, postures)
end

local function put(cd, little, button)
  if not (cd.SetHideCountdownNumbers and cd.SetCountdownFont) or (cd.IsForbidden and cd:IsForbidden() == true) then return end
  if not kept[cd] then
    local s = ask(cd.GetCountdownFontString, cd)
    local o = type(s) == "table" and ask(s.GetFontObject, s)
    local swipe, edge, least = ask(cd.GetDrawSwipe, cd), ask(cd.GetDrawEdge, cd), ask(cd.GetMinimumCountdownDuration, cd)
    kept[cd] = { button = button or ask(cd.GetParent, cd), font = type(o) == "table" and ask(o.GetName, o) or nil, swipe = swipe ~= false, edge = edge == true, least = ns.isNum(least) and least or 0 }
  end
  local was, veil = kept[cd], ns:ConfortOn("cdNumbersVeil")
  local fine = do_(cd, "SetCountdownFont", little and LITTLE or FONT)
  if style() then do_(cd, "SetCountdownFormatter", style()) else do_(cd, "SetCountdownAbbrevThreshold", 600) end
  do_(cd, "SetMinimumCountdownDuration", SHORT)
  fine = do_(cd, "SetHideCountdownNumbers", false) and fine
  -- (le voile ne part que si les chiffres ont bien été acceptés : jamais une recharge sans rien pour la montrer)
  was.common = nil -- (redit au prochain sort)
  if fine then do_(cd, "SetDrawSwipe", veil and was.swipe); do_(cd, "SetDrawEdge", veil and was.edge) end
end
local function back(cd, was)
  if was.font and _G[was.font] then do_(cd, "SetCountdownFont", was.font) end
  if style() then do_(cd, "SetCountdownFormatter", nil) else do_(cd, "SetCountdownAbbrevThreshold", 0) end
  do_(cd, "SetMinimumCountdownDuration", was.least)
  do_(cd, "SetHideCountdownNumbers", tostring(ns.ConfortGetCVar(CVAR)) ~= "1")
  do_(cd, "SetDrawSwipe", was.swipe); do_(cd, "SetDrawEdge", was.edge)
  shade(cd, false)
end
local function all()
  if not ns:ConfortOn("cdNumbers") or type(CreateFont) ~= "function" then return end
  dressFont(); hook()
  for _, b in ipairs(BARS) do
    for i = 1, b[2] do
      local f = _G[b[1] .. i]
      local cd = type(f) == "table" and (rawget(f, "cooldown") or _G[b[1] .. i .. "Cooldown"])
      if type(cd) == "table" then put(cd, b[2] == 10, f); if b[2] == 12 then onButton(f) end end
    end
  end
  for cd in pairs(ours) do put(cd) end
end
-- Une recharge à nous (barre de bijoux) : même décompte que tes barres
function ns.CooldownNumbers(cd)
  ours[cd] = true
  if hooksecurefunc and cd.SetCooldown and not shades[cd] then pcall(hooksecurefunc, cd, "SetCooldown", function(s, a, b) onSet(s, a, b) end) end
  if ns:ConfortOn("cdNumbers") and type(CreateFont) == "function" then dressFont(); put(cd) end
end

ns.ConfortWhen({ "cdNumbers", "cdNumbersSize", "cdNumbersVeil", "cdNumbersGrey" }, function()
  ns.ConfortCalm("cdNumbers", function()
    if ns:ConfortOn("cdNumbers") then all() else for cd, was in pairs(kept) do back(cd, was); kept[cd] = nil end end
  end)
end)
-- Barres arrivées plus tard ; et l'option du jeu changée : il recache alors ses chiffres, on les remet juste après
ns.ConfortEvent("cdNumbers", { "PLAYER_ENTERING_WORLD", "CVAR_UPDATE" }, function(event, name)
  if event == "CVAR_UPDATE" and name ~= CVAR then return end
  C_Timer.After(0, function() ns.ConfortCalm("cdNumbers", all) end)
end)
ns._CooldownNumbers = { shade = function(cd) return shades[cd] end, button = onButton, rules = rules, kept = kept } -- (tests)
