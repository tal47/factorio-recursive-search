"""Runs the mod against a simulated Factorio API. Needs: pip install lupa"""
import pathlib
import sys

from lupa.lua52 import LuaRuntime

root = pathlib.Path(__file__).resolve().parent.parent
if len(sys.argv) > 1:
    root = pathlib.Path(sys.argv[1]).resolve()

lua = LuaRuntime()
lua.execute('package.path = "%s/?.lua;" .. package.path' % root.as_posix())
result = lua.execute(pathlib.Path(__file__).with_name("suite.lua").read_text(encoding="utf-8"))
failures = list(result["fail"].values())
print("passed", result["pass"], "failed", len(failures))
print(result["perf"])
for failure in failures:
    print("FAIL", failure)
sys.exit(1 if failures else 0)
