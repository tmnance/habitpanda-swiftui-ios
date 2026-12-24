#!/usr/bin/env python3
"""The rules in CLAUDE.md that a script can check, run by `make lint`.

Reads the tracked files and the untracked ones git does not ignore. Prints `file:line: rule: detail` for each break
and exits 1 if there is any. Standard library only, for the Python that ships with macOS; run it with `python3 -I`.
"""

import os
import re
import subprocess
import sys

os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SELF = "scripts/lint-rules.py"
LISTED = subprocess.run(["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
                        capture_output=True, text=True, check=True).stdout.split("\0")
FILES = sorted(f for f in set(LISTED) if os.path.isfile(f) and f != SELF)
breaks = []


def report(path, line, rule, detail):
    breaks.append(f"{path}:{line}: {rule}: {detail}")


def text(path):
    with open(path, encoding="utf-8", errors="replace") as handle:
        return handle.read()


# A Swift comment, or a string: a comment marker inside a string is not a comment, nor the other way round.
SWIFT_TOKEN = re.compile(r'(//[^\n]*|/\*.*?\*/)|"""(?:\\.|.)*?"""|"(?:\\.|[^"\\\n])*"', re.S)


def blank(source, strings):
    """Swift source with its comments blanked, and its strings too if asked. Line numbers stay the same."""
    return SWIFT_TOKEN.sub(
        lambda m: re.sub(r"[^\n]", " ", m.group(0)) if m.group(1) or strings else m.group(0), source)


SWIFT = {f: text(f) for f in FILES if f.endswith(".swift")}
APP, TESTS, BENCHMARKS = "HabitPandaSwiftUI/", "HabitPandaSwiftUITests/", "Benchmarks/"

# (rule, the files it covers, the pattern that breaks it)
SWIFT_RULES = [
    ("Concurrency 1, the target is MainActor by default, so do not write it",
     lambda f: f.startswith((APP, TESTS)), re.compile(r"@MainActor\b")),
    ("Structure, delete(model:where:) deletes at once, outside the save, so delete object by object",
     lambda f: f.startswith(APP) and not f.endswith("/BenchmarkData.swift"),
     re.compile(r"\bdelete\(model:|^\s*model: \w+\.self\b")),
    ("Structure, log with a Logger from Log.swift, so the message can be read from the phone",
     lambda f: f.startswith(APP), re.compile(r"\b(?:print|debugPrint|NSLog)\(")),
    # With strings blanked, Color("page") reads as Color( and spaces.
    ("Structure, a color is a theme role, used through its generated symbol, never looked up by name",
     lambda f: f.startswith((APP, TESTS)), re.compile(r"\b(?:UI)?Color\((?:named:)?\s+[,)]")),
    ("Structure, a typeface is named only in Theme.swift, where a title or a large number takes its TitleStyle",
     lambda f: f.startswith(APP) and not f.endswith("/Shared/Theme.swift"),
     re.compile(r"\bFont\.custom\(|\.font\(\.custom\(|\bUIFont\(name:")),
    ("Testing, XCTest is only for Benchmarks/; tests use Swift Testing",
     lambda f: not f.startswith(BENCHMARKS), re.compile(r"\bimport\s+(?:\w+\s+)?XCTest\b")),
    ("Testing 2, dates come from Calendar.newYork and fixed days",
     lambda f: f.startswith(TESTS),
     re.compile(r"\bDate\(\)|\bDate\.now\b|\bCalendar\.current\b|(?<![\w)\]?!])\.(?:now|current)\b")),
]
UNSAFE = re.compile(r"@unchecked\s+Sendable|\bnonisolated\(unsafe\)|@preconcurrency\b")


def check_swift():
    for path, source in SWIFT.items():
        lines, commented = blank(source, True).split("\n"), blank(source, False).split("\n")
        original, depth = source.split("\n"), 0
        # A line with a comment is one that blanking its comments changed. A MARK names no reason.
        has_comment = [a.rstrip() != b.rstrip() and "// MARK:" not in a for a, b in zip(original, commented)]
        for i, line in enumerate(lines):
            for rule, covers, pattern in SWIFT_RULES:
                if covers(path) and pattern.search(line):
                    report(path, i + 1, rule, original[i].strip())
            above = i > 0 and has_comment[i - 1] and not commented[i - 1].strip()
            if UNSAFE.search(line) and not has_comment[i] and not above:
                report(path, i + 1, "Concurrency 6, needs a comment naming the reason", original[i].strip())
            depth += bool(re.match(r"\s*#if\b", line)) - bool(re.match(r"\s*#endif\b", line))
            if depth and re.search(r"#Index\b", line):
                report(path, i + 1, "Structure, @Model drops an #Index inside #if without a word", line.strip())


BRITISH = re.compile(
    r"\w*(?:colour|behaviour|favour|honour|neighbour|labour|catalogue|licence)\w*"
    r"|\b(?:grey\w*|centre[sd]?|metres?|programmes?|maths|(?:label|model|travel)l(?:ed|ing)"
    r"|(?:organ|real|recogn|optim|minim|maxim|custom|priorit|summar|visual|normal|initial|serial|categor|emphas"
    r"|util|author|standard|special|synchron|apolog|memor|critic|stabil|personal|familiar)"
    r"is(?:e|ed|er|es|ing|ation|ations))\b", re.I)


def check_spelling():
    for path in FILES:
        if path.endswith((".md", ".swift", ".json", ".py", ".sh", ".yml")):
            for number, line in enumerate(text(path).split("\n"), 1):
                for match in BRITISH.finditer(line):
                    report(path, number, "American spelling", match.group(0))


def check_makefile():
    """A recipe with several steps on one shell line, or a pipe, starts with $(STRICT)."""
    logical, first = "", 0
    for number, line in enumerate(text("Makefile").split("\n"), 1):
        if not logical:
            if not line.startswith("\t"):
                continue
            first = number
        logical += line.rstrip("\\").strip() + " "
        if line.endswith("\\"):
            continue
        unquoted = re.sub(r"'[^']*'|\"[^\"]*\"", "", logical)
        steps = number > first or re.search(r"&&|[;|]|\$\(PRETTY\)", unquoted)
        if steps and not logical.lstrip("@-").startswith("$(STRICT)"):
            report("Makefile", first, "a multi-step recipe starts with $(STRICT)", logical[:60].strip())
        logical = ""


DOCS = ("CLAUDE.md", "README.md")
# Paths a doc names that are neither in the repo, ignored by git, nor named in the code.
ELSEWHERE = (
    "HabitPanda/",  # The backlog, in the owner's vault.
    "nyc.tmn.HabitPandaSwiftUI.plist",  # The app's settings, on the phone and in a backup.
)
# Names a doc gives that the code does not hold.
NOT_IN_CODE = {
    "ObservableObject",  # Named as what not to use (Concurrency 5).
}
FILE_NAME = re.compile(r"\.(?:swift|sh|py|json|yml|md|sqlite|plist|xcodeproj|xcassets|entitlements)\*?$")
TYPE = r"\b(?:class|struct|enum|actor|protocol|typealias)\s+"


def check_docs():
    # The code without its comments, since a name that only a comment still gives is stale too.
    swift = {f: blank(source, False) for f, source in SWIFT.items()}
    other = [re.sub(r"(?m)^\s*#.*$", "", text(f)) for f in FILES
             if f == "Makefile" or f.endswith((".yml", ".sh", ".py", ".json", ".plist"))]
    code = "\n".join(list(swift.values()) + other)
    words = set(re.findall(r"\w+", code)) | {os.path.basename(f).split(".")[0] for f in FILES}
    targets = set(re.findall(r"(?m)^([a-z-]+):", text("Makefile")))
    folders = {f.rsplit("/", i)[0] for f in LISTED for i in range(1, f.count("/") + 1)}
    tree = "\n".join(f"/{path}" for path in folders | set(LISTED) if os.path.exists(path)) + "\n"

    def exists(path):
        path = path.rstrip("*")
        bare = path.rstrip("/")
        return (f"/{bare}\n" in tree or path.startswith(ELSEWHERE) or path in code
                or subprocess.run(["git", "check-ignore", bare, bare + "/"], capture_output=True).returncode == 0)

    def declared(owner, member):
        """Whether a file that declares or extends `owner` declares `member`. True for a type that is not ours."""
        if not re.search(TYPE + owner + r"\b", code):
            return True
        homes = [s for s in swift.values() if re.search(rf"(?:{TYPE}|\bextension\s+)(?:\w+\.)*{owner}\b", s)]
        return any(re.search(rf"(?:\b(?:func|var|let|case)\s+|{TYPE}){member}\b", s) for s in homes)

    for doc in DOCS:
        for number, line in enumerate(text(doc).split("\n"), 1):
            for span in re.findall(r"`([^`]+)`", line):
                make = re.match(r"make ([a-z-]+)", span)
                if make:
                    if make.group(1) not in targets:
                        report(doc, number, "no such make target", span)
                    continue
                if "/" in span or FILE_NAME.search(span):
                    # A path, which may hold spaces, or a command with paths in it. Not a /skill, ~/path, or URL.
                    parts = [p for p in span.split() if "/" in p or FILE_NAME.search(p)]
                    if not exists(span):
                        for part in parts:
                            if not re.match(r"/[\w-]+$|~|https?:", part) and not exists(part):
                                report(doc, number, "no such file or folder", part)
                    continue
                for name in re.findall(r"\b[A-Za-z_]\w*", span):
                    # A plain lowercase word may be a command or a value, so only a name that looks like code.
                    if len(name) > 2 and re.search(r"[A-Z_]", name) and name not in words | NOT_IN_CODE:
                        report(doc, number, "a name the code does not hold", f"{name} in `{span}`")
                for owner, member in re.findall(r"(?=\b([A-Z]\w*)\.(\w+))", span):
                    if member in words and not declared(owner, member):
                        report(doc, number, f"{owner} declares no such member", span)


for check in (check_swift, check_spelling, check_makefile, check_docs):
    check()
for line in breaks:
    print(line)
if breaks:
    print(f"{len(breaks)} break(s) of the project's rules ({SELF})", file=sys.stderr)
sys.exit(1 if breaks else 0)
