-- Audit du 25/12/2026, outils et publication : annonce Discord jamais lancée par une copie du dépôt, étiquette posée
-- après les tests, clé CurseForge contrôlée, contrôle « quitte et relance » actif pendant la publication, pas de
-- fichier « NUL » sous Linux. (Notes corrigées après l'annonce : check_discord_annonce.py.)
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
local function read(p) local f = assert(io.open(p, "rb")); local s = f:read("a"); f:close(); return (s:gsub("\r\n", "\n")) end
local function pos(s, x) return s:find(x, 1, true) end

local an = read(".github/workflows/annonce-discord.yml")
check("annonce : ni demande de fusion, ni copie du dépôt", pos(an, "workflow_run.event != 'pull_request'") and pos(an, "workflow_run.event != 'pull_request_target'")
  and pos(an, "workflow_run.head_repository.full_name == github.repository"))

local wf = read(".github/workflows/release.yml")
local tests, tag, pack = pos(wf, "bash tools/test/run_all.sh"), pos(wf, "git push -f origin"), pos(wf, "uses: BigWigsMods/packager")
check("publication : étiquette poussée après les tests, avant l'envoi", tests and tag and pack and tests < tag and tag < pack)
local cle = pos(wf, 'if [ -z "$CF_API_KEY" ]')
check("publication : clé CurseForge contrôlée avant d'autoriser l'envoi", cle and cle < pos(wf, 'echo "publish=true"'))
check("publication : contrôle des nouveaux fichiers actif", pos(wf, 'VERSION_A_PUBLIER: "1"') ~= nil)
check("tests : dépôt récupéré avec ses étiquettes", pos(read(".github/workflows/tests.yml"), "fetch-depth: 0") ~= nil)

-- test_update_notes.lua, étiquettes simulées : celle de la version du .toc existe déjà, et un fichier manquait à la version d'avant
local toc = read("FORGEVER/FORGEVER.toc")
local v = toc:match("## Version: *([%d%.]+)")
local vieux = toc:gsub("\n[^\n#]+%.lua", "", 1)
local popen, getenv, exit, dire = io.popen, os.getenv, os.exit, print
local function passage(aPublier)
  local cmds, out = {}, {}
  io.popen = function(c)
    cmds[#cmds + 1] = c
    local txt = c:find("git tag", 1, true) and ("v" .. v .. "\nv0.0.1\n") or vieux
    return { read = function() return txt end, close = function() end }
  end
  os.getenv = function(k) if k == "VERSION_A_PUBLIER" then return aPublier end return getenv(k) end
  os.exit = function() end
  print = function(...) out[#out + 1] = tostring((...)) end
  local ok, err = pcall(dofile, "tools/test/test_update_notes.lua")
  io.popen, os.getenv, os.exit, print = popen, getenv, exit, dire
  return table.concat(out, "\n"), table.concat(cmds, "\n"), ok, err
end
local out, cmds, ok, err = passage("1")
check("publication en cours : le .toc est comparé à la version d'avant", ok and pos(out, "nouveaux fichiers depuis v0.0.1 (1)"), err)
out = passage(nil)
check("hors publication, version déjà publiée : comparaison laissée à la suivante", pos(out, "déjà publiée") and not pos(out, "nouveaux fichiers depuis v0.0.1"))
if package.config:sub(1, 1) ~= "\\" then
  check("sous Linux : pas de sortie vers un fichier « nul »", pos(cmds, "2>/dev/null") and not cmds:lower():find("2>nul", 1, true), cmds)
  local f = io.open("NUL") or io.open("nul")
  if f then f:close() end
  check("sous Linux : aucun fichier « NUL » ou « nul » dans le dépôt", f == nil)
end
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("OK outils et publication (audit du 25/12/2026)") end
