-- Noms de Forever : pas de royaume, « Prénom Nom- » dans la liste de la guilde, UnitName ne rend que le prénom
dofile("tools/test/test_drakotan.lua")
local function check(c, m) print((c and "ok   " or "ÉCHEC ") .. m) end
function GetNormalizedRealmName() return "" end
function GetRealmName() return "" end
function IsInGuild() return true end
function GetGuildInfo() return "Emotionally Unstable", "Membre", 3 end
GUILD_ROSTER = {
  { "Drakotan Hurlesang-", "Member", 3, 60, "", "Orgrimmar", "", "", true, 0, "HUNTER" },
  { "Akkaross Sham-", "Member", 3, 60, "", "", "", "", false, 0, "SHAMAN" },
}
function GetNumGuildMembers() return #GUILD_ROSTER end
function GetGuildRosterInfo(i) return table.unpack(GUILD_ROSTER[i]) end
NOW = (NOW or 0) + 10
check(ns.GuildMe() == "Drakotan Hurlesang", "mon nom de guilde : " .. tostring(ns.GuildMe()))
check(ns.ShortName("Akkaross Sham-") == "Akkaross Sham", "nom affiché sans tiret : " .. ns.ShortName("Akkaross Sham-"))
check(ns.GuildFullName("Akkaross Sham-") == "Akkaross Sham", "clé sans tiret")
ns:UpdateMyRecord()
local mine = ns:MyChars()["Drakotan Hurlesang"]
check(mine ~= nil, "ma fiche est rangée sous mon nom de guilde")
