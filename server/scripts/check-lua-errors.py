#!/usr/bin/env python3
"""Fail if Lua broke while the server was starting (this boot only).

A mod whose init throws stays broken until the next restart, while everything
check-load.py looks at is still fine (2026-12-23: IronRoads, see CHANGELOG).
Two things count, a clean start has neither:
  - an exception out of Lua until SETTLE seconds after SERVER STARTED (later
    ones come from play and are only listed);
  - Lua run from another thread than its owner, at any time.

Waits until SETTLE seconds after SERVER STARTED: PZOServerEngine 4.7.3 ran its
off-thread Lua up to 61 s after the Lua state was ready.
"""
import datetime
import re
import sys
import time

SETTLE = 65

LINE = re.compile(r"^(?:\S+\s+\| )?(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d)\S*Z (.*)$")
# who reported it differs with the PZO version: its LuaJit, a Lua function, the event or the Lua VM
LUA_ERROR = re.compile(r"^ERROR: .*> *(?:LuaJit\.reportLog|Lua\(.*?\)\S*|Event\.trigger|KahluaThread\.\w+) *> *Exception thrown")
WRONG_THREAD = re.compile(r"^ERROR: .*Lua code called from the wrong thread")
STARTED = "*** SERVER STARTED"


def scan(text):
    """(start time or None, Lua errors, wrong-thread lines); errors are [time, line, detail...]."""
    started, errors, wrong, open_error = None, [], [], None
    for raw in text.splitlines():
        match = LINE.match(raw)
        if not match:
            continue
        when = datetime.datetime.fromisoformat(match[1])
        line = match[2].rstrip()
        if started is None and STARTED in line:
            started = when
        if LUA_ERROR.search(line):
            open_error = [when, line]
            errors.append(open_error)
        elif open_error and line.startswith("\t") and len(open_error) < 12:
            open_error.append(line)
        else:
            open_error = None
            if WRONG_THREAD.search(line):
                wrong.append([when, line])
    return started, errors, wrong


def verdict(text):
    """(problems, notes) for one boot's log, both lists of printable lines."""
    started, errors, wrong = scan(text)
    if started is None:
        return ["SERVER STARTED marker not found"], []
    until = started + datetime.timedelta(seconds=SETTLE)
    problems, notes = [], []
    for when, *lines in errors:
        block = ["%s %s" % (when.time(), lines[0])] + lines[1:]
        (problems if when <= until else notes).extend(block)
    if wrong:
        problems.append("Lua run from the wrong thread: %d times, first %s %s" % (len(wrong), wrong[0][0].time(), wrong[0][1]))
    return problems, notes


def main():
    import lib

    def log():
        return lib.compose_logs(timestamps=True)

    text = log()
    started = scan(text)[0]
    if started is not None:
        now = datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None)
        wait = (started + datetime.timedelta(seconds=SETTLE + 1) - now).total_seconds()
        if wait > 0:
            print("waiting %d s for late startup work" % (wait + 1), flush=True)
            time.sleep(wait)
            text = log()
    problems, notes = verdict(text)
    if notes:
        print("Lua errors after startup (not counted):")
        print("\n".join(notes))
    if problems:
        print("\n".join(problems))
        sys.exit("LUA STARTUP CHECK FAILED: Lua errors during startup, a mod may be broken until the next restart")
    print("Lua errors during startup: 0, wrong-thread Lua: 0")


if __name__ == "__main__":
    main()
