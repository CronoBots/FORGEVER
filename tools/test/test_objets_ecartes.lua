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
check("écarté : noté pour ce personnage", ns:IsBlocked(id) and ns.db.blocked[ns.charKey][id] == true)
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
print(fails == 0 and "OBJETS ÉCARTÉS : TOUT OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
