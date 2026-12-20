#!/usr/bin/env python3
"""Check whether a public host:port tunnel is reachable via check-host.net."""

import argparse
import json
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

USER_AGENT = "Kaito-Machine-check"


def fetch_json(url: str, timeout: int = 30, tries: int = 3) -> dict:
    """Fetch JSON from url with simple retry handling."""
    last_err = None
    for i in range(tries):
        try:
            req = urllib.request.Request(
                url,
                headers={"Accept": "application/json", "User-Agent": USER_AGENT},
            )
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                return json.loads(resp.read())
        except (urllib.error.URLError, json.JSONDecodeError, TimeoutError) as err:
            last_err = err
            if i < tries - 1:
                time.sleep(3)
    raise last_err


def parse_target(target: str) -> tuple[str, int] | None:
    """Parse and validate a host:port string."""
    host, sep, port_str = target.strip().partition(":")
    if not host or not sep:
        return None
    try:
        port = int(port_str)
    except ValueError:
        return None
    if not 1 <= port <= 65535:
        return None
    return host, port


def check_tunnel(target: str, max_nodes: int = 8, timeout: int = 60) -> int:
    parsed = parse_target(target)
    if parsed is None:
        print("format: host:port (port must be 1-65535)")
        return 2
    host, port = parsed

    query = urllib.parse.urlencode({"host": f"{host}:{port}", "max_nodes": str(max_nodes)})
    data = fetch_json(f"https://check-host.net/check-tcp?{query}")

    if not data.get("ok"):
        print("  check-host rejected the request:", json.dumps(data)[:200])
        return 1

    request_id = data["request_id"]
    nodes = data.get("nodes", {})
    print(f"  request: {request_id}  ({len(nodes)} nodes)")

    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        time.sleep(6)
        results = fetch_json(f"https://check-host.net/check-result/{request_id}")
        if any(v is None for v in results.values()):
            continue

        ok = fail = 0
        print(f"  {'node':26} {'result':28} time")
        for nid, val in sorted(results.items()):
            info = nodes.get(nid) or ["?", "?", "?"]
            code = str(info[0])
            city = str(info[2]) if len(info) > 2 else ""
            label = f"{code.upper()}: {city}"[:26]

            if isinstance(val, list) and val and isinstance(val[0], dict):
                entry = val[0]
                if entry.get("time") is not None:
                    ok += 1
                    print(f"  {label:26} {'CONNECTED':28} {entry['time']:.3f}s")
                else:
                    fail += 1
                    err_msg = str(entry.get("error") or "?")[:24]
                    print(f"  {label:26} {'FAILED: ' + err_msg:28}")
            elif isinstance(val, list) and val and val[0] is None:
                fail += 1
                print(f"  {label:26} {'FAILED (timeout)':28}")

        total = ok + fail
        print(f"\n  SUMMARY: {ok}/{total} outside nodes successfully connected to {host}:{port}")
        print("  -> if >=1 ASIA node connected, the tunnel really is open to the internet;")
        print("     the problem is on the phone client side (old address / apps), not on the VM.")
        return 0

    print(f"  (incomplete result after {timeout}s)")
    return 1


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Verify whether a public host:port tunnel is reachable from external nodes."
    )
    parser.add_argument("target", help="Target in host:port format")
    parser.add_argument("--nodes", type=int, default=8, help="Max check-host nodes (default: 8)")
    parser.add_argument("--timeout", type=int, default=60, help="Max wait seconds (default: 60)")
    args = parser.parse_args()
    try:
        return check_tunnel(args.target, max_nodes=args.nodes, timeout=args.timeout)
    except Exception as err:
        print(f"  ERROR: {err}")
        return 1


if __name__ == "__main__":
    sys.exit(main())
