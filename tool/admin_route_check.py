"""Does the app plan still cover every admin page of the website?

Run before and after each module, and whenever the web project changes:

    python3 -I tool/admin_route_check.py     (Windows: py -I ...)

It asks the web project for its routes (php artisan route:list --json), compares
them with docs/mobile-app/22-ADMIN-ROUTE-MAP.csv and prints:
  - routes the web has that the map does not know (a new page nobody planned),
  - routes in the map that the web no longer has,
  - how many routes are done / todo per module.
A module is only "done" when every one of its routes has a status other than todo.
"""
import collections
import csv
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MAP = os.path.join(HERE, '..', '..', 'docs', 'mobile-app', '22-ADMIN-ROUTE-MAP.csv')
if os.name == 'nt':
    _WEB = r'J:\laragon\www\ptglobal_web\ptglobaledu'
    _PHP = r'J:\laragon\bin\php\php-8.3.1-nts-Win32-vs16-x64\php.exe'
else:  # the Mac (Herd)
    _WEB = os.path.expanduser('~/Herd/ptglobaledu')
    _PHP = os.path.expanduser('~/Library/Application Support/Herd/bin/php')
WEB = os.environ.get('PTG_WEB', _WEB)
PHP = os.environ.get('PHP', _PHP)


def web_routes():
    out = subprocess.run([PHP, 'artisan', 'route:list', '--json'], cwd=WEB, capture_output=True, text=True, check=True).stdout
    routes = json.loads(out)
    return {(x['method'].split('|')[0], x['uri']) for x in routes if x['uri'].startswith('admin')}


def main():
    with open(MAP, encoding='utf8') as f:
        rows = list(csv.DictReader(f))
    known = {(r['method'], r['uri']) for r in rows}
    live = web_routes()

    new = sorted(live - known)
    gone = sorted(known - live)
    print(f'web admin routes: {len(live)}   in map: {len(known)}')
    print(f'NEW on the web, not in the map: {len(new)}')
    for m, u in new:
        print('   +', m, u)
    print(f'IN the map, gone from the web: {len(gone)}')
    for m, u in gone:
        print('   -', m, u)

    per = collections.defaultdict(collections.Counter)
    for r in rows:
        per[(r['tier'], r['module'])][r['app_status']] += 1
    print('\nmodule status (tier, module: status counts)')
    for (tier, mod), c in sorted(per.items()):
        print(f'  {tier} {mod:<28} {dict(c)}')

    todo = sum(c['todo'] for c in per.values())
    print(f'\nroutes still todo: {todo}')
    return 1 if new else 0


if __name__ == '__main__':
    sys.exit(main())
