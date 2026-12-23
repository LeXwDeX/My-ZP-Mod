#!/usr/bin/env python3
"""server/scripts/check-lua-errors.py: which log lines fail the acceptance."""
import importlib.util
import pathlib
import sys

sys.dont_write_bytecode = True  # server/scripts goes into the bundle
path = pathlib.Path(__file__).resolve().parents[1] / "server/scripts/check-lua-errors.py"
spec = importlib.util.spec_from_file_location("check_lua_errors", path)
check = importlib.util.module_from_spec(spec)
spec.loader.exec_module(check)

P = "pz-1  | "
STARTED = P + "2026-12-23T16:40:07.1Z LOG  : Network      f:0 st:1,2> *** SERVER STARTED ****"
REPORT = "Z ERROR: General      f:0 st:2,805,907,703> LuaJit.reportLog> Exception thrown"
EARLY = [P + "2026-12-23T16:40:02.629012651" + REPORT,
         P + "2026-12-23T16:40:02.629042509Z \tjava.lang.RuntimeException: attempted index of non-table at KahluaUtil.fail(KahluaUtil.java:100).",
         P + "2026-12-23T16:40:02.629045560Z \tStack trace:"]
WRONG = P + ("2026-12-23T16:43:38.9Z ERROR: Lua          f:0 st:2,806,124,075 at KahluaThread.assertOwnerThread      "
             "> Lua code called from the wrong thread, owner=main current=PZO-Kahlua-Bridge-Hook")
NORMAL = [  # all from clean starts
    P + "2026-12-23T16:39:30.1Z ERROR: General      f:0 st:1,2> AdvancedAnimator$1.visitFileFailed> Exception thrown",
    P + "2026-12-23T16:39:30.2Z \tjava.nio.file.NoSuchFileException: /x at y.",
    P + "2026-12-23T16:39:30.3Z ERROR: WorldGen     f:0 st:1,2> IsoPropertyType.lookupOrDefaultStr> Exception thrown",
    P + "2026-12-23T16:39:30.4Z ERROR: Lua          f:0 st:1,2 at Lua(Vanilla).handleMannequinZone    > ERROR: x",
    P + "2026-12-23T16:39:30.5Z ERROR: General      f:0 st:1,2> Translator.reportMissingArgumentsFromPastAbuse> Exception thrown java.util.X",
]


def expect(name, lines, bad, noted=0):
    problems, notes = check.verdict("\n".join(lines))
    if len(problems) != bad or len(notes) != noted:
        sys.exit("FAIL %s: problems %s, notes %s" % (name, problems, notes))


expect("clean start", NORMAL + [STARTED], 0)
expect("mod init failed", NORMAL + EARLY + [STARTED], 3)
expect("without the compose prefix", [line.removeprefix(P) for line in EARLY + [STARTED]], 3)
expect("just after the start", [STARTED, P + "2026-12-23T16:41:12.0" + REPORT], 1)
expect("during play", [STARTED, P + "2026-12-23T16:41:13.0" + REPORT], 0, 1)
expect("wrong thread, any time", [STARTED, WRONG, WRONG], 1)
expect("not started", NORMAL, 1)
for who in ("Lua((MOD:Stay With Me)).sweepStaleBodies", "Event.trigger", "KahluaThread.pcall"):
    expect(who, [P + "2026-12-23T16:40:02.6Z ERROR: General      f:0 st:1,2> " + who + "> Exception thrown", STARTED], 1)
print("CHECK_LUA_ERRORS_TEST_OK")
