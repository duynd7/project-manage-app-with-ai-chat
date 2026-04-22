"""Add a project-wide holiday exception to every <Calendar> in an MS Project XML file.

Usage: python add_project_holiday.py <xml_path> <from_date> <to_date> <name>
Example: python add_project_holiday.py kvtm.xml 2026-04-30 2026-05-01 "Nghi le 30/4 - 1/5"
"""
import re
import sys
from datetime import date, timedelta


def build_exception_block(indent: str, from_date: str, to_date: str, name: str) -> str:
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


def already_present(calendar_text: str, from_date: str, to_date: str) -> bool:
    pattern = (
        rf"<FromDate>{re.escape(from_date)}T00:00:00</FromDate>\s*"
        rf"<ToDate>{re.escape(to_date)}T23:59:00</ToDate>"
    )
    return re.search(pattern, calendar_text) is not None


def process_calendar(cal_text: str, from_date: str, to_date: str, name: str) -> tuple[str, str]:
    """Returns (new_text, action) where action is 'skipped'/'appended'/'created'."""
    # Extract calendar name for reporting
    m = re.search(r"<UID>(\d+)</UID>\s*(?:<GUID>[^<]*</GUID>\s*)?<Name>([^<]+)</Name>", cal_text)
    cal_label = f"UID {m.group(1)} ({m.group(2)})" if m else "<unknown>"

    if already_present(cal_text, from_date, to_date):
        return cal_text, f"skipped  {cal_label} (already has this exception)"

    if "<Exceptions>" in cal_text:
        # Append new Exception before </Exceptions>
        # Detect indentation by looking at existing <Exception> tags
        existing = re.search(r"(\n)(\s+)<Exception>", cal_text)
        exc_indent = existing.group(2) if existing else "                "
        new_exc = build_exception_block(exc_indent, from_date, to_date, name)
        new_text = cal_text.replace("</Exceptions>", new_exc + exc_indent[:-4] + "</Exceptions>", 1)
        return new_text, f"appended {cal_label}"

    # No <Exceptions> element yet: create it before </Calendar>
    # Detect calendar-level indent from </WeekDays> or </Calendar>
    end_match = re.search(r"(\n)(\s+)</Calendar>", cal_text)
    cal_indent = end_match.group(2) if end_match else "        "
    exceptions_indent = cal_indent + "    "
    exc_indent = exceptions_indent + "    "
    new_exc = build_exception_block(exc_indent, from_date, to_date, name)
    exceptions_block = (
        f"{exceptions_indent}<Exceptions>\n"
        f"{new_exc}"
        f"{exceptions_indent}</Exceptions>\n"
    )
    new_text = cal_text.replace(f"{cal_indent}</Calendar>", exceptions_block + f"{cal_indent}</Calendar>", 1)
    return new_text, f"created  {cal_label} (new <Exceptions>)"


def main() -> int:
    if len(sys.argv) != 5:
        print(__doc__)
        return 1

    xml_path, from_date, to_date, name = sys.argv[1:]
    with open(xml_path, "r", encoding="utf-8") as f:
        content = f.read()

    # Split content by calendars using regex with a callback
    pattern = re.compile(r"<Calendar>.*?</Calendar>", re.DOTALL)
    reports: list[str] = []

    def replace_one(match: re.Match) -> str:
        new_text, action = process_calendar(match.group(0), from_date, to_date, name)
        reports.append(action)
        return new_text

    new_content = pattern.sub(replace_one, content)

    if new_content == content:
        print("No changes made.")
        return 0

    with open(xml_path, "w", encoding="utf-8") as f:
        f.write(new_content)

    print(f"Updated {xml_path}:")
    for r in reports:
        print(f"  {r}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
