-- Guilde : les membres à droite de la vue d'ensemble (21/12/2026, « pour l'onglet guilde avoir les membres en ligne sur la
-- droite comme ceci ») : états, groupes repliables, préférés, recherche, clics.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
WFO_DB = { optsV = 14, opts = {}, usageMode = "all" }
GUILD_ROSTER = {
  { "Drakotan-Hurlesang", "Officier", 1, 60, "", "Orgrimmar", "", "", true, 0, "HUNTER" },
  { "Thrallia-Hurlesang", "Membre", 3, 60, "", "Tanaris", "", "", true, 0, "PRIEST" },
  { "Absente-Hurlesang", "Membre", 3, 60, "", "Orgrimmar", "", "", true, 1, "MAGE" },
  { "Brakk-Hurlesang", "Membre", 3, 60, "", "", "", "", true, 2, "WARRIOR" },
}
for i = 1, 60 do GUILD_ROSTER[#GUILD_ROSTER + 1] = { string.format("Loin%02d-Hurlesang", i), "Membre", 3, 40, "", "", "", "", false, 0, "ROGUE" } end
local LAST = { 0, 3, 2, 5 }
function GetGuildRosterLastOnline() return LAST[1], LAST[2], LAST[3], LAST[4] end
ns = LoadAddon("FORGEVER"); FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
ns:ShowHub("g:overview"); RunTimers()
local C = ns._ContactsFrame
check("la colonne est là", C and C:IsShown())
local function names() local t = {} for _, x in ipairs(ns._ContactRows()) do t[#t + 1] = x.group and (x.group .. x.n) or ns.ShortName(x.name) end return table.concat(t, " ") end
check("toi en tête, pas dans la liste ; hors ligne repliés", names() == "on3 Absente Brakk Thrallia off60", names())
local R = ns:GuildRoster()
local function st(n) for k, r in pairs(R) do if ns.ShortName(k) == n then return ns._ContactState(r) end end end
check("en ligne : sa zone", st("Thrallia") == "Tanaris", st("Thrallia"))
check("absente", st("Absente") == "Absent · Orgrimmar", st("Absente"))
check("occupé, zone inconnue", st("Brakk") == "Occupé", st("Brakk"))
check("hors ligne depuis des mois", st("Loin01") == "Hors ligne depuis 3 mois", st("Loin01"))
LAST = { 0, 0, 1, 5 }; check("… un jour, au singulier", st("Loin01") == "Hors ligne depuis 1 jour", st("Loin01"))
LAST = { 0, 0, 0, 0 }; check("… moins d'une heure", st("Loin01") == "Hors ligne depuis moins d'une heure", st("Loin01"))
local keep = GetGuildRosterLastOnline; GetGuildRosterLastOnline = nil
check("fonction du jeu absente : « Hors ligne »", st("Loin01") == "Hors ligne", st("Loin01")); GetGuildRosterLastOnline = keep

local function row(what) for _, b in ipairs(C.rows) do if b.x and (b.x.group == what or (b.x.name and ns.ShortName(b.x.name) == what)) then return b end end end
local b = row("Brakk"); b.star._scripts.OnClick(b.star)
check("étoile : dans les préférés, avec ceux en ligne comptés", names() == "fav1 Brakk on2 Absente Thrallia off60", names())
b = row("off"); b._scripts.OnClick(b, "LeftButton")
check("clic sur « Hors ligne » : déplié", #ns._ContactRows() == 66, #ns._ContactRows())
C._scripts.OnMouseWheel(C, -100); check("défilement jusqu'au dernier", row("Loin60") ~= nil)
b = row("Loin60"); b._scripts.OnEnter(b); b._scripts.OnLeave(b)
C._scripts.OnMouseWheel(C, 100); b = row("off") or row("on"); check("… et retour en haut", row("fav") ~= nil)

-- Clic droit : chuchoter, inviter
local entries, choose; ns._OpenChoiceMenu = function(_, e, f) entries, choose = e, f end
local invited, told; C_PartyInfo = C_PartyInfo or {}; C_PartyInfo.InviteUnit = function(n) invited = n end
ns.WhisperReady = function(n) told = n end
b = row("Thrallia"); b._scripts.OnClick(b, "RightButton")
check("menu : quatre choix", #entries == 5, #entries)
check("rien d'envoyé à l'ouverture du menu", not invited and not told)
choose("invite"); choose("tell"); check("inviter, chuchoter : le bon nom", invited == "Thrallia-Hurlesang" and told == "Thrallia-Hurlesang", tostring(invited))
-- Recherche
C.find:SetText("tanar"); C.find._scripts.OnTextChanged(C.find, true); RunTimers()
check("recherche par zone", names() == "on1 Thrallia", names())
C.find:SetText(""); C.find._scripts.OnTextChanged(C.find, true); RunTimers()
b = row("Thrallia"); b._scripts.OnClick(b, "LeftButton"); RunTimers()
check("clic : sa fiche", WFOHubFrame.page == "guild" and WFOHubFrame.gMember and tostring(WFOHubFrame.gMember):find("Thrallia") ~= nil, WFOHubFrame.gMember)
check("autre page : la colonne part avec le chat", C._parent and not C._parent:IsShown())
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
print("CONTACTS DE GUILDE OK")
