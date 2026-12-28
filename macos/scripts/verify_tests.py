#!/usr/bin/env python3
"""SC-138. A successful process code cannot replace a complete Swift Testing run."""
import argparse
from collections import Counter
import json
import os
from pathlib import Path
import re
import sys


def planned(text, group, pattern=None):
    """Use the identities printed by swift test list before the command under test."""
    select = re.compile(pattern) if pattern else None
    result = []
    for line in text.splitlines():
        test = line.strip()
        if not re.fullmatch(r"[A-Za-z_]\w*Tests(?:\.[^\s/]+)?/[^\s/]+\)", test):
            if re.fullmatch(r"[A-Za-z_]\w*Tests\.[^\s./]+\(.*\)", test):
                test = test.replace(".", "/", 1)
            else:
                continue
        app = test.startswith("ShadowCodeAppTests.") or test.startswith("ShadowCodeAppTests/")
        if (group == "app") != app:
            continue
        if select is None or select.search(test):
            result.append(test)
    if not result or len(set(result)) != len(result):
        raise ValueError("empty or duplicate test inventory")
    return set(result)


def function_id(value):
    # Swift appends the location to a function ID. The suite ID has no location.
    name = re.sub(r"/[^/]+\.swift:\d+:\d+$", "", value)
    if "/" not in name and name.endswith(")"):
        return name.replace(".", "/", 1)
    return name


# Only existing opt-in tests may report a skip. New skips require a deliberate review.
OPTIONAL = frozenset({
    "ShadowCodeAppTests.ApprovalWarningTests/warningPictures(inbox:dark:)",
    "ShadowCodeAppTests.InterfaceShots/roomInboxMemoryAndProjects()",
    "ShadowCodeAppTests.ReviewLinesTests/comparisonsForABurstOfLargeApprovals()",
    "ShadowCodeAppTests.RoutingIndexTests/compareRoutingCosts()",
    "ShadowCodeAppTests.SetupSnapshotTests/changedScreens()",
    "ShadowCodeAppTests.SnapshotTests/mainInterfacesInLightAndDark()",
    "ShadowCodeKitTests.DownloadQueueBenchmark/sendDuringLocalDownload()",
    "ShadowCodeKitTests.EditReviewBenchmark/sendDuringOverlappingFileReviews()",
    "ShadowCodeKitTests.EnduranceTests/gatewayStormRoundAfterRound()",
    "ShadowCodeKitTests.GatewayTests/eventLimitAppliesToOneEventAndReleasesQueueAfterOverflow()",
    "ShadowCodeKitTests.GatewayTests/timeNextAgentAfterMarker()",
    "ShadowCodeKitTests.GuardedSaveBenchmark/sweep()",
    "ShadowCodeKitTests.KeychainTests/writesReadsUpdatesAndDeletesInTheLoginKeychain()",
    "ShadowCodeKitTests.LiveGooseTests/gooseRepliesEditsOnlyWithApprovalAndStops()",
    "ShadowCodeKitTests.LiveGrokTests/grokBuildHandshakeAndOneReply()",
    "ShadowCodeKitTests.LiveGrokToolsTests/grokResearchesEditsWithApprovalAndStops()",
    "ShadowCodeKitTests.LiveHermesActionsTests/hermesMakesADocumentAndReadsAPageThroughCards()",
    "ShadowCodeKitTests.LiveHermesTests/hermesAnswersInARoomAndAnApprovedEditLands()",
    "ShadowCodeKitTests.LiveNanobotInstallTests/theOfficialWheelInstallsWithItsLockedPackages()",
    "ShadowCodeKitTests.LiveNanobotTests/nanobotRepliesAsksBeforeEditsAndCommandsAndStops()",
    "ShadowCodeKitTests.LiveOpenClawTests/hermesAndOpenClawShareOneLoadedModel()",
    "ShadowCodeKitTests.LiveOpenClawTests/openClawRepliesAndEditsOnlyWithApproval()",
    "ShadowCodeKitTests.LiveOpenCodeTests/openCodeRepliesEditsOnlyWithApprovalAndStops()",
    "ShadowCodeKitTests.LiveOpenInterpreterTests/openInterpreterRepliesEditsOnlyWithApprovalAndStops()",
    "ShadowCodeKitTests.LivePiTests/piRepliesEditsOnlyWithApprovalAndStops()",
    "ShadowCodeKitTests.LiveSchedulerTests/stoppingTheAgentThatStartedALoadKeepsItForTheNextAgent()",
    "ShadowCodeKitTests.LiveSchedulerTests/threeAgentsShareTheSlotAndEachGetsItsOwnAnswer()",
    "ShadowCodeKitTests.LiveT3BridgeTests/connectsReadOnlyFollowsEventsAndMeasuresLatency()",
    "ShadowCodeKitTests.QueueFillBenchmark/fillBehindAnApproval()",
    "ShadowCodeKitTests.RoomLifecycleTests/exportBeyondOneHundredThousandKeepsEveryMessageInOrder()",
    "ShadowCodeKitTests.RuntimeInstallTests/installsTheRealGooseRelease()",
    "ShadowCodeKitTests.RuntimeInstallTests/installsTheRealOpenCodeRelease()",
    "ShadowCodeKitTests.RuntimeInstallTests/installsTheRealOpenInterpreterRelease()",
    "ShadowCodeKitTests.RuntimeInstallTests/installsTheRealPiRelease()",
    "ShadowCodeKitTests.SessionPermissionTests/keepOneCoordinatorAliveAcrossRooms()",
    "ShadowCodeKitTests.StressGatewayTests/manyAgentsMixedTrafficLeavesNothingBehind()",
    "ShadowCodeKitTests.ToolHistoryBenchmark/sendWhileReadingToolsInAnotherRoom()",
})


