-- FORGEVER — Deux règles communes à toute l'addon : les objets à ne jamais vendre, et « aller quelque part » sur la carte.
local _, ns = ...

---------------------------------------------------------------------------
-- Objets à garder
---------------------------------------------------------------------------
-- Objet à ne pas vendre : « quest » (une quête de ton journal le demande), « ensemble » (pièce d'un de tes ensembles
-- d'équipement), sinon false
function ns.KeptItem(id)
  id = tonumber(id)
  if not id then return false end
  if ns.InGearSet and ns:InGearSet(id) then return "ensemble" end
  local quests, Q = (ns.QUEST_ITEMS or {})[id], C_QuestLog
  if quests and Q and Q.IsOnQuest then
    for q in quests:gmatch("%d+") do
      local ok, on = pcall(Q.IsOnQuest, tonumber(q))
      if ok and on and not (issecretvalue and issecretvalue(on)) then return "quest" end
    end
  end
  return false
end

---------------------------------------------------------------------------
-- Aller quelque part : repère du jeu, et la carte si on la demande
---------------------------------------------------------------------------
-- map : numéro de la carte ; x, y : de 0 à 100. Renvoie true si un repère a été posé.
function ns.GoTo(map, x, y, label, open)
  map, x, y = tonumber(map), tonumber(x), tonumber(y)
  if not (map and x and y) then return false end
  local done = false
  if C_Map and C_Map.SetUserWaypoint and UiMapPoint then
    done = pcall(function()
      C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map, x / 100, y / 100))
      if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
    end)
  end
  if open then
    if InCombatLockdown and InCombatLockdown() then ns.Notice("En combat, l'addon ne peut pas changer la carte.")
    elseif C_Map and C_Map.OpenWorldMap then pcall(C_Map.OpenWorldMap, map) end
  end
  return done
end
