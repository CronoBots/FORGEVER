-- FORGEVER — Guilde : classement de vitesse des donjons (sorti de HubGuildePvp.lua le 18/12/2026). Données :
-- ns:DungeonRanking (ConfortCourse.lua). Le classement JcJ et celui des hauts faits viennent de leur module.
--
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Guilde : la table partagée de FORGEVER, Data.lua)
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

-- Classement de vitesse des donjons (ns:DungeonRanking) : un donjon par ligne, le podium de la guilde, le record et ta
-- place ; tout le classement au survol. Les temps comptés d'une autre façon (Réglages › « Le temps part ») à part.
local MODE_TXT = { entry = "dès l'entrée", kill = "au premier ennemi vaincu", boss = "au premier boss" }
local function short(n) return (tostring(n or "?"):match("^[^%-]+")) end
local function colored(x)
  local c = x.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[x.class]
  return (c and c.colorStr) and ("|c" .. c.colorStr .. short(x.name) .. "|r") or short(x.name)
end
GUILD_TABS.speed = function()
  local mode = ns.RunStartMode and ns.RunStartMode() or "entry"
  local rank = ns.DungeonRanking and ns:DungeonRanking(mode) or {}
  local clock = ns.RunClock
  local list = {}
  for _, d in ipairs(rank) do
    local podium, mine, place = {}, nil, nil
    for i, x in ipairs(d.list) do
      if i <= 3 then podium[#podium + 1] = i .. ". " .. colored(x) .. " " .. clock(x.s) end
      if x.me and not mine then mine, place = x, i end
    end
    local tip = {}
    for i, x in ipairs(d.list) do tip[#tip + 1] = i .. ". " .. short(x.name) .. " · " .. clock(x.s) .. (x.me and (" (" .. FrEn("toi", "you") .. ")") or "") end
    list[#list + 1] = { title = d.name, quality = 1, noWish = true, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
      sub = table.concat(podium, "  ·  "), right = clock(d.list[1].s),
      right2 = mine and string.format(FrEn("toi : %s (%s / %d)", "you: %s (%s / %d)"), clock(mine.s), ordinal(place), #d.list) or FrEn("pas encore fini", "not finished yet"),
      rightColor = place == 1 and GOLD or nil, tip = d.name, tipLines = tip }
  end
  if #list == 0 then
    return {}, FrEn("Aucun temps pour l'instant. Finis un donjon : ton record s'ajoute ici, avec ceux des membres qui ont l'addon. Temps comptés ",
      "No times yet. Finish a dungeon: your record shows up here, with those of members who have the addon. Times counted ") .. FrEn(MODE_TXT[mode], ({ entry = "from entry", kill = "from the first kill", boss = "from the first boss" })[mode]) .. "."
  end
  return list
end

end)
