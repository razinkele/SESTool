#!/usr/bin/env python3
"""Report whether anyone is using the MarineSABRES app on laguna right now.

Run ON laguna (deploy-and-verify.sh pipes it over ssh). Needs no sudo: the
shiny-server and nginx logs are readable by group adm/shiny.

A deploy restarts the app. Shiny Server then starts new workers, but a page that
was already open keeps its websocket to the old worker while its table data and
downloads get 404 (feedback 62/63, 2026-12-17). So deploy only when nobody is on.

Signals, strongest first:
  1. A running MarineSABRES worker. Shiny Server writes
     marinesabres-shiny-<date>-<time>-<port>.log per worker and removes it when the
     worker exits; the app uses the default idle timeout (seconds), so a live
     worker means an open session.
  2. session_start with no session_end in the app's session log, started in
     the last OPEN_HOURS hours (older ones are workers that died silently).
     This log can be incomplete (2026-12-18 it was not writable for the app).
  3. Requests from app sessions in the nginx access log in the last
     RECENT_MINUTES minutes.

Prints one line per finding, then "ACTIVE n" or "IDLE". Never prints client
addresses or session tokens. Exit code 0 either way; 2 if nothing could be read.
"""
import glob
import gzip
import json
import os
import pwd
import re
import sys
from datetime import datetime, timedelta, timezone

APP = "marinesabres"
SHINY_LOG_DIR = "/var/log/shiny-server"
SESSION_LOG_DIR = f"/var/log/shiny-server/{APP}"
NGINX_LOG = "/var/log/nginx/access.log"
OPEN_HOURS = 12
RECENT_MINUTES = 15


def listening_ports(uid):
    """Ports that user `uid` listens on, from /proc/net/tcp{,6} (no ss/netstat needed)."""
    ports = set()
    for path in ("/proc/net/tcp", "/proc/net/tcp6"):
        try:
            with open(path) as fh:
                next(fh, None)
                for line in fh:
                    parts = line.split()
                    # fields: sl local rem st tx:rx tr:when retrnsmt uid ...; 0A = LISTEN
                    if len(parts) > 7 and parts[3] == "0A" and int(parts[7]) == uid:
                        ports.add(int(parts[1].rsplit(":", 1)[1], 16))
        except OSError:
            continue
    return ports


def running_workers():
    # Log name: <app>-shiny-<yyyymmdd>-<hhmmss>-<port>.log. The file stays while the
    # worker runs; a crashed worker leaves its file behind, so also require that
    # the shiny user still listens on that port (not some later, unrelated process).
    try:
        uid = pwd.getpwnam("shiny").pw_uid
    except KeyError:
        return []
    ports = listening_ports(uid)
    found = []
    for path in glob.glob(f"{SHINY_LOG_DIR}/{APP}-shiny-*.log"):
        m = re.search(r"-(\d+)\.log$", path)
        if m and int(m.group(1)) in ports:
            found.append(os.path.basename(path))
    return found


def open_sessions(now):
    """Open sessions, and how many session-log files could be read."""
    starts, ended, n_read = {}, set(), 0
    for day in (now - timedelta(days=1), now):
        path = f"{SESSION_LOG_DIR}/sessions-{day:%Y-%m-%d}.jsonl"
        try:
            with open(path, encoding="utf-8") as fh:
                n_read += 1
                for line in fh:
                    try:
                        e = json.loads(line)
                    except ValueError:
                        continue
                    sid, ev, ts = e.get("session_id"), e.get("event", ""), e.get("ts", "")
                    if not sid:
                        continue
                    if ev == "session_start":
                        starts[sid] = ts
                    elif ev == "session_end":
                        ended.add(sid)
        except OSError:
            continue
    cutoff = now - timedelta(hours=OPEN_HOURS)
    result = []
    for sid, ts in starts.items():
        if sid in ended:
            continue
        try:
            t = datetime.strptime(ts, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=timezone.utc)
        except ValueError:
            continue
        if t >= cutoff:
            result.append(t)
    return sorted(result), n_read


NGINX_LINE = re.compile(r'\[(\d{2}/\w{3}/\d{4}:\d{2}:\d{2}:\d{2} [+-]\d{4})\] "\w+ (/\S*)')
SESSION_PATH = re.compile(rf"^/{APP}/(session/([0-9a-f]+)/|__sockjs__/|websocket)")


def recent_web_sessions(now):
    """Distinct app sessions with requests in the last RECENT_MINUTES minutes."""
    cutoff = now - timedelta(minutes=RECENT_MINUTES)
    tokens, other = set(), 0
    for path in (NGINX_LOG, NGINX_LOG + ".1"):
        try:
            opener = gzip.open if path.endswith(".gz") else open
            with opener(path, "rt", encoding="utf-8", errors="replace") as fh:
                for line in fh:
                    m = NGINX_LINE.search(line)
                    if not m:
                        continue
                    p = SESSION_PATH.match(m.group(2))
                    if not p:
                        continue
                    t = datetime.strptime(m.group(1), "%d/%b/%Y:%H:%M:%S %z")
                    if t < cutoff:
                        continue
                    if p.group(2):
                        tokens.add(p.group(2))
                    else:
                        other += 1
        except OSError:
            continue
    return len(tokens), other


def main():
    now = datetime.now(timezone.utc)
    readable = 0
    active = 0

    workers = running_workers()
    readable += 1 if os.access(SHINY_LOG_DIR, os.R_OK) else 0
    for w in workers:
        print(f"worker running: {w}")
    active = max(active, len(workers))

    sessions, n_read = open_sessions(now)
    readable += 1 if n_read else 0
    for t in sessions:
        mins = int((now - t).total_seconds() // 60)
        print(f"session open since {t:%H:%M}Z ({mins} min)")
    active = max(active, len(sessions))

    if os.access(NGINX_LOG, os.R_OK):
        readable += 1
        n_tokens, n_other = recent_web_sessions(now)
        if n_tokens or n_other:
            print(f"web requests from {n_tokens} app session(s) in the last {RECENT_MINUTES} min"
                  + (f" (+{n_other} websocket/sockjs requests)" if n_other else ""))
        active = max(active, n_tokens)
    else:
        print(f"note: cannot read {NGINX_LOG}")

    if readable == 0:
        print("UNKNOWN")
        return 2
    print(f"ACTIVE {active}" if active else "IDLE")
    return 0


if __name__ == "__main__":
    sys.exit(main())
