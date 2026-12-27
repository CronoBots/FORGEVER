-- FORGEVER — Guilde : la page « Gestion » (27/12/2026, outils d'officier du tableau de bord). Une vue de la page
-- Membres (choix « Voir ») : qui n'est plus venu depuis longtemps, et ce qu'il manque à la guilde pour ses raids, avec
-- une annonce de recrutement toute prête à copier.
--   * ns.GuildManage() : les chiffres, sans rien dessiner (tests) ;
--   * rien n'est envoyé : l'annonce s'ouvre dans une fenêtre de texte, le joueur la copie et la poste lui-même ;
--   * personne n'est renvoyé d'ici : la page montre, l'officier décide dans la fenêtre de guilde du jeu.
-- « Qui est encore libre cette semaine » reste sur la page des raids : un lien y mène.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Guilde : la table partagée de FORGEVER, Data.lua)
ns.DeferModule("guild", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local GUILD_TABS = ns._GuildTabs
if not GUILD_TABS then return end

local FrEn = ns.FrEn
local AWAY_DAYS = 30
-- Part des rôles sous laquelle la guilde en cherche (un raid de 40 : environ 4 tanks et 10 soigneurs)
local NEED = { T = 8, H = 20 }
local CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local ROLE_ICON = { T = "Interface\\Icons\\Ability_Defend", H = "Interface\\Icons\\Spell_Holy_Heal", D = "Interface\\Icons\\Ability_DualWield" }

local function maxLevel() return (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60 end
local function plural(n, one, many) return n > 1 and many or one end
local function classLabel(c) return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c or ""]) or c or "?" end

-- « 3 mois », « 2 ans », « 12 jours »
function ns.AwayText(days)
  if days >= 365 then local n = math.floor(days / 365); return n .. " " .. FrEn(plural(n, "an", "ans"), plural(n, "year", "years")) end
  if days >= 30 then local n = math.floor(days / 30); return n .. " " .. FrEn("mois", plural(n, "month", "months")) end
  local n = math.max(1, math.floor(days))
  return n .. " " .. FrEn(plural(n, "jour", "jours"), plural(n, "day", "days"))
end