SUMMARY = re.compile(r"Test run with (\d+) tests?(?: in (\d+) suites?)? passed after \d+(?:\.\d+)? seconds?\.")
CASE_COUNT = re.compile(r" with (\d+) test cases? passed after ")
FRAME = re.compile(r"(\d+)\s+\S+\s+0x[\da-fA-F]+\s+.+")
TERMINAL = re.compile(r"([✔➜]) Test (.+?\))(?: with (\d+) test cases?)? (passed|skipped)(?: after .*|: .*|\.)")


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def exit_trace(lines, last, required):
    headers = [i for i, line in enumerate(lines) if line.startswith("App test runner exit")]
    if not headers and not required:
        return
    require(len(headers) == 1 and lines[headers[0]] == "App test runner exit on worker"
            and headers[0] > last >= 0, "unexpected, early or missing app exit trace")
    frames = []
    for line in lines[headers[0] + 1:]:
        m = FRAME.fullmatch(line)
        if not m:
            break
        require(int(m[1]) == len(frames), "incomplete app exit stack")
        frames.append(line)
    require(any(re.search(r"\s_?exit\s+\+", line) for line in frames)
            and any("SwiftPMGeneratedTestRunner" in line or re.search(r"\sTesting\s+", line) for line in frames),
            "worker header has no exit and test runner stack")


def check_parameters(case_events, transcript, completed=()):
    # SC-138. The event and text totals can agree while both omit a route.
    # Freeze the two approval matrices independently of the runner's counts.
    required = {}
    for method in ("aChangedFileAsksAndReturnLeavesItWaiting(inbox:way:)", "anUnchangedFileNeedsNoExtraStep(inbox:way:)"):
        identity = "ShadowCodeAppTests.ApprovalWarningTests/" + method
        if identity in completed:
            required[identity] = Counter(
                f"Test case passing 2 arguments inbox → {inbox}, way → .{way} to {method} started."
                for inbox in ("true", "false") for way in ("click", "key", "reviewSheet")
            )

    # Swift 6.4 has no individual ID on case ends. Within each iteration, require
    # that *some* pairing is possible even when parallel reports arrive out of order.
    times = {}
    starts = Counter()
    for name, body in case_events:
        stamp = body.get("instant", {}).get("absolute")
        iteration = body.get("iteration", 1)  # Older streams can omit the iteration.
        if (type(stamp) not in (int, float) or not 0 <= stamp < float("inf") or
                type(iteration) is not int or iteration < 1):
            raise ValueError(f"missing or invalid parameter event time or iteration in {name}")
        first, last = times.setdefault((name, iteration), (set(), set()))
        opening = body["kind"] == "testCaseStarted"
        points = first if opening else last
        if stamp in points:
            raise ValueError(f"replayed parameter event in {name}")
        points.add(stamp)
        if opening:
            texts = [m.get("text", "") for m in body.get("messages", [])
                     if m.get("symbol") == "default" and m.get("text", "").startswith("Test case ")]
            method = name.rsplit("/", 1)[-1]
            if len(texts) != 1 or not texts[0].endswith(" to " + method + " started."):
                raise ValueError(f"missing or inconsistent parameter start message in {name}")
            if name in required:
                required[name][texts[0]] -= 1
            starts[texts[0].replace("\r\n", "\n").replace("\r", "\n")] += 1
    for name, remaining in required.items():
        if any(remaining.values()):
            raise ValueError(f"missing or unexpected approval route in {name}")
    for (name, _), (first, last) in times.items():
        if len(first) != len(last) or any(a > b for a, b in zip(sorted(first), sorted(last))):
            raise ValueError(f"unmatched parameter event time or iteration in {name}")
    if transcript is not None:
        text = re.sub(r"\x1b\[[0-9;]*[a-zA-Z]", "", transcript)
        # Swift prints literal argument newlines. Compare entire start messages
        # at line boundaries, allowing reordered cases and repeated values.
        text = "\n" + text.replace("\r\n", "\n").replace("\r", "\n") + "\n"
        if (text.count("\n◇ Test case ") != sum(starts.values()) or
                any(text.count("\n◇ " + message + "\n") != count for message, count in starts.items())):
            raise ValueError("printed parameter starts differ from event records")


