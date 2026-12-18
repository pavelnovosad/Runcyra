#!/usr/bin/env python3
"""Convert `flutter test --file-reporter json:<path>` output to JUnit XML."""

import json
import pathlib
import sys
import xml.etree.ElementTree as ET


def convert_events_to_junit(raw_lines: list[str]) -> ET.ElementTree:
    suites: dict[int, str] = {}
    tests: dict[int, dict] = {}
    order: list[int] = []

    for line in raw_lines:
        stripped = line.strip()
        if not stripped or not stripped.startswith("{"):
            continue
        try:
            ev = json.loads(stripped)
        except json.JSONDecodeError:
            continue

        ev_type = ev.get("type")
        ev_time = ev.get("time", 0)

        if ev_type == "suite":
            suite = ev.get("suite") or {}
            sid = suite.get("id")
            if sid is not None:
                suites[sid] = suite.get("path") or f"suite-{sid}"
        elif ev_type == "testStart":
            test = ev.get("test") or {}
            tid = test.get("id")
            if tid is not None:
                tests[tid] = {
                    "id": tid,
                    "name": test.get("name") or f"test-{tid}",
                    "suite_id": test.get("suiteID"),
                    "start_time": ev_time,
                    "duration_ms": 0,
                    "result": None,
                    "skipped": False,
                    "hidden": False,
                    "errors": [],
                }
                order.append(tid)
        elif ev_type == "error":
            tid = ev.get("testID")
            if tid in tests:
                msg = ev.get("error") or ""
                trace = ev.get("stackTrace") or ""
                tests[tid]["errors"].append((msg, trace))
        elif ev_type == "testDone":
            tid = ev.get("testID")
            if tid in tests:
                rec = tests[tid]
                rec["duration_ms"] = max(0, ev_time - rec["start_time"])
                rec["result"] = ev.get("result")
                rec["skipped"] = bool(ev.get("skipped"))
                rec["hidden"] = bool(ev.get("hidden"))

    grouped: dict[str, list[dict]] = {}
    for tid in order:
        rec = tests[tid]
        if rec["hidden"] and rec["result"] == "success":
            continue
        suite_name = suites.get(rec["suite_id"], "flutter_test")
        grouped.setdefault(suite_name, []).append(rec)

    root = ET.Element("testsuites")
    total_tests = 0
    total_failures = 0
    total_errors = 0
    total_skipped = 0
    total_time = 0.0

    for suite_name, recs in grouped.items():
        suite_failures = sum(1 for r in recs if r["result"] == "failure")
        suite_errors = sum(1 for r in recs if r["result"] == "error")
        suite_skipped = sum(1 for r in recs if r["skipped"])
        suite_time = sum(r["duration_ms"] for r in recs) / 1000.0

        total_tests += len(recs)
        total_failures += suite_failures
        total_errors += suite_errors
        total_skipped += suite_skipped
        total_time += suite_time

        ts_el = ET.SubElement(
            root,
            "testsuite",
            {
                "name": suite_name,
                "tests": str(len(recs)),
                "failures": str(suite_failures),
                "errors": str(suite_errors),
                "skipped": str(suite_skipped),
                "time": f"{suite_time:.3f}",
            },
        )

        for rec in recs:
            tc_el = ET.SubElement(
                ts_el,
                "testcase",
                {
                    "classname": suite_name,
                    "name": rec["name"],
                    "time": f"{rec['duration_ms'] / 1000.0:.3f}",
                },
            )
            if rec["skipped"]:
                ET.SubElement(tc_el, "skipped")
            elif rec["result"] in ("failure", "error"):
                tag = "failure" if rec["result"] == "failure" else "error"
                msg_parts = [m for m, _ in rec["errors"] if m]
                trace_parts = [f"{m}\n{t}".strip() for m, t in rec["errors"] if m or t]
                fail_el = ET.SubElement(
                    tc_el,
                    tag,
                    {"message": (msg_parts[0] if msg_parts else f"Test {rec['result']}")},
                )
                if trace_parts:
                    fail_el.text = "\n---\n".join(trace_parts)

    root.set("tests", str(total_tests))
    root.set("failures", str(total_failures))
    root.set("errors", str(total_errors))
    root.set("skipped", str(total_skipped))
    root.set("time", f"{total_time:.3f}")

    tree = ET.ElementTree(root)
    ET.indent(tree, space="  ")
    return tree


def main(argv: list[str] | None = None) -> int:
    args = sys.argv[1:] if argv is None else argv
    if len(args) != 2:
        sys.stderr.write("Usage: flutter_json_to_junit.py <input.json> <output.xml>\n")
        return 2

    input_path = pathlib.Path(args[0])
    output_path = pathlib.Path(args[1])
    output_path.parent.mkdir(parents=True, exist_ok=True)

    raw_lines = input_path.read_text(encoding="utf-8", errors="replace").splitlines()
    tree = convert_events_to_junit(raw_lines)
    tree.write(output_path, encoding="utf-8", xml_declaration=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
