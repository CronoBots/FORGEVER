import ctypes, locale, os, shutil, sys

# Python applique la langue du système (sous Windows : French_France.1252, partagée avec lua54.dll). Lua classerait alors
# les octets accentués comme des lettres et string.lower abîmerait l'UTF-8. Le client WoW, lui, reste en « C ».
locale.setlocale(locale.LC_ALL, "C")


def lua_lib():
    """Bibliothèque Lua 5.4 : LUA_LIB si défini, sinon celle du système (Linux) ou lua54.dll à côté de lua.exe (Windows)."""
    if os.environ.get("LUA_LIB"):
        return os.environ["LUA_LIB"]
    if os.name == "nt":
        cands = []
        exe = shutil.which("lua")
        if exe:
            cands.append(os.path.join(os.path.dirname(exe), "lua54.dll"))
        cands.append(os.path.join(os.environ.get("LOCALAPPDATA", ""), "Programs", "Lua", "bin", "lua54.dll"))
        cands.append(os.path.join(os.environ.get("ProgramFiles", ""), "Lua", "bin", "lua54.dll"))
        for c in cands:
            if os.path.isfile(c):
                return c
        return "lua54.dll"
    return "/usr/lib/x86_64-linux-gnu/liblua5.4.so.0"


L = ctypes.CDLL(lua_lib())
L.luaL_newstate.restype = ctypes.c_void_p
L.luaL_openlibs.argtypes = [ctypes.c_void_p]
L.luaL_loadfilex.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_char_p]
L.lua_pcallk.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_void_p, ctypes.c_void_p]
L.lua_tolstring.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p]
L.lua_tolstring.restype = ctypes.c_char_p
s = L.luaL_newstate(); L.luaL_openlibs(s)
if L.luaL_loadfilex(s, sys.argv[1].encode(), None) != 0 or L.lua_pcallk(s, 0, 0, 0, None, None) != 0:
    print("LUA ERROR:", L.lua_tolstring(s, -1, None).decode(errors="replace")); sys.exit(1)