def printed(transcript, expected, skipped, case_count, suites, summaries, require_exit):
    """Confirm both independent records, including printed terminals and the actual caller."""
    lines = re.sub(r"\x1b\[[\d;]*m", "", transcript).splitlines()
    running = False
    last = -1
    human = []
    completed_methods = completed_suites = 0
    required = Counter((name.rsplit("/", 1)[1], "skipped" if name in skipped else "passed", case_count[name])
                       for name in expected)
    remaining = Counter(suites)
    started = Counter()
    opened = Counter()
    for i, line in enumerate(lines):
        if line == "◇ Test run started.":
            require(not running, "nested printed run")
            running = True
            completed_methods = completed_suites = 0
            continue
        if line.startswith("✘"):
            raise ValueError("failure in printed results")
        if line.startswith("✔ Test run with "):
            summary = SUMMARY.fullmatch(line[2:])
            require(summary and running and not +opened and not +started, "unfinished printed run")
            # Older runners omit the suite total. Count the actual markers on every version.
            counts = completed_methods, completed_suites
            require(int(summary[1]) == completed_methods and
                    (summary[2] is None or int(summary[2]) == completed_suites),
                    "inconsistent printed run counts")
            if counts[0]:
                last = i
                human.append(counts)
            running = False
            continue
        if not line.startswith(("◇ Test ", "✔ Test ", "➜ Test ", "◇ Suite ", "✔ Suite ", "➜ Suite ")):
            continue
        require(running, "result outside a printed run")
        if line.startswith("◇ Test case "):
            continue
        if line.startswith("◇ Test ") and line.endswith(" started."):
            started[line[len("◇ Test "):-len(" started.")]] += 1
            continue
        suite = re.fullmatch(r"([◇✔➜]) Suite (.+?) (started|passed|skipped)(?: after .*|: .*|\.)", line)
        if suite:
            title = suite[2]
            if suite[3] == "started":
                opened[title] += 1
            else:
                if suite[3] == "passed":
                    require(opened[title] > 0, "unexpected printed suite end")
                    opened[title] -= 1
                remaining[title, suite[3]] -= 1
                completed_suites += 1
            continue
        method = TERMINAL.fullmatch(line)
        require(method, "unrecognized test result")
        _, name, cases, verdict = method.groups()
        if verdict == "passed":
            require(started[name] > 0, f"missing printed start for {name}")
            started[name] -= 1
        required[name, verdict, int(cases or 0)] -= 1
        completed_methods += 1
    require(not running and human == summaries and not any(required.values()) and not any(remaining.values()),
            "missing or inconsistent printed results")
    exit_trace(lines, last, require_exit)


