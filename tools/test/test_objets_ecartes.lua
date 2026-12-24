-- Objets écartés (24/12/2026, « liste noire ») : un objet que le joueur ne veut plus se faire conseiller sort des
-- classements, des gains et des propositions ; la fiche de l'objet et la liste des Réglages le remettent.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
ns.Notice = function() end

-- Un objet proposé : le premier de « meilleurs objets du jeu » qui n'est pas porté
local function flat(res) local out = {}; for _, g in ipairs(res or {}) do for _, x in ipairs(g.list or {}) do out[#out + 1] = x.d.id end end return out end
local best = flat(ns:BestInGame(40))
check("des propositions au départ", #best > 1, #best)
local id = best[1]
check("la proposition a un numéro d'objet", ns.isNum(id), tostring(id))
local ref = "wfo:" .. id
local rank0, total0 = ns:SlotRank(ref)
local shared0, mine0 = ns:Progress(nil, true).pct, ns:Progress().pct
local gain0 = ns:UpgradeGain(ref)
check("au départ : un rang et un gain", ns.isNum(rank0) and ns.isNum(gain0), tostring(rank0) .. " / " .. tostring(gain0))
local function proposed(res) for _, x in ipairs(flat(res)) do if x == id then return true end end return false end
check("au départ : pas écarté", not ns:IsBlocked(id) and next(ns:Blocked()) == nil)

-- Écarté
ns:SetBlocked(id, true)
check("écarté : noté pour ce personnage", ns:IsBlocked(id) and ns.db.itemsOff[ns.charKey][id] == true)
check("écarté : plus de rang", ns:SlotRank(ref) == nil, tostring(ns:SlotRank(ref)))
check("écarté : plus de gain", ns:UpgradeGain(ref) == nil)
check("écarté : plus proposé", not proposed(ns:BestInGame(40)))
check("écarté : l'avancement partagé est le même, le tien ne baisse pas", ns:Progress(nil, true).pct == shared0 and ns:Progress().pct >= mine0, ns:Progress(nil, true).pct .. " / " .. shared0)
-- La mesure commune à tous (fiche de guilde, historique) ne bouge pas : écarter un objet ne gonfle pas l'avancement partagé
check("écarté : compte toujours dans la mesure commune", proposed(ns:BestInGame(40, nil, true)))
local other
for _, x in ipairs(best) do if x ~= id and ns.isNum(ns:SlotRank("wfo:" .. x)) then other = x break end end
check("les autres objets gardent leur rang et leur gain", other ~= nil and ns.isNum(ns:UpgradeGain("wfo:" .. other)), tostring(other))

-- La fiche de l'objet : le bouton change de sens
local info = ns._HubItemDetail({ id = id })
check("fiche : « Me le conseiller de nouveau » et la ligne « Écarté »", info.third and info.third[1] == "Me le conseiller de nouveau", info.third and info.third[1])
local said = false
for _, l in ipairs(info.lines) do if l[1] == "Écarté" then said = true end end
check("fiche : la ligne « Écarté »", said)
info.third[2]()
check("fiche : un clic le remet", not ns:IsBlocked(id))
local rank2, total2 = ns:SlotRank(ref)
check("remis : même rang, même gain qu'avant", rank2 == rank0 and total2 == total0 and ns:UpgradeGain(ref) == gain0, tostring(rank2) .. "/" .. tostring(total2))
check("remis : de nouveau proposé", proposed(ns:BestInGame(40)))
info = ns._HubItemDetail({ id = id })
check("fiche : « Ne plus me le conseiller »", info.third and info.third[1] == "Ne plus me le conseiller", info.third and info.third[1])
info.third[2](); check("fiche : un clic l'écarte", ns:IsBlocked(id))

-- La liste des Réglages
local L = ns.CONFORT_LISTS.blocked
check("liste : l'objet y est", L and L.ids()[id] == true)
L.remove(id); check("liste : × le remet", not ns:IsBlocked(id) and ns.isNum(ns:SlotRank(ref)))
L.add(id); check("liste : déposer un objet l'écarte", ns:IsBlocked(id))

-- Par personnage, et sans rien casser quand les réglages ne sont pas prêts
local me = ns.charKey
ns.charKey = "Autre Perso-"
check("autre personnage : sa propre liste, vide", not ns:IsBlocked(id) and next(ns:Blocked()) == nil and ns.isNum(ns:UpgradeGain(ref) or 0))
ns.charKey = me
check("de retour : toujours écarté", ns:IsBlocked(id))
ns:SetBlocked("x", true); ns:SetBlocked(nil, true)
check("numéro invalide : rien d'ajouté", ns:Blocked()["x"] == nil)
check("sans numéro : pas écarté, sans erreur", ns:IsBlocked(nil) == false)
ns:SetBlocked(id, false)
check("fin : liste vide", next(ns:Blocked()) == nil)

-- Tout un boss, tout un donjon (24/12/2026)
do
  local bid, zid, npc
  for _, x in ipairs(flat(ns:BestInGame(60))) do
    local d = ns.DBItem(x)
    local kind, z, n = ns.ParseSource(d and d.src)
    if kind == "d" and z ~= "" and n ~= "" and not bid then bid, zid, npc = x, z, n end
  end
  check("un objet de boss parmi les propositions", bid ~= nil)
  local bref = "wfo:" .. tostring(bid)
  check("au départ : conseillé", not ns:IsBlocked(bid) and not ns:IsSourceBlocked(zid, npc) and ns.isNum(ns:SlotRank(bref)))
  ns:SetSourceBlocked(zid, npc, true)
  check("boss écarté : son butin n'est plus conseillé", ns:IsBlocked(bid) and ns:IsSourceBlocked(zid, npc) and ns:SlotRank(bref) == nil and ns:UpgradeGain(bref) == nil)
  check("boss écarté : la liste des objets ne change pas", next(ns:Blocked()) == nil)
  check("boss écarté : un autre boss du donjon reste conseillé", not ns:IsSourceBlocked(zid, "999999"))
  local mine = ns.charKey
  ns.charKey = "Autre Perso-"
  check("boss écarté : pas pour un autre personnage", not ns:IsBlocked(bid))
  ns.charKey = mine
  ns:SetSourceBlocked(zid, npc, false)
  check("boss remis : de nouveau conseillé", not ns:IsBlocked(bid) and ns.isNum(ns:SlotRank(bref)) and next(ns:BlockedSources()) == nil)
  ns:SetSourceBlocked(zid, nil, true)
  check("donjon écarté : tout son butin sort", ns:IsBlocked(bid) and ns:IsSourceBlocked(zid, npc) and ns:IsSourceBlocked(zid, "999999"))
  -- Le menu du clic droit
  local picked
  local entries, pick = ns._BossAsideMenu(WFOHubFrame or UIParent, zid, npc)
  check("menu : deux choix, le donjon coché", #entries == 2 and entries[2].on == true and entries[1].on == false and entries[2][2]:find("de nouveau", 1, true) ~= nil, entries[2][2])
  pick("all")
  check("menu : le donjon est remis", not ns:IsBlocked(bid) and next(ns:BlockedSources()) == nil)
  entries, pick = ns._BossAsideMenu(WFOHubFrame or UIParent, zid, npc)
  pick("boss")
  check("menu : le boss est écarté", ns:IsBlocked(bid) and ns:BlockedSources()[ns.SourceKey(zid, npc)] == true)
  ns:SetSourceBlocked(zid, npc, false)
  check("sans zone : rien, sans erreur", ns:IsSourceBlocked(nil) == false and ns:SetSourceBlocked(nil, nil, true) == nil and next(ns:BlockedSources()) == nil)
end
-- Les objets écartés survivent à la connexion (ils étaient effacés à chaque /reload : rangés sous le nom d'un ancien relevé)
ns:SetBlocked(id, true)
ns.db.blocked = { ["Vieux Perso-"] = { [4242] = true }, releve = { texte = "ancien" }, ["Autre-"] = { [1] = "x" } }
FireEvent("PLAYER_LOGIN"); RunTimers()
check("connexion : les objets écartés sont toujours là", ns:IsBlocked(id))
check("connexion : ceux rangés sous l'ancien nom sont repris, pas l'ancien relevé", ns.db.blocked == nil and ns.db.itemsOff["Vieux Perso-"] and ns.db.itemsOff["Vieux Perso-"][4242] == true
  and ns.db.itemsOff["releve"] == nil and ns.db.itemsOff["Autre-"] == nil)
ns:SetBlocked(id, false)
print(fails == 0 and "OBJETS ÉCARTÉS : TOUT OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
