"""Turns a `make bench` run (scripts/bench.sh) into a Markdown report.

Usage: report.py <run folder> "<years ...>" <label> <code> <simulator> <mac>
The run folder holds, for each data size, sql-<years>.ndjson (the simulator's log during the query pass) and
metrics-<years>.json (the timing pass's XCTest metrics, from xcresulttool).
"""

import collections
import datetime
import json
import re
import statistics
import sys

TIMING_TESTS = [
    ("testHarnessOnTheGrid()", "The harness alone, on the grid"),
    ("testCurrentFocusAndBack()", "Current Focus and back"),
    ("testCheckInFromCurrentFocus()", "Check in from Current Focus"),
    ("testCheckInFromTheGrid()", "Check in from the grid"),
    ("testHabitDetailsAndBack()", "Habit details and back"),
    ("testDetailsCheckInsTabAndBack()", "Details: Check-ins tab and back"),
]
WRITES = {"INSERT", "UPDATE", "DELETE"}
# The store's own tables: its schema, primary-key counters and model cache, and persistent history. Statements on them
# are Core Data's bookkeeping, not queries the app asks for, so they are counted apart. Each save adds 3 or 4 history
# writes once history tracking is on.
BOOKKEEPING = {"SQLITE_MASTER", "Z_PRIMARYKEY", "Z_METADATA", "Z_MODELCACHE", "ATRANSACTION", "ACHANGE",
               "ATRANSACTIONSTRING"}
TABLE = {"SELECT": r"\bFROM (\w+)", "INSERT": r"\bINTO (\w+)", "UPDATE": r"^UPDATE\s+(?:OR\s+\w+\s+)?(\w+)",
         "DELETE": r"\bFROM (\w+)"}


def read_log(path):
    """Steps in order, each with its SQL; and the seeding line's counts."""
    events = []
    with open(path) as file:
        for line in file:
            try:
                event = json.loads(line)
            except ValueError:
                continue
            if isinstance(event, dict) and "eventMessage" in event:
                events.append(event)
    events.sort(key=lambda event: event.get("timestamp", ""))

    steps, current, seeded = [], None, {}
    for event in events:
        message = event["eventMessage"]
        if message.startswith("BENCH SEEDED"):
            seeded = dict(pair.split("=") for pair in message.split()[2:])
        elif message.startswith("BENCH BEGIN "):
            current = {"name": message[len("BENCH BEGIN "):], "reads": 0, "writes": 0, "bookkeeping": 0,
                       "other": 0, "rows": 0, "seconds": 0.0, "tables": collections.Counter()}
        elif message.startswith("BENCH END ") and current:
            steps.append(current)
            current = None
        elif current and message.startswith("CoreData: sql: "):
            statement = message[len("CoreData: sql: "):].strip()
            verb = statement.split(" ", 1)[0].upper()
            found = re.search(TABLE[verb], statement, re.IGNORECASE) if verb in TABLE else None
            table = found.group(1).upper() if found else "?"
            if verb in TABLE and table in BOOKKEEPING:
                current["bookkeeping"] += 1
            elif verb == "SELECT":
                current["reads"] += 1
                current["tables"][table] += 1
            elif verb in WRITES:
                current["writes"] += 1
            else:
                current["other"] += 1
        elif current and "total fetch execution time" in message:
            found = re.search(r"time: ([\d.]+)s for (\d+) rows", message)
            if found:
                current["seconds"] += float(found.group(1))
                current["rows"] += int(found.group(2))
    return steps, seeded


def read_metrics(path):
    """{test name: {metric display name: (unit, [measurements])}}"""
    with open(path) as file:
        tests = json.load(file)
    result = {}
    for test in tests:
        name = test["testIdentifier"].split("/")[-1]
        for run in test.get("testRuns", []):
            for metric in run.get("metrics", []):
                result.setdefault(name, {})[metric["displayName"]] = (
                    metric["unitOfMeasurement"], metric["measurements"])
    return result


def summary(values, scale, digits=0):
    if not values:
        return "–"
    mean = statistics.mean(values) * scale
    spread = statistics.stdev(values) * scale if len(values) > 1 else 0
    return f"{mean:,.{digits}f} ± {spread:,.{digits}f}"


def find(metrics, name):
    """A metric's measurements. Xcode adds the process or the kind of launch to some names: "CPU Time
    (HabitPandaSwiftUI)", "Duration (ApplicationFirstFramePresentationResponsive)"."""
    for display_name, (_, values) in metrics.items():
        if display_name == name or display_name.startswith(name + " ("):
            return values
    return []