def verify(expected, stream, transcript, *, require_exit=False, require_execution=False, allowed_skips=OPTIONAL):
    declared, titles, parameterized = {}, {}, set()
    finished, skipped, active = set(), set(), set()
    opened, closed, disabled = set(), set(), set()
    cases, totals = Counter(), Counter()
    case_events = []
    summaries, suite_results = [], []
    running = False
    in_run = set()
    suite_count = 0
    for line in stream:
        record = json.loads(line)
        body = record["payload"]
        kind = body["kind"]
        if record["kind"] == "test":
            raw = body["id"]
            if kind == "suite":
                require(raw not in titles, "duplicate suite declaration")
                titles[raw] = ('"' + body["displayName"] + '"' if body.get("displayName")
                               else body.get("name", raw.split(".")[-1]))
            elif kind == "function":
                name = function_id(raw)
                require(name in expected and name not in declared, f"unexpected or duplicate declaration for {name}")
                declared[name] = raw
                if body.get("isParameterized"):
                    parameterized.add(name)
            else:
                raise ValueError("unrecognized declaration")
            continue
        require(record["kind"] == "event", "unrecognized Swift event record")
        messages = body.get("messages", [])
        require(not any(m.get("symbol") == "fail" for m in messages), "failure in event stream")
        if kind == "runStarted":
            require(not running, "nested test run")
            running = True
            in_run.clear()
            suite_count = 0
            continue
        require(running, "event outside a run")
        if kind == "runEnded":
            require(not opened and not active, "unclosed suite or method")
            passing = [m.get("text", "") for m in messages if m.get("symbol") == "pass"]
            summary = SUMMARY.fullmatch(passing[0]) if len(passing) == 1 else None
            require(summary and int(summary[1]) == len(in_run) and
                    (summary[2] is None or int(summary[2]) == suite_count),
                    "inconsistent event summary")
            # SwiftPM may emit additional runs for targets with no matching functions.
            if in_run:
                summaries.append((len(in_run), suite_count))
            running = False
            continue
        if kind == "issueRecorded" and not body.get("issue", {}).get("isKnown", False):
            raise ValueError("unexpected issue")
        if kind not in ("testStarted", "testEnded", "testSkipped", "testCaseStarted", "testCaseEnded"):
            continue
        raw = body["testID"]
        if raw in titles:
            require(raw not in closed and raw not in disabled, "suite already finished")
            if kind == "testStarted":
                require(raw not in opened, "duplicate suite start")
                opened.add(raw)
            elif kind == "testEnded":
                require(raw in opened and not any(n.startswith(raw + "/") for n in active),
                        "suite ended before all methods completed")
                opened.remove(raw)
                closed.add(raw)
                suite_results.append((titles[raw], "passed"))
                suite_count += 1
            elif kind == "testSkipped":
                require(raw not in opened, "suite skipped during execution")
                disabled.add(raw)
                suite_results.append((titles[raw], "skipped"))
                suite_count += 1
            else:
                raise ValueError("unexpected parameter event on a suite")
            continue
        name = function_id(raw)
        require(declared.get(name) == raw and name not in finished and name not in skipped, f"unexpected event for {name}")
        group = name.rsplit("/", 1)[0]
        require("." not in group or group in opened or (kind == "testSkipped" and group in disabled),
                f"missing enclosing suite for {name}")
        if kind == "testSkipped":
            require(name not in active and name in allowed_skips and not require_execution, f"unexpected skip {name}")
            skipped.add(name)
            in_run.add(name)
        elif kind == "testStarted":
            require(name not in active, f"duplicate start for {name}")
            active.add(name)
        elif name not in active:
            raise ValueError(f"missing start for {name}")
        elif kind == "testCaseStarted":
            case_events.append((name, body))
            cases[name] += 1
        elif kind == "testCaseEnded":
            require(cases[name] > 0, f"unmatched parameter case in {name}")
            case_events.append((name, body))
            cases[name] -= 1
            totals[name] += 1
        elif kind == "testEnded":
            require(not cases[name], f"incomplete parameter cases in {name}")
            if name in parameterized or totals[name]:
                counts = [int(found[1]) for m in messages if m.get("symbol") == "pass"
                          for found in [CASE_COUNT.search(m.get("text", ""))] if found]
                require(totals[name] > 0 and counts == [totals[name]], f"case count mismatch for {name}")
            active.remove(name)
            finished.add(name)
            in_run.add(name)
    require(not running and summaries and not opened and set(titles) == closed | disabled, "incomplete suite or run")
    require(finished and finished | skipped == expected,
            f"unfinished inventory, missing {sorted(expected - finished - skipped)[:6]}")
    check_parameters(case_events, transcript, finished)
    printed(transcript, expected, skipped, totals, suite_results, summaries, require_exit)
    return len(finished), len(skipped)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("group", choices=["app", "core"])
    parser.add_argument("discovery", type=Path)
    parser.add_argument("events", type=Path)
    parser.add_argument("log", type=Path)
    parser.add_argument("--filter")
    parser.add_argument("--require-execution", action="store_true")
    args = parser.parse_args()
    try:
        discovery = args.discovery.read_text()
        tests = planned(discovery, args.group, args.filter)
        full_app = args.group == "app" and tests == planned(discovery, "app")
        with args.events.open() as stream:
            allowed = set(OPTIONAL)
            if os.environ.get("SHADOWCODE_SHOTS") is not None:
                allowed -= {name for name in OPTIONAL if any(key in name for key in
                            (".SnapshotTests/", ".InterfaceShots/", ".ApprovalWarningTests/warningPictures("))}
            if os.environ.get("SHADOWCODE_SETUP_SHOTS") is not None:
                allowed -= {name for name in OPTIONAL if ".SetupSnapshotTests/" in name}
            passed, skipped = verify(tests, stream, args.log.read_text(errors="replace"), allowed_skips=allowed,
                                     require_exit=full_app,
                                     require_execution=args.require_execution)
    except (KeyError, ValueError, TypeError, AttributeError, OSError, re.error) as error:
        print(f"Incomplete Swift test run ({args.group}): {error}", file=sys.stderr)
        return 1
    print(f"Verified {len(tests)} discovered identities ({passed} executed, {skipped} skipped).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