function ns.GuildManage()
  local maxLvl = maxLevel()
  local roster, members = ns:GuildRoster(), ns:GuildMembersAndMe()
  local M = { away = {}, lacking = {}, known = false }
  -- Une personne : son principal et ses rerolls (fiches de l'addon) ; sans fiche, chaque personnage compte seul
  local memberOf = {}
  for _, p in ipairs(ns.GuildPlayers and ns:GuildPlayers() or {}) do
    memberOf[p.main] = p.main
    for _, n in ipairs(p.chars) do memberOf[n] = p.main end
  end
  -- Absents : la personne l'est quand aucun de ses personnages n'est venu ; elle est montrée par son plus haut niveau
  local who = {}
  for name, r in pairs(roster) do
    local key = memberOf[name] or name
    local d = ns.GuildAwayDays(r)
    if d ~= nil and not r.online then M.known = true end -- (le jeu a donné la dernière connexion d'un absent)
    local w = who[key]
    if not w then w = { days = d, name = name, r = r, chars = 0 }; who[key] = w end
    w.chars = w.chars + 1
    if d == nil then w.unknown = true elseif w.days == nil or d < w.days then w.days = d end
    if (r.level or 0) > (w.r.level or 0) or (name == key and (r.level or 0) == (w.r.level or 0)) then w.name, w.r = name, r end
  end
  for _, w in pairs(who) do
    if not w.unknown and w.days and w.days >= AWAY_DAYS then
      M.away[#M.away + 1] = { name = w.name, class = w.r.class, level = w.r.level, rank = w.r.rank, days = w.days, chars = w.chars }
    end
  end
  table.sort(M.away, function(a, b) if a.days ~= b.days then return a.days > b.days end return a.name < b.name end)
  -- Rôles des joueurs prêts pour le raid (tableau de bord) et classes rares au niveau maximum
  local R = ns.GuildBoard().ready
  M.ready, M.roles = R.n, R.roles
  M.share = {}
  for _, k in ipairs({ "T", "H", "D" }) do M.share[k] = R.n > 0 and (R.roles[k] or 0) / R.n * 100 or 0 end
  M.wanted = {}
  if R.n >= 5 then for _, k in ipairs({ "T", "H" }) do if M.share[k] < NEED[k] then M.wanted[#M.wanted + 1] = k end end end
  local byClass = {}
  for _, r in pairs(roster) do if (r.level or 0) >= maxLvl and r.class then byClass[r.class] = (byClass[r.class] or 0) + 1 end end
  for _, c in ipairs(CLASS_ORDER) do
    local n = byClass[c] or 0
    if n <= 1 then M.lacking[#M.lacking + 1] = { class = c, n = n } end
  end
  return M
end

-- L'annonce : les classes qui manquent, les rôles cherchés ; à copier, jamais envoyée d'ici
function ns.GuildRecruitText(M)
  M = M or ns.GuildManage()
  local okG, guild = pcall(function() return GetGuildInfo and GetGuildInfo("player") end)
  guild = okG and ns.isStr(guild) and guild ~= "" and guild or FrEn("Notre guilde", "Our guild")
  local parts = {}
  local classes = {}
  for _, x in ipairs(M.lacking) do classes[#classes + 1] = classLabel(x.class) end
  if #classes > 0 then parts[#parts + 1] = table.concat(classes, ", ") end
  local ROLE = { T = FrEn("tanks", "tanks"), H = FrEn("soigneurs", "healers") }
  local roles = {}
  for _, k in ipairs(M.wanted) do roles[#roles + 1] = ROLE[k] end
  if #roles > 0 then parts[#parts + 1] = table.concat(roles, FrEn(" et ", " and ")) end
  local want = #parts > 0 and table.concat(parts, FrEn(" ; ", "; ")) or FrEn("toutes les classes", "all classes")
  local me = ns.ShortName(ns.GuildMe() or "")
  return string.format(FrEn("<%s> recrute pour ses raids : %s. Chuchote %s pour en parler !", "<%s> is recruiting for its raids: %s. Whisper %s to talk about it!"), guild, want, me)
end

GUILD_TABS.manage = function()
  local M = ns.GuildManage()
  local maxLvl = maxLevel()
  local list = {}
  hub.pageSub:SetText(FrEn("Qui n'est plus venu, et ce qu'il manque à la guilde pour ses raids. Rien n'est envoyé ni changé d'ici.",
    "Who stopped coming, and what the guild lacks for its raids. Nothing is sent or changed from here."))

  -- 1. Absents depuis longtemps
  list[#list + 1] = { header = FrEn("Absents depuis plus d'un mois", "Away for over a month"), count = #M.away }
  if not M.known then
    list[#list + 1] = { title = FrEn("Dernières connexions pas encore lues", "Last logins not read yet"), quality = 1, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
      sub = FrEn("Ouvre une fois la fenêtre de guilde du jeu (touche J), puis reviens ici.", "Open the game's guild window once (J key), then come back here.") }
  elseif #M.away == 0 then
    list[#list + 1] = { title = FrEn("Personne : tout le monde est passé ce mois-ci", "Nobody: everyone came by this month"), quality = 2, icon = "Interface\\RaidFrame\\ReadyCheck-Ready" }
  end
  for _, a in ipairs(M.away) do
    list[#list + 1] = { key = "mg:away:" .. a.name, rawTitle = true, title = ns.ShortName(a.name), titleColor = classColor(a.class), icon = classIcon(a.class), quality = 1,
      sub = FrEn("Niv ", "Lvl ") .. (a.level or "?") .. (ns.isStr(a.rank) and a.rank ~= "" and (" · " .. a.rank) or "")
        .. (a.chars > 1 and (" · " .. a.chars .. FrEn(" personnages", " characters")) or ""),
      right = ns.AwayText(a.days), right2 = FrEn("sans se connecter", "without logging in"),
      color = a.days >= 90 and { 1, 0.45, 0.4 } or { 1, 0.82, 0.3 },
      onClick = function() ns._GuildOpenSheet(a.name) end, tip = "Clic : sa fiche" }
  end

  -- 2. Recrutement
  list[#list + 1] = { header = string.format(FrEn("Recrutement · %d %s au niveau %d", "Recruitment · %d %s at level %d"), M.ready,
    FrEn(plural(M.ready, "joueur prêt", "joueurs prêts"), plural(M.ready, "player ready", "players ready")), maxLvl) }
  local ROLE = { T = FrEn("Tanks", "Tanks"), H = FrEn("Soigneurs", "Healers"), D = "DPS" }
  for _, k in ipairs({ "T", "H", "D" }) do
    local low = NEED[k] and M.ready >= 5 and M.share[k] < NEED[k]
    list[#list + 1] = { key = "mg:role:" .. k, rawTitle = true, title = ROLE[k], quality = 1, icon = ROLE_ICON[k],
      sub = low and ("|cffffd100" .. FrEn("La guilde en manque pour un raid", "The guild is short of them for a raid") .. "|r") or nil,
      right = tostring(M.roles[k] or 0), right2 = string.format("%.0f %%", M.share[k]), pct = M.share[k] }
  end
  for _, x in ipairs(M.lacking) do
    list[#list + 1] = { key = "mg:class:" .. x.class, rawTitle = true, title = classLabel(x.class), titleColor = classColor(x.class), icon = classIcon(x.class), quality = 1,
      sub = string.format(x.n == 0 and FrEn("Aucun au niveau %d", "None at level %d") or FrEn("Un seul au niveau %d", "Only one at level %d"), maxLvl),
      right = tostring(x.n), color = x.n == 0 and { 1, 0.45, 0.4 } or { 1, 0.82, 0.3 } }
  end
  list[#list + 1] = { key = "mg:ad", title = FrEn("Préparer une annonce de recrutement", "Prepare a recruitment message"), quality = 3, icon = "Interface\\Icons\\INV_Letter_15",
    sub = FrEn("Un texte tout prêt avec ce qui manque : tu le copies et tu le postes où tu veux.", "A ready text with what is missing: copy it and post it where you like."),
    right = FrEn("Ouvrir", "Open") .. " ›",
    onClick = function()
      ns:ShowText(FrEn("Annonce de recrutement", "Recruitment message"), FrEn("Ctrl+C pour copier, puis colle-la dans la discussion.", "Ctrl+C to copy, then paste it in chat."), ns.GuildRecruitText(M))
    end, tip = FrEn("Rien n'est envoyé : la fenêtre te laisse copier le texte", "Nothing is sent: the window lets you copy the text") }

  -- 3. Lien : qui est encore libre cette semaine (page des raids)
  list[#list + 1] = { header = FrEn("Raids de la semaine", "This week's raids") }
  list[#list + 1] = { key = "mg:free", title = FrEn("Qui est encore libre cette semaine", "Who is still free this week"), quality = 1, icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
    sub = FrEn("Raid par raid : qui est déjà enregistré, qui peut encore venir.", "Raid by raid: who is already saved, who can still come."),
    right = FrEn("Prochains raids", "Upcoming raids") .. " ›", onClick = function() ns:ShowHub("g:events") end }
  return list
end
end)
