#!/usr/bin/env python3
"""List the vendored mods whose author has published a newer version on Steam than the one we merged.

Each private source folder keeps upstream.json: {workshop id: {"title", "time_updated", "base", "ours"}}.
"base" says where the untouched copy of the merged version is, for a three-way merge; "ours" is our edited copy.
No root needed. Usage: upstream_check.py [folder holding the source folders]
"""
import glob, json, sys, time, urllib.parse, urllib.request

root = sys.argv[1] if len(sys.argv) > 1 else '/DATA/Coding'
known = {}
for path in sorted(glob.glob(root + '/*/upstream.json')):
    with open(path, encoding='utf-8') as f:
        known.update(json.load(f))
if not known:
    sys.exit('UPSTREAM_UNKNOWN no upstream.json under %s' % root)
ids = list(known)
form = {'itemcount': len(ids), **{'publishedfileids[%d]' % i: x for i, x in enumerate(ids)}}
url = 'https://api.steampowered.com/ISteamRemoteStorage/GetPublishedFileDetails/v1/'
try:
    items = json.load(urllib.request.urlopen(url, urllib.parse.urlencode(form).encode(), timeout=20))['response']['publishedfiledetails']
    found = {i['publishedfileid']: i for i in items}
except Exception as e:
    sys.exit('UPSTREAM_UNKNOWN %s' % e)
day = lambda t: time.strftime('%Y-%m-%d %H:%M UTC', time.gmtime(t))
changed = 0
for wid, ours in known.items():
    now = found.get(wid, {}).get('time_updated')
    if not now:
        print('gone', wid, ours['title'], '(not on Steam any more, keep our copy)')
    elif now > ours['time_updated']:
        changed += 1
        print('new', wid, ours['title'], '| merged', day(ours['time_updated']), '| Steam', day(now))
        print('    base:', ours['base'], '| ours:', ours['ours'])
print('UPSTREAM_CHANGED %d' % changed if changed else 'UPSTREAM_OK %d' % len(ids))
