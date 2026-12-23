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
local GOLD = { 1, 0.82, 0.3 }
local ordinal = ns.Ordinal -- (Commun.lua)

-- Classement de vitesse des donjons (ns:DungeonRanking) : un donjon par ligne, le podium de la guilde, le record et ta
-- place ; tout le classement au survol. Les temps comptés d'une autre façon (Réglages › « Le temps part ») à part.
local MODE_TXT = { entry = "dès l'entrée", kill = "au premier ennemi vaincu", boss = "au premier boss" }
local short, colored = ns.ShortName, ns.ClassColoredName -- (Commun.lua)
GUILD_TABS.speed = function()
  local mode = ns.RunStartMode and ns.RunStartMode() or "entry"
  local all = ns.RankAll and ns.RankAll()
  if all and not ns:ConfortOn("worldRank") then return {}, ns.WORLD_OFF end
  local rank = ns.DungeonRanking and ns:DungeonRanking(mode, all) or {}
  local clock = ns.RunClock
  local list = {}
  local first, done, chase = 0, 0, {}
  for _, d in ipairs(rank) do
    local podium, mine, place = {}, nil, nil
    for i, x in ipairs(d.list) do
      if i <= 3 then podium[#podium + 1] = i .. ". " .. colored(x) .. " " .. clock(x.s) end
      if x.me and not mine then mine, place = x, i end
    end
    if mine then
      done = done + 1
      if place == 1 then first = first + 1
      else chase[#chase + 1] = { _s = mine.s - d.list[1].s, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", title = d.name, sub = FrEn("Record : ", "Record: ") .. short(d.list[1].name) .. " · " .. clock(d.list[1].s), right = "-" .. clock(math.max(1, mine.s - d.list[1].s)), color = GOLD } end
    end
    local tip = {}
    -- (tous les joueurs : les 20 premiers, puis toi)
    for i, x in ipairs(d.list) do if i <= 20 or x.me then tip[#tip + 1] = i .. ". " .. short(x.name) .. " · " .. clock(x.s) .. (x.me and (" (" .. FrEn("toi", "you") .. ")") or "") end end
    list[#list + 1] = { title = d.name, quality = 1, noWish = true, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
      sub = table.concat(podium, "  ·  "), right = clock(d.list[1].s),
      right2 = mine and string.format(FrEn("toi : %s (%s / %d)", "you: %s (%s / %d)"), clock(mine.s), ordinal(place), #d.list) or FrEn("pas encore fini", "not finished yet"),
      rightColor = place == 1 and GOLD or nil, tip = d.name, tipLines = tip }
  end
  if #list == 0 then
    return {}, FrEn("Aucun temps pour l'instant. Finis un donjon : ton record s'ajoute ici, avec ceux des autres joueurs qui ont l'addon. Temps comptés ",
      "No times yet. Finish a dungeon: your record shows up here, with those of the other players who have the addon. Times counted ") .. FrEn(MODE_TXT[mode], ({ entry = "from entry", kill = "from the first kill", boss = "from the first boss" })[mode]) .. "."
  end
  if hub.page == "guild" and ns._GuildPageKey() == "g:speed" then
    table.sort(chase, function(a, b) if a._s ~= b._s then return a._s < b._s end return a.title < b.title end)
    ns._Hero({ icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", over = FrEn("Tes records de vitesse", "Your speed records"), title = all and ns.N(first, FrEn("record à toi, tous joueurs confondus", "record of yours, all players included"), FrEn("records à toi, tous joueurs confondus", "records of yours, all players included"))
        or ns.N(first, FrEn("record de guilde à toi", "guild record of yours"), FrEn("records de guilde à toi", "guild records of yours")),
      line = FrEn("Temps comptés ", "Times counted ") .. FrEn(MODE_TXT[mode], ({ entry = "from entry", kill = "from the first enemy killed", boss = "from the first boss" })[mode]), pct = first / #list * 100,
      stats = { { done, FrEn("donjons finis par toi", "dungeons you finished"), nil, ns.FrEn("donjon fini par toi", "dungeon you finished") }, { #list, FrEn("donjons classés", "dungeons ranked"), nil, ns.FrEn("donjon classé", "dungeon ranked") }, { #list - done, FrEn("à finir pour y entrer", "to finish to be listed") } },
      head = FrEn("Records à ta portée", "Records within reach"), rows = chase, none = done > 0 and FrEn("Tous tes temps sont des records !", "All your times are records!") or FrEn("Finis un donjon pour entrer dans le classement.", "Finish a dungeon to get listed.") })
  end
  return list
end

end)
