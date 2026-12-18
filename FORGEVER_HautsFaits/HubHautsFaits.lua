-- FORGEVER — Hauts faits : la page de la guilde (Classements › Hauts faits) ; données : HautsFaits.lua, même module.
-- Sans le module Guilde, pas de page (le message s'affiche quand même).
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Hauts faits : la table partagée de FORGEVER, Data.lua)
if ns.AddGuildView then ns.AddGuildView("g:speed", { "g:ach", "Hauts faits", "Interface\\Icons\\Achievement_Level_60", desc = "Tes hauts faits, la guilde et les joueurs de l'addon croisés" }) end
ns.DeferModule("guild", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local GUILD_TABS = ns._GuildTabs
if not GUILD_TABS then return end
local FrEn = ns.FrEn
local GOLD, GREEN = { 1, 0.82, 0.3 }, { 0.35, 1, 0.45 }
local function int(n) return ns.isNum(n) and ns.BigNum(n) or "—" end
local function ordinal(n)
  local en = (n % 100 >= 11 and n % 100 <= 13) and "th" or ({ "st", "nd", "rd" })[n % 10] or "th"
  return n .. FrEn(n == 1 and "er" or "e", en)
end
local function short(n) return (tostring(n or "?"):match("^[^%-]+")) end
local function colored(x)
  local c = x.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[x.class]
  return (c and c.colorStr) and ("|c" .. c.colorStr .. short(x.name) .. "|r") or short(x.name)
end
-- Hauts faits (HautsFaits.lua) : tes points, ceux de la guilde, puis tous les joueurs de l'addon croisés ; ensuite
-- chaque haut fait, obtenus d'abord, avec l'avancement de ceux qui se comptent
local function rankRows(list, rows)
  local myPlace
  for i, x in ipairs(rows) do if x.me and not myPlace then myPlace = i end end
  for i, x in ipairs(rows) do
    if i <= 10 or x.me then
      list[#list + 1] = { title = i .. ". " .. colored(x), quality = 1, noWish = true, icon = "Interface\\Icons\\Achievement_Level_60",
        sub = string.format(FrEn("%d hauts faits", "%d achievements"), x.n or 0), right = int(x.p) .. " pts",
        rightColor = i == 1 and GOLD or (x.me and GREEN or nil) }
    end
  end
  return myPlace
end
GUILD_TABS.ach = function()
  local list = {}
  if not (ns.ConfortOn and ns:ConfortOn("achievements")) then
    return {}, FrEn("Les hauts faits sont coupés. Allume-les dans Réglages › Alertes › Hauts faits : tes étapes déjà faites sont notées tout de suite, les suivantes s'annoncent comme dans le jeu.",
      "Achievements are off. Turn them on in Settings › Alerts › Achievements: what you already did is noted at once, the next ones pop up like in the game.")
  end
  local p, n, total = ns.AchievementTotals()
  local guild = ns:AchievementRanking(true)
  local all = ns:AchievementRanking(false)
  list[#list + 1] = { header = FrEn("Classement de la guilde", "Guild ranking") }
  local gp = rankRows(list, guild)
  list[#list + 1] = { header = FrEn("Joueurs de l'addon croisés", "Addon players you met") }
  local ap = rankRows(list, all)
  list[#list + 1] = { header = string.format(FrEn("Tes hauts faits : %d / %d · %d points", "Your achievements: %d / %d · %d points"), n, total, p) }
  local c = ns.ConfortChar() or {}
  local got = type(c.ach) == "table" and c.ach or {}
  local order = {}
  local at = {}
  for i, a in ipairs(ns.ACHIEVEMENTS or {}) do order[#order + 1] = a; at[a] = i end
  -- (obtenus d'abord, puis l'ordre de la liste)
  table.sort(order, function(a, b)
    local x, y = got[a.id] and 1 or 0, got[b.id] and 1 or 0
    if x ~= y then return x > y end
    return at[a] < at[b]
  end)
  for _, a in ipairs(order) do
    local when = got[a.id]
    local sub = a.desc
    if not when and a.prog then
      local ok, v, goal = pcall(a.prog)
      if ok and ns.isNum(v) and ns.isNum(goal) then sub = sub .. "  ·  " .. int(math.min(v, goal)) .. " / " .. int(goal) end
    end
    list[#list + 1] = { title = a.name, quality = when and 1 or 0, noWish = true, icon = a.icon, sub = sub, right = a.points .. " pts",
      right2 = when and date(FrEn("obtenu le %d/%m/%Y", "earned %m/%d/%Y"), when) or nil, rightColor = when and GOLD or { 0.5, 0.5, 0.5 }, dim = not when or nil }
  end
  hub.pageSub:SetText(string.format(FrEn("Tu es %s dans ta guilde et %s parmi les %d joueurs de l'addon que tu connais.", "You are %s in your guild and %s among the %d addon players you know."),
    gp and ordinal(gp) or "-", ap and ordinal(ap) or "-", #all))
  return list
end
end)
