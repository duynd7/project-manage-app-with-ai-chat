"""Append an exception to a specific calendar (by UID) in an MS Project XML file.

Usage:
  python add_resource_exception.py <xml_path> <calendar_uid> <from_date> <to_date> <name> [--half-day-pm]

--half-day-pm means: mark the day as working but only 13:00-17:00 (afternoon only),
i.e., a morning-off exception. Without the flag, the exception is a full day off.
"""
import re
import sys
from datetime import date


def build_full_day_off(indent: str, from_date: str, to_date: str, name: str) -> str:
    d_from = date.fromisoformat(from_date)
    d_to = date.fromisoformat(to_date)
    occurrences = (d_to - d_from).days + 1
    return (
        f"{indent}<Exception>\n"
        f"{indent}    <EnteredByOccurrences>0</EnteredByOccurrences>\n"
        f"{indent}    <TimePeriod>\n"
        f"{indent}        <FromDate>{from_date}T00:00:00</FromDate>\n"
        f"{indent}        <ToDate>{to_date}T23:59:00</ToDate>\n"
        f"{indent}    </TimePeriod>\n"
        f"{indent}    <Occurrences>{occurrences}</Occurrences>\n"
        f"{indent}    <Name>{name}</Name>\n"
        f"{indent}    <Type>1</Type>\n"
        f"{indent}    <DayWorking>0</DayWorking>\n"
        f"{indent}</Exception>\n"
    )


def build_half_day_pm(indent: str, from_date: str, to_date: str, name: str) -> str:
    d_from = date.fromisoformat(from_date)
    d_to = date.fromisoformat(to_date)
    occurrences = (d_to - d_from).days + 1
    return (
        f"{indent}<Exception>\n"
        f"{indent}    <EnteredByOccurrences>0</EnteredByOccurrences>\n"
        f"{indent}    <TimePeriod>\n"
        f"{indent}        <FromDate>{from_date}T00:00:00</FromDate>\n"
        f"{indent}        <ToDate>{to_date}T23:59:00</ToDate>\n"
        f"{indent}    </TimePeriod>\n"
        f"{indent}    <Occurrences>{occurrences}</Occurrences>\n"
        f"{indent}    <Name>{name}</Name>\n"
        f"{indent}    <Type>1</Type>\n"
        f"{indent}    <DayWorking>1</DayWorking>\n"
        f"{indent}    <WorkingTimes>\n"
        f"{indent}        <WorkingTime>\n"
        f"{indent}            <FromTime>13:00:00</FromTime>\n"
        f"{indent}            <ToTime>17:00:00</ToTime>\n"
        f"{indent}        </WorkingTime>\n"
        f"{indent}    </WorkingTimes>\n"
        f"{indent}</Exception>\n"
    )


def main() -> int:
    args = sys.argv[1:]
    half_day = False
    if "--half-day-pm" in args:
        half_day = True
        args.remove("--half-day-pm")
    if len(args) != 5:
        print(__doc__)
        return 1

    xml_path, cal_uid, from_date, to_date, name = args
    cal_uid = int(cal_uid)

    with open(xml_path, "r", encoding="utf-8") as f:
        content = f.read()

    # Find the calendar block with the matching UID
    cal_pattern = re.compile(r"(<Calendar>\s*<UID>(\d+)</UID>.*?</Calendar>)", re.DOTALL)
    target_match = None
    for m in cal_pattern.finditer(content):
        if int(m.group(2)) == cal_uid:
            target_match = m
            break

    if not target_match:
        print(f"ERROR: Calendar UID {cal_uid} not found", file=sys.stderr)
        return 1

    cal_text = target_match.group(1)
    cal_start, cal_end = target_match.span(1)

    # Determine indent by looking at existing <Exception>
    existing = re.search(r"\n( +)<Exception>", cal_text)
    exc_indent = existing.group(1) if existing else "                "

    builder = build_half_day_pm if half_day else build_full_day_off
    new_exc = builder(exc_indent, from_date, to_date, name)

    if "<Exceptions>" in cal_text:
        # Locate the closing </Exceptions> and insert before it, preserving its indent
        closing = re.search(r"\n( +)</Exceptions>", cal_text)
        close_indent = closing.group(1) if closing else exc_indent[:-4]
        new_cal_text = cal_text.replace(
            f"\n{close_indent}</Exceptions>",
            f"\n{new_exc}{close_indent}</Exceptions>",
            1,
        )
    else:
        # Create <Exceptions> block before </Calendar>
        end_match = re.search(r"\n( +)</Calendar>", cal_text)
        cal_indent = end_match.group(1) if end_match else "        "
        exceptions_indent = cal_indent + "    "
        exc_indent = exceptions_indent + "    "
        new_exc = builder(exc_indent, from_date, to_date, name)
        exceptions_block = (
            f"{exceptions_indent}<Exceptions>\n"
            f"{new_exc}"
            f"{exceptions_indent}</Exceptions>\n"
        )
        new_cal_text = cal_text.replace(
            f"{cal_indent}</Calendar>",
            exceptions_block + f"{cal_indent}</Calendar>",
            1,
        )

    new_content = content[:cal_start] + new_cal_text + content[cal_end:]
    with open(xml_path, "w", encoding="utf-8") as f:
        f.write(new_content)

    print(f"Added exception to calendar UID {cal_uid}: {name} {from_date} ({'half-day PM' if half_day else 'full day'})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