def main():
    run, years_list, label, code, simulator, mac = sys.argv[1:7]
    sizes = years_list.split()
    logs = {years: read_log(f"{run}/sql-{years}.ndjson") for years in sizes}
    metrics = {years: read_metrics(f"{run}/metrics-{years}.json") for years in sizes}
    size_name = {years: f"{years} year" + ("" if years == "1" else "s") for years in sizes}

    out = [f"# Benchmarks: {label}, {datetime.date.today().isoformat()}", ""]
    out.append(f"- Code: {code}. The app is the Debug configuration built with `-O`, keeping DEBUG for the seeding.")
    out.append(f"- Run on the {simulator} simulator, on a {mac}.")
    for years in sizes:
        seeded = logs[years][1]
        out.append(
            f"- {size_name[years]} of synthetic data (`BenchmarkData`): {seeded.get('habits', '?')} habits, "
            f"{int(seeded.get('checkIns', 0)):,} check-ins, {seeded.get('reminders', '?')} reminders, "
            f"{seeded.get('timeWindows', '?')} time windows.")
    out += ["", "## SQL per action", ""]
    out.append("Each action once, counted from Core Data's SQL log. Reads are SELECTs; writes are INSERTs, UPDATEs "
               "and DELETEs. Both leave out the store's bookkeeping (its schema, primary-key counters, model cache "
               "and persistent history), which has its own column; reports from before 2026-12-10's pass 1 counted "
               "it in. Rows and fetch time are what Core Data reports for its fetches.")
    out.append("")
    header = "| Action |" + "".join(
        f" Reads, {size_name[y]} | Writes | Bookkeeping | Rows read | Fetch ms |" for y in sizes)
    out += [header, "| :-- |" + " --: | --: | --: | --: | --: |" * len(sizes)]
    names = [step["name"] for step in logs[sizes[0]][0]]
    for index, name in enumerate(names):
        row = f"| {name} |"
        for years in sizes:
            steps = logs[years][0]
            step = steps[index] if index < len(steps) else None
            row += (f" {step['reads']} | {step['writes']} | {step['bookkeeping']} | {step['rows']:,} | "
                    f"{step['seconds'] * 1000:,.1f} |" if step else " – | – | – | – | – |")
        out.append(row)
    out += ["", "The app's reads by table:", ""]
    out += ["| Action |" + "".join(f" {size_name[y]} |" for y in sizes), "| :-- |" + " :-- |" * len(sizes)]
    for index, name in enumerate(names):
        row = f"| {name} |"
        for years in sizes:
            steps = logs[years][0]
            tables = steps[index]["tables"] if index < len(steps) else {}
            row += " " + (", ".join(f"{table} {count}" for table, count in sorted(tables.items())) or "none") + " |"
        out.append(row)

    out += ["", "## CPU time and memory per action", ""]
    out.append("Mean ± standard deviation over the repeats (3 for Current Focus check-ins, 5 for the rest). CPU time "
               "and instructions are the app process's; instructions vary least from run to run, so they are the "
               "best number to compare. The app also answers the UI test's queries about what is on screen, and "
               "that counts in its CPU time: the first row is that cost alone, with no action.")
    out.append("")
    for years in sizes:
        launch = find(metrics[years].get("testLaunchToTheGrid()", {}), "Duration")
        out.append(f"- Launch to a responsive grid, {size_name[years]}: {summary(launch, 1000)} ms.")
    out.append("")
    header = "| Action |" + "".join(f" CPU ms, {size_name[y]} | Instructions (M) | Peak memory (MB) |" for y in sizes)
    out += [header, "| :-- |" + " --: | --: | --: |" * len(sizes)]
    for test, name in TIMING_TESTS:
        row = f"| {name} |"
        for years in sizes:
            test_metrics = metrics[years].get(test, {})
            # XCTest's units: seconds, thousands of instructions, and kB of 1,000 bytes.
            cpu = find(test_metrics, "CPU Time")
            instructions = find(test_metrics, "CPU Instructions Retired")
            memory = find(test_metrics, "Memory Peak Physical")
            row += f" {summary(cpu, 1000)} | {summary(instructions, 1 / 1000)} | {summary(memory, 1 / 1000, 1)} |"
        out.append(row)
    out.append("")
    print("\n".join(out))


main()
