-- Banque de guilde vidée par un autre membre (constaté le 09/12/2026 : « Mis à jour par Orizine Morka », 0/98 cases,
-- 0 or) : une version 3.9.3 lit la banque avant la réponse du jeu et envoie une copie vide à toute la guilde.
--  * copie vide reçue (aucun objet, 0 or) : la banque connue est gardée, ses onglets aussi ;
--  * copie vide déjà enregistrée : elle ne compte pas comme à jour (heure 0 dans la demande), et une vraie copie,
--    même plus ancienne, la remplace ;
--  * ta propre lecture vide (réponse du jeu pas arrivée) ne remplace pas la banque connue et n'est pas envoyée ;
--  * banque vidée pour de bon (objets retirés, or restant) : la nouvelle copie fait foi.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local now = time()
local b = ns:GBank()
local function bank() return b.contents["Banque de guilde"] end

-- Banque connue : 2 onglets, de l'or
local function known(t)
  b.contents["Banque de guilde"] = { items = { [12202] = 16, [7910] = 2 }, money = 2040508, t = t, tabs = { "Composants", "Potions" },
    layout = { { name = "Composants", slots = { [1] = "12202:16" } }, { name = "Potions", slots = { [3] = "7910:2" } } } }
end
known(now - 3600)

-- 1) Copie vide d'une version ancienne (plus récente que la nôtre), puis ses onglets vides
ns:OnGuildMessage("WFOG", "1~K~" .. (now - 60) .. "^0^", "GUILD", "Orizine-Hurlesang")
ns:OnGuildMessage("WFOG", "1~G~1^2^" .. (now - 60) .. "^^^", "GUILD", "Orizine-Hurlesang")
ns:OnGuildMessage("WFOG", "1~G~2^2^" .. (now - 60) .. "^^^", "GUILD", "Orizine-Hurlesang")
local c = bank()
check("copie vide reçue : banque connue gardée", c.items[12202] == 16 and c.money == 2040508 and c.who == nil)
check("copie vide reçue : onglets et noms gardés", c.layout[1].slots[1] == "12202:16" and c.layout[2].name == "Potions")
check("heure connue envoyée dans la demande : la nôtre", ns:GuildBankKnownTime() == math.floor(now - 3600))

-- 2) Copie vide déjà enregistrée (avant la correction) : pas « à jour », une vraie copie plus ancienne la remplace
b.contents["Banque de guilde"] = { items = {}, money = 0, t = now - 60, who = "Orizine-Hurlesang",
  layout = { { name = "Onglet 1", slots = {} }, { name = "Onglet 2", slots = {} } } }
check("copie vide enregistrée : heure 0 dans la demande (la vraie est renvoyée)", ns:GuildBankKnownTime() == 0)
ns:OnGuildMessage("WFOG", "1~K~" .. (now - 7200) .. "^2040508^12202:16,7910:2", "GUILD", "Membre-Hurlesang")
ns:OnGuildMessage("WFOG", "1~G~1^2^" .. (now - 7200) .. "^Composants^134400^1.12202.16", "GUILD", "Membre-Hurlesang")
c = bank()
check("vraie copie plus ancienne : remplace la copie vide", c.items[12202] == 16 and c.who == "Membre-Hurlesang"
  and c.layout[1].slots[1] == "12202:16" and c.layout[1].name == "Composants")
ns:OnGuildMessage("WFOG", "1~K~" .. (now - 30) .. "^0^", "GUILD", "Orizine-Hurlesang")
check("puis une nouvelle copie vide : ignorée", bank().who == "Membre-Hurlesang" and bank().items[7910] == 2)

-- 3) Ta lecture vide à l'ouverture (le jeu n'a pas encore répondu) : rien n'est remplacé ni envoyé
known(now - 3600)
local sent = {}
local real = ns._guildSend
ns._guildSend = function(k, p) sent[#sent + 1] = k end
function GetNumGuildBankTabs() return 2 end
function GetGuildBankTabInfo(tab) return "", nil, true end
function GetGuildBankItemLink() return nil end
function GetGuildBankItemInfo() return nil end
function GetGuildBankMoney() return 0 end
ns:ReadGuildBankContents(); RunTimers()
c = bank()
check("lecture vide : banque connue gardée", c.items[12202] == 16 and c.money == 2040508 and c.t == now - 3600)
check("lecture vide : rien envoyé à la guilde", #sent == 0)
b.contents["Banque de guilde"].t = now - 60
ns:GuildBankResend()
check("notre copie connue : renvoyée", sent[1] == "K")
sent = {}
b.contents["Banque de guilde"] = { items = {}, money = 0, t = now - 60, layout = {} }
ns:GuildBankResend()
check("notre copie vide : jamais renvoyée", #sent == 0)
ns._guildSend = real

-- 4) Banque vraiment vidée (objets retirés, or restant) : la copie reçue fait foi
known(now - 3600)
ns:OnGuildMessage("WFOG", "1~K~" .. (now - 60) .. "^1500^", "GUILD", "Membre-Hurlesang")
c = bank()
check("banque vidée avec de l'or : nouvelle copie gardée", next(c.items) == nil and c.money == 1500 and c.who == "Membre-Hurlesang")

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("BANQUE VIDE D'UN AUTRE OK") end
