#!/usr/bin/env python3
"""Accelerate the Nikki LuCI status page's version RPC.

The upstream version method spawns the package manager on every page view.
Parse the installed apk database directly instead, and keep the result in
the rpcd ucode process. Fallbacks for opkg/apk CLI remain intact.
"""
import sys
from pathlib import Path


def main() -> int:
    p = Path(sys.argv[1])
    s = p.read_text(encoding="utf-8")
    if "package_version_from_apk" in s:
        print("Nikki version RPC already patched:", p)
        return 0

    old_imp = "import { access, popen, writefile } from 'fs';"
    new_imp = "import { access, popen, readfile, writefile } from 'fs';"
    if old_imp not in s:
        raise SystemExit("luci.nikki: fs import not found")
    s = s.replace(old_imp, new_imp, 1)

    old_head = "const methods = {\n\tversion: {"
    new_head = """let version_cache = null;

function package_version_from_apk(pkg) {
\tlet db = readfile('/lib/apk/db/installed') ?? '';
\tlet name = '';
\tfor (let line in split(db, '\\n')) {
\t\tif (index(line, 'P:') == 0)
\t\t\tname = substr(line, 2);
\t\telse if (index(line, 'V:') == 0 && name == pkg)
\t\t\treturn trim(substr(line, 2));
\t}
\treturn '';
}

const methods = {
\tversion: {"""
    if old_head not in s:
        raise SystemExit("luci.nikki: methods header not found")
    s = s.replace(old_head, new_head, 1)

    old_core = """\t\tcall: function() {
\t\t\tlet process;
\t\t\tlet app = '';
\t\t\tif (system('command -v opkg') == 0) {
\t\t\t\tprocess = popen('opkg list-installed luci-app-nikki | cut -d " " -f 3');
\t\t\t\tif (process) {
\t\t\t\t\tapp = trim(process.read('all'));
\t\t\t\t\tprocess.close();
\t\t\t\t}
\t\t\t} else if (system('command -v apk') == 0) {
\t\t\t\tprocess = popen('apk list -I luci-app-nikki | cut -d " " -f 1 | cut -d "-" -f 4');
\t\t\t\tif (process) {
\t\t\t\t\tapp = trim(process.read('all'));
\t\t\t\t\tprocess.close();
\t\t\t\t}
\t\t\t}
\t\t\tlet core = '';
\t\t\tprocess = popen('mihomo -v | grep Mihomo | cut -d " " -f 3');
\t\t\tif (process) {
\t\t\t\tcore = trim(process.read('all'));
\t\t\t\tprocess.close();
\t\t\t}
\t\t\treturn { app: app, core: core };
\t\t}
"""
    new_core = """\t\tcall: function() {
\t\t\tif (version_cache) return version_cache;

\t\t\tlet process;
\t\t\tlet app = package_version_from_apk('luci-app-nikki');
\t\t\tif (!app && system('command -v opkg') == 0) {
\t\t\t\tprocess = popen('opkg list-installed luci-app-nikki | cut -d " " -f 3');
\t\t\t\tif (process) {
\t\t\t\t\tapp = trim(process.read('all'));
\t\t\t\t\tprocess.close();
\t\t\t\t}
\t\t\t} else if (!app && system('command -v apk') == 0) {
\t\t\t\tprocess = popen('apk list -I luci-app-nikki | cut -d " " -f 1 | cut -d "-" -f 4');
\t\t\t\tif (process) {
\t\t\t\t\tapp = trim(process.read('all'));
\t\t\t\t\tprocess.close();
\t\t\t\t}
\t\t\t}
\t\t\tlet core = '';
\t\t\tprocess = popen('mihomo -v | grep Mihomo | cut -d " " -f 3');
\t\t\tif (process) {
\t\t\t\tcore = trim(process.read('all'));
\t\t\t\tprocess.close();
\t\t\t}
\t\t\tversion_cache = { app: app, core: core };
\t\t\treturn version_cache;
\t\t}
"""
    if old_core not in s:
        raise SystemExit("luci.nikki: version call block not found")
    s = s.replace(old_core, new_core, 1)
    p.write_text(s, encoding="utf-8")
    print("patched Nikki version RPC:", p)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
