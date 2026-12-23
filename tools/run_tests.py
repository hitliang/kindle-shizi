# -*- coding: utf-8 -*-
"""Run the offline LuaJIT 2.1 test suite via lupa (`pip install lupa`)."""
import os
import sys

try:
    from lupa import luajit21
except ImportError:
    print("Missing dependency: lupa. Install with: pip install lupa", file=sys.stderr)
    sys.exit(1)


def main():
    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    lua = luajit21.LuaRuntime()
    print("Engine:", lua.eval("_VERSION"), "|", lua.eval("jit and jit.version or 'none'"))
    lua.globals().REPO_ROOT = repo_root.replace("\\", "/")
    test_file = os.path.join(os.path.dirname(os.path.abspath(__file__)), "test_shizi.lua")
    with open(test_file, "r", encoding="utf-8") as f:
        lua.execute(f.read())


if __name__ == "__main__":
    main()
