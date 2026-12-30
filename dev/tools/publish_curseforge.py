"""Uploads the addon package of a release to CurseForge.
Usage: python3 -I dev/tools/publish_curseforge.py 1.16.0 [--dry-run]
Needs ~/.banklord/curseforge.json {"project": id, "token": "..."}; without it nothing is sent.
An addon version that was uploaded before is skipped."""
import json, pathlib, re, sys, urllib.error, urllib.request, uuid
V = sys.argv[1]
ROOT = pathlib.Path(__file__).resolve().parents[2]
HOME = pathlib.Path.home() / '.banklord'
API = 'https://wow.curseforge.com/api'
toc = (ROOT / 'Banklord' / 'Banklord.toc').read_text(encoding='utf-8')
addon = re.search(r'^## Version: (\S+)', toc, re.M).group(1)
wanted = []
for n in re.search(r'^## Interface: (.+)$', toc, re.M).group(1).split(','):
    if int(n) < 16000: continue  # Classic Era has no guild bank
    n = int(n); wanted.append(f'{n // 10000}.{n // 100 % 100}.{n % 100}')
package = ROOT / 'dist' / f'Banklord-{V}' / '07_CURSEFORGE' / f'Banklord-{addon}.zip'
news = (ROOT / 'docs' / 'neuigkeiten.en.md').read_text(encoding='utf-8')
section = re.search(r'^### %s .*?(?=^### |\Z)' % re.escape(V.rsplit('.', 1)[0]), news, re.M | re.S)
if not package.is_file() or not section: sys.exit(f'missing package or changelog for {V}')
changelog = re.sub(r'\[([^\]]+)\]\([^)]*\)', r'\1', section.group(0)).strip()
kind = 'beta' if addon.startswith('0.') else 'release'
print(f'{package.name} | {kind} | {", ".join(wanted)}')
conf, done = HOME / 'curseforge.json', HOME / 'curseforge-uploaded.txt'
if '--dry-run' in sys.argv or not conf.is_file():
    print(changelog); print('CurseForge: nothing sent (dry run or not set up yet)'); sys.exit(0)
if done.is_file() and addon in done.read_text().split():
    print('CurseForge: already uploaded'); sys.exit(0)
c = json.loads(conf.read_text())
def call(path, body=None, headers=None):
    req = urllib.request.Request(API + path, data=body, headers={'X-Api-Token': c['token'], 'User-Agent': 'addon-release', **(headers or {})})
    try:
        with urllib.request.urlopen(req, timeout=120) as r: return json.load(r)
    except urllib.error.HTTPError as e:
        sys.exit(f'CurseForge: HTTP {e.code} {e.read(400).decode(errors="replace")}')
ids = [g['id'] for g in call('/game/versions') if g['name'] in wanted]
if not ids: sys.exit('CurseForge: none of the game versions is known there')
meta = {'changelog': changelog, 'changelogType': 'markdown', 'displayName': f'Banklord {addon}', 'gameVersions': ids, 'releaseType': kind}
b = uuid.uuid4().hex
body = (f'--{b}\r\nContent-Disposition: form-data; name="metadata"\r\n\r\n{json.dumps(meta)}\r\n'
        f'--{b}\r\nContent-Disposition: form-data; name="file"; filename="{package.name}"\r\nContent-Type: application/zip\r\n\r\n').encode() + package.read_bytes() + f'\r\n--{b}--\r\n'.encode()
r = call(f"/projects/{int(c['project'])}/upload-file", body, {'Content-Type': f'multipart/form-data; boundary={b}'})
with done.open('a') as f: f.write(addon + '\n')
print('CurseForge: uploaded, file id', r.get('id'))
