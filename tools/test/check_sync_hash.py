# Synchroniseur publié sur le site (docs/sync/WowForeverSync.ps1) : son empreinte SHA-256 (fichier .sha256 à côté)
# doit correspondre au fichier tel que le dépôt le stocke (fins de ligne LF), sinon la mise à jour automatique des
# synchroniseurs installés le refuse. Vérifie aussi que PowerShell lit le script sans erreur (sous Windows).
#   python tools/test/check_sync_hash.py           vérifier
#   python tools/test/check_sync_hash.py --write   réécrire l'empreinte après une modification du script
import hashlib, os, shutil, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PS1 = os.path.join(ROOT, "docs", "sync", "WowForeverSync.ps1")
SHA = PS1 + ".sha256"


def digest():
    data = open(PS1, "rb").read().replace(b"\r\n", b"\n")
    return hashlib.sha256(data).hexdigest()


def parse_check():
    exe = shutil.which("powershell.exe") or shutil.which("powershell")
    if not exe:
        print("OK     PowerShell absent : lecture du script non vérifiée")
        return True
    path = PS1.replace("'", "''")
    cmd = ("[Console]::OutputEncoding = [Text.Encoding]::UTF8; $e=$null; "
           "[void][System.Management.Automation.Language.Parser]::ParseFile('" + path + "', [ref]$null, [ref]$e); "
           "if ($e) { $e | ForEach-Object { Write-Output ($_.Extent.StartLineNumber.ToString() + ': ' + $_.Message) }; exit 1 }")
    r = subprocess.run([exe, "-NoProfile", "-NonInteractive", "-Command", cmd], capture_output=True, text=True,
                       encoding="utf-8", errors="replace")
    if r.returncode != 0:
        print("ÉCHEC  synchroniseur illisible par PowerShell :\n" + (r.stdout + r.stderr).strip())
        return False
    print("OK     synchroniseur lu par PowerShell sans erreur")
    return True


def main():
    h = digest()
    if "--write" in sys.argv:
        with open(SHA, "w", encoding="ascii", newline="\n") as f:
            f.write(h + "\n")
        print("Empreinte écrite : " + h)
        return 0
    ok = parse_check()
    want = open(SHA, encoding="ascii").read().split()[0] if os.path.exists(SHA) else ""
    if want != h:
        print("ÉCHEC  empreinte du synchroniseur périmée : lancer python tools/test/check_sync_hash.py --write")
        return 1
    print("OK     empreinte du synchroniseur à jour")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
