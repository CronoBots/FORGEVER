-- Décompte en chiffres sur les recharges (ConfortRecharges.lua, 01/01/2027)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (ok and "" or "  → " .. tostring(v))); if not ok then fails = fails + 1 end end
-- Un cadre de recharge du jeu, et son outil d'écriture (règles documentées : seuil le plus haut atteint, pas, arrondi, parts)
local function cooldown()
  local c = { swipe = true, edge = true, least = 0, hidden = true, font = "GameFontHighlight" }
  function c:GetCountdownFontString() return { GetFontObject = function() return { GetName = function() return c.font end } end } end
  function c:GetDrawSwipe() return c.swipe end function c:SetDrawSwipe(v) c.swipe = v end
  function c:GetDrawEdge() return c.edge end function c:SetDrawEdge(v) c.edge = v end
  function c:GetMinimumCountdownDuration() return c.least end function c:SetMinimumCountdownDuration(v) c.least = v end
  function c:SetHideCountdownNumbers(v) c.hidden = v end
  function c:SetCountdownFont(v) c.font = v end
  function c:SetCountdownFormatter(v) c.formatter = v end
  function c:SetCountdownAbbrevThreshold(v) c.abbrev = v end
  -- (le jeu ne dessine pas un voile posé ici : vu en jeu le 01/01/2027, « les sorts doivent être assombris comme avant »)
  function c:CreateTexture() error("le voile se pose sur le bouton") end
  c.scripts = {}; function c:HookScript(e, f) c.scripts[e] = f end
  return c
end
local function button(cd)
  local b = { cooldown = cd, icon = { GetDrawLayer = function() return "BACKGROUND", 0 end, SetDesaturated = function(s, v) s.grey = v end }, IconMask = {} }
  function b:CreateTexture(_, layer, _, sub)
    local t = { layer = layer, sub = sub, SetColorTexture = function(s, _, _, _, a) s.dark = a end }
    function t:SetAllPoints(o) t.over = o end function t:AddMaskTexture(m) t.mask = m end
    function t:SetShown(v) t.on = v end function t:Hide() t.on = false end
    return t
  end
  return b
end
Enum = Enum or {}; Enum.NumericRuleFormatRounding = { Nearest = 0, Up = 1, Down = 2 }
local function round(v, step, how) if not step then return v end v = v / step; return (how == 1 and math.ceil(v) or how == 2 and math.floor(v) or math.floor(v + 0.5)) * step end
C_StringUtil = C_StringUtil or {}
C_StringUtil.CreateNumericRuleFormatter = function()
  local f = {}
  function f:SetBreakpoints(b) f.b = b end
  function f:FormatNumber(v)
    local r
    for _, x in ipairs(f.b) do if v >= x.threshold then r = x end end
    v = round(v, r.step, r.rounding)
    if not r.components then return (r.format:format(math.floor(v))) end
    local t = {}
    for i, c in ipairs(r.components) do local n = v; if c.div then n = n / c.div end if c.mod then n = n % c.mod end t[i] = math.floor(round(n, c.step, c.rounding)) end
    return (r.format:format(table.unpack(t)))
  end
  return f
end
hooksecurefunc = function(a, b, c)
  local t, n, f = _G, a, b; if type(a) == "table" then t, n, f = a, b, c end
  local o = t[n]; t[n] = function(...) local r = o(...); f(...); return r end
