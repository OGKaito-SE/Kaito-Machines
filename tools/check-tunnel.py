#!/usr/bin/env python3

"""Check whether a tunnel host:port is reachable from the INTERNET (via check-host.net).

Usage: python3 tools/check-tunnel.py bore.pub:36603

This answers the question 'why can\'t my phone connect even though the VM self-test is OK?'"""

import json, sys, time, urllib.request, urllib.parse



def get(url, tries=3):

    for i in range(tries):

        try:

            req = urllib.request.Request(url, headers={'Accept':'application/json','User-Agent':'Kaito-Machine-check'})

            return json.loads(urllib.request.urlopen(req, timeout=30).read())

        except Exception as e:

            if i == tries-1: raise

            time.sleep(3)



def main(t):

    host, _, port = t.strip().partition(':')

    try:

        port_ok = host and 1 <= int(port) <= 65535

    except ValueError:

        port_ok = False

    if not port_ok: print('format: host:port (port must be 1-65535)'); return 2

    q = urllib.parse.urlencode({'host': f'{host}:{port}', 'max_nodes': '8'})

    d = get(f'https://check-host.net/check-tcp?{q}')

    if not d.get('ok'):

        print('  check-host rejected the request:', json.dumps(d)[:200]); return 1

    rid = d['request_id']; nodes = d.get('nodes', {})

    print(f'  request: {rid}  ({len(nodes)} nodes)')

    for _ in range(10):

        time.sleep(6)

        r = get(f'https://check-host.net/check-result/{rid}')

        pending = [k for k, v in r.items() if v is None]

        if pending: continue

        ok = fail = 0

        print(f'  {"node":26} {"result":28} time')

        for nid, val in sorted(r.items()):

            info = nodes.get(nid) or ['?', '?', '?']; code, country, city = info[0], info[1], (info[2] if len(info) > 2 else '')

            if isinstance(val, list) and val and isinstance(val[0], dict):

                v = val[0]

                if v.get('time') is not None:

                    ok += 1; print(f'  {(code.upper()+": "+city)[:26]:26} {"CONNECTED":28} {v["time"]:.3f}s')

                else: fail += 1; print(f'  {(code.upper()+": "+city)[:26]:26} {"FAILED: "+str(v.get("error") or "?")[:24]:28}')

            elif isinstance(val, list) and val and val[0] is None:

                fail += 1; print(f'  {(code.upper()+": "+city)[:26]:26} {"FAILED (timeout)":28}')

        tot = ok + fail

        print(f'\n  SUMMARY: {ok}/{tot} outside nodes successfully connected to {host}:{port}')

        print('  -> if >=1 ASIA node connected, the tunnel really is open to the internet;')

        print('     the problem is on the phone client side (old address / apps), not on the VM.')

        return 0

    print('  (incomplete result after 60s)'); return 1



if __name__ == '__main__':

    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else ''))
