#!/usr/bin/env python3
"""Validate running headers in the top margin of compiled test documents."""
from collections import Counter
from pathlib import Path
import re
import subprocess
import sys
import xml.etree.ElementTree as ET


def compact(text: str) -> str:
    return re.sub(r"\s+", "", text)


def page_number(label: str) -> int:
    if label.isdecimal():
        return int(label)
    if not re.fullmatch(r"[IVXLCDM]+", label):
        raise ValueError(f"Invalid printed page number: {label!r}")
    values = dict(zip("IVXLCDM", (1, 5, 10, 50, 100, 500, 1000)))
    result = previous = 0
    for char in reversed(label):
        current = values[char]
        result += -current if current < previous else current
        previous = current
    return result


def check(pdf: Path, report: str, mode: str) -> None:
    xml = subprocess.check_output(["pdftotext", "-bbox-layout", str(pdf), "-"])
    pages = ET.fromstring(xml).findall(".//{*}page")
    titles = {
        "HeaderAlpha": "研究背景",
        "HeaderBeta": "研究方案",
        "HeaderUnnumbered": "补充说明",
        "HeaderReference": "参考文献",
        "HeaderAppendix": "补充方法",
        "HeaderBackmatter": "致谢",
    }
    checked: Counter[str] = Counter()
    for physical_page, page in enumerate(pages, 1):
        words = page.findall(".//{*}word")
        if not words:
            continue
        text = compact("".join(word.text or "" for word in words))
        height = float(page.attrib["height"])
        header = compact("".join(
            word.text or "" for word in words
            if float(word.attrib["yMax"]) <= 75
        ))
        footer = compact("".join(
            word.text or "" for word in words
            if float(word.attrib["yMin"]) >= height - 90
        ))
        if mode == "contents" and "HeaderTestCover" in text:
            if header or footer:
                raise ValueError("The cover must have no running header or page number")
            continue

        number = page_number(footer)
        if mode == "body":
            matches = [marker for marker in titles if marker in text]
            if len(matches) != 1:
                raise ValueError(f"Cannot identify content on PDF page {physical_page}")
            marker = matches[0]
            title = titles[marker]
            checked[marker] += 1
            checked[f"{marker}-{'odd' if number % 2 else 'even'}"] += 1
        elif "目录排版条目" in text:
            title = "目录"
            checked["contents"] += 1
            checked["contents-odd" if number % 2 else "contents-even"] += 1
            if number >= 3 and number % 2:
                checked["contents-odd-continuation"] += 1
        elif "HeaderBody" in text:
            title = "示例章节"
            checked["body"] += 1
        else:
            raise ValueError(f"Unexpected content on PDF page {physical_page}")

        expected = compact(title if number % 2 else report)
        if header != expected:
            raise ValueError(
                f"PDF page {physical_page} (printed {footer}): "
                f"expected header {expected!r}, got {header!r}"
            )

    if mode == "body":
        for marker in titles:
            if checked[marker] < 3:
                raise ValueError(f"Expected at least three pages for {marker}")
            for parity in ("odd", "even"):
                if not checked[f"{marker}-{parity}"]:
                    raise ValueError(f"Missing {parity}-page coverage for {marker}")
        count = sum(checked[marker] for marker in titles)
    else:
        for key in ("contents-odd", "contents-even", "contents-odd-continuation", "body"):
            if not checked[key]:
                raise ValueError(f"Missing coverage: {key}")
        count = checked["contents"] + checked["body"]
    print(f"PASS: {mode}, {count} page headers checked")


if __name__ == "__main__":
    try:
        if len(sys.argv) != 4 or sys.argv[3] not in ("body", "contents"):
            raise ValueError("Usage: check-running-headers.py PDF REPORT-HEADER body|contents")
        check(Path(sys.argv[1]), sys.argv[2], sys.argv[3])
    except (OSError, ValueError, ET.ParseError, subprocess.CalledProcessError) as error:
        raise SystemExit(str(error)) from error