end
local INFO = { isActive = false, duration = 0, isOnGCD = false }
C_ActionBar = C_ActionBar or {}; C_ActionBar.GetActionCooldown = function() return INFO end
function ActionButton_UpdateCooldown() end
function CooldownFrame_Set() end
CreateFont = function(name) local f = { SetFont = function() end, SetTextColor = function() end }; _G[name] = f return f end
local CD, PET = cooldown(), cooldown()
ActionButton1, PetActionButton3 = button(CD), button(PET); ActionButton1.action = 1
function ClearActionButtonCooldowns() end
GameFontHighlight = GameFontHighlight or {}
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
check("allumé au départ", ns:ConfortOn("cdNumbers") == true); ns:SetConfort("cdNumbers", false); RunTimers()
check("coupé : rien n'est touché", not ns:ConfortOn("cdNumbers") and CD.hidden and CD.swipe and CD.font == "GameFontHighlight")
ns:SetConfort("cdNumbers", true); RunTimers()
check("allumé : les chiffres, sans le voile", CD.hidden == false and CD.swipe == false and CD.edge == false and CD.font == "FORGEVERRechargeFont")
check("… sur la barre du familier aussi", PET.hidden == false)
check("petits boutons du familier : plus petit", PET.font == "FORGEVERRechargeFontPetite", PET.font)
-- L'icône assombrie : un vrai temps de recharge, pas le temps d'attente commun ; en combat, la durée est secrète
local function dark() ActionButton_UpdateCooldown(ActionButton1); local t = ns._CooldownNumbers.shade(CD); return t ~= nil and t.on == true end
check("sort prêt : pas assombri", not dark())
INFO = { isActive = true, duration = 120, isOnGCD = false }; check("il attend : assombri", dark())
local V = ns._CooldownNumbers.shade(CD)
check("voile : sur l'icône, juste au-dessus, coins arrondis, aussi sombre que celui du jeu", V.over == ActionButton1.icon and V.layer == "BACKGROUND" and V.sub == 1 and V.mask == ActionButton1.IconMask and V.dark == 0.55)
check("icône en gris tant qu'il attend", ActionButton1.icon.grey == true)
ActionButton1.icon.grey = false; check("bouton redessiné par le jeu : de nouveau en gris", dark() and ActionButton1.icon.grey == true)
CD.scripts.OnCooldownDone(); check("recharge finie : l'icône se rallume, en couleurs", V.on == false and ActionButton1.icon.grey == false)
ns:SetConfort("cdNumbersGrey", false); RunTimers(); check("gris coupé : le voile seul", dark() and ActionButton1.icon.grey == false); ns:SetConfort("cdNumbersGrey", true); RunTimers()
CD.IsShown = function() return true end; dark(); CD.scripts.OnHide(); check("barre entière cachée : le voile reste", V.on == true)
CD.IsShown = function() return false end; CD.scripts.OnHide(); check("recharge cachée par le jeu : pareil", V.on == false)
dark(); ClearActionButtonCooldowns(CD); check("case vidée : pareil", V.on == false)
INFO = { isActive = true, duration = 1.5, isOnGCD = true }; check("temps d'attente commun : pas assombri", not dark())
check("… mais le voile du jeu le montre (le clic est encore refusé)", CD.swipe == true and CD.edge == true)
INFO = { isActive = true, duration = 120, isOnGCD = false }; dark(); check("vraie recharge : les chiffres, sans le voile", CD.swipe == false and CD.edge == false)
INFO = { isActive = true, duration = 1.5, isOnGCD = true }; dark(); ns:SetConfort("cdNumbersSize", "large"); RunTimers()
check("réglage changé pendant l'attente : le voile reste", CD.swipe == true); ns:SetConfort("cdNumbersSize", "normal"); RunTimers()
INFO = { isActive = false, duration = 0 }; dark(); check("sort prêt : plus de voile", CD.swipe == false)
issecretvalue = function(v) return v == "secret" end
INFO = { isActive = true, duration = "secret", isOnGCD = true }; check("en combat, temps d'attente commun : le voile, pas assombri", not dark() and CD.swipe == true)
INFO = { isActive = true, duration = "secret", isOnGCD = false }; check("en combat, vraie recharge : assombri, sans le voile", dark() and CD.swipe == false)
issecretvalue = nil
CooldownFrame_Set(PET, 0, 10, 1); check("familier : assombri", ns._CooldownNumbers.shade(PET).on == true)
CooldownFrame_Set(PET, 0, 1.5, 1); check("familier, attente commune : le voile", PET.swipe == true and ns._CooldownNumbers.shade(PET).on == false)
CooldownFrame_Set(PET, 0, 0, 1); check("familier prêt : plus de voile", PET.swipe == false)
check("le temps d'attente commun ne clignote pas", CD.least == 2000, CD.least)
local f = CD.formatter
check("le jeu reçoit nos règles", f ~= nil)
for _, w in ipairs({ { 3.2, "|cffff55444|r" }, { 8.1, "|cffffd24a9|r" }, { 42, "|cffffd24a42|r" }, { 59.4, "|cffffd24a60|r" }, { 95, "|cffc8ccd81:35|r" }, { 120, "|cffc8ccd82:00|r" }, { 119.3, "|cffc8ccd82:00|r" }, { 700, "|cffc8ccd812m|r" }, { 3600, "|cffc8ccd81h|r" }, { 5000, "|cffc8ccd82h|r" } }) do
  check(w[1] .. " s → " .. w[2], f and f:FormatNumber(w[1]) == w[2], f and f:FormatNumber(w[1]))
end
ns:SetConfort("cdNumbersVeil", true); RunTimers(); check("voile gardé si on le demande", CD.swipe == true and CD.hidden == false)
-- L'option du jeu change : il recache ses chiffres, on les remet
CD.hidden = true; FireEvent("CVAR_UPDATE", "countdownForCooldowns", "0"); RunTimers(); check("option du jeu changée : les chiffres reviennent", CD.hidden == false)
-- Une recharge à nous (barre de bijoux)
local MINE = cooldown(); local MB = button(MINE); MINE.GetParent = function() return MB end; MINE.SetCooldown = function() end
ns:SetConfort("cdNumbersVeil", false); RunTimers()
ns.CooldownNumbers(MINE); check("barre de bijoux : même décompte", MINE.hidden == false)
MINE:SetCooldown(0, 90); check("barre de bijoux : assombrie aussi", ns._CooldownNumbers.shade(MINE).on == true and ns._CooldownNumbers.shade(MINE).over == MB.icon)
MINE:SetCooldown(0, 0); check("… et rallumée", ns._CooldownNumbers.shade(MINE).on == false)
ns:SetConfort("cdNumbersVeil", false); ns:SetConfort("cdNumbers", false); RunTimers()
check("coupé : plus rien d'assombri", ns._CooldownNumbers.shade(CD).on == false)
check("coupé : tout est rendu comme avant", CD.hidden == true and CD.swipe and CD.edge and CD.font == "GameFontHighlight" and CD.least == 0 and CD.formatter == nil, CD.font)
if fails > 0 then error(fails .. " échec(s)") end
print("RECHARGES : OK")
