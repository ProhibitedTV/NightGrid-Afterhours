"""Compare lexical hot-path findings, not runtime timings or deletion authority."""
import argparse
import collections
import json
from pathlib import Path


def counts(report):
    result = collections.Counter()
    for field in ("frame_callback_cost_candidates", "frame_helper_cost_candidates"):
        for row in report.get(field, []):
            key = (row["path"], row.get("entry", row["function"]),
                   row["function"], row["category"])
            result[key] += row["matches"]
    return result


def compare(before, after):
    old, new = counts(before), counts(after)
    return new - old, old - new


def summary(before, after):
    added, removed = compare(before, after)
    lines = ["## Runtime overhead review", "",
             "Lexical candidate counts only. Review new work for necessity, ownership and native profiling.",
             "No automatic failure or deletion based on findings.", "",
             f"Increased candidate occurrences: **{sum(added.values())}**",
             f"Decreased candidate occurrences: **{sum(removed.values())}**", ""]
    for title, changes in (("Increased", added), ("Decreased", removed)):
        lines += [f"### {title}", ""]
        for (path, entry, function, category), count in sorted(changes.items()):
            # Keep untrusted source text out of Markdown markup.
            safe = lambda s: str(s).replace("`", "'").replace("\n", " ")
            lines.append(f"- `{safe(path)}` / `{safe(entry)} → {safe(function)}` — {safe(category)}: {count}")
        if not changes:
            lines.append("- None")
        lines.append("")
    return "\n".join(lines)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base", type=Path)
    parser.add_argument("head", type=Path)
    args = parser.parse_args()
    print(summary(json.loads(args.base.read_text()), json.loads(args.head.read_text())))
