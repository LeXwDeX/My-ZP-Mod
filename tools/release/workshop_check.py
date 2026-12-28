#!/usr/bin/env python3
"""List the workshop mods whose copy on the live server is older than on Steam (as root). A server restart updates them."""
import json, re, sys, urllib.parse, urllib.request
P = '/DATA/AppData/ProjectZomboid/'
line = next(l for l in open(P + 'data/Server/MyZombie.ini', encoding='utf8') if l.startswith('WorkshopItems='))
ids = [x for x in line.split('=', 1)[1].strip().split(';') if x]
have = {}
for m in re.finditer(r'"(\d{8,})"\s*\{([^{}]*)\}', open(P + 'server/steamapps/workshop/appworkshop_108600.acf').read()):
    t = re.search(r'"timeupdated"\s*"(\d+)"', m[2])
    if t:
        have.setdefault(m[1], int(t[1]))
form = {'itemcount': len(ids), **{'publishedfileids[%d]' % i: x for i, x in enumerate(ids)}}
url = 'https://api.steampowered.com/ISteamRemoteStorage/GetPublishedFileDetails/v1/'
try:
    items = json.load(urllib.request.urlopen(url, urllib.parse.urlencode(form).encode(), timeout=20))['response']['publishedfiledetails']
except Exception as e:
    sys.exit('WORKSHOP_UNKNOWN %s' % e)
behind = [i for i in items if i.get('time_updated') and i['time_updated'] > have.get(i['publishedfileid'], 0)]
for i in behind:
    print('behind', i['publishedfileid'], i.get('title'))
print('WORKSHOP_BEHIND %d' % len(behind) if behind else 'WORKSHOP_OK %d' % len(ids))
