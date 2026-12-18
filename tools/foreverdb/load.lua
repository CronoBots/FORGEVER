-- Charge les tables de forever-db (https://github.com/foreverfraddons/forever-db, GPL-3.0) hors du jeu, dans un
-- environnement fermé : ses fichiers n'ont accès ni aux fichiers ni au système. root = dossier décompressé de l'addon.
return function(root)
  local env = { ForeverDB = {}, pairs = pairs, ipairs = ipairs, type = type, tonumber = tonumber, tostring = tostring,
    select = select, next = next }
  env._G = env
  for _, n in ipairs({ "", "_2", "_3", "_4", "_5", "_6" }) do
    local f, err = loadfile(root .. "/ForeverDB/ForeverDB" .. n .. ".lua", "t", env)
    if not f then error(err) end
    f()
  end
  return env.ForeverDB
end
