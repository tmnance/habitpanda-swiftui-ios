#!/usr/bin/env python3
"""PreToolUse guard for the generated projects and the owner's data (CLAUDE.md, Structure and Personal data).

Refuses a file write into a generated .xcodeproj, Backups/, or Feedback/, a command that would change, delete, or
open in place a copy in Backups/, a forced `git add`, and a `git clean` that removes ignored files. Exit 2 refuses
the call and hands the reason to Claude; anything else lets it through.

It catches mistakes, not intent: it reads the command's text, so a script can get past it, and a harmless command
that quotes a protected path can be refused.
"""

import json
import os
import re
import sys

PROJECTS = {"habitpandaswiftui.xcodeproj", "habitpandabenchmarks.xcodeproj"}
DATA = {"backups", "feedback"}
CHANGERS = {"rm", "mv", "sqlite3", "truncate", "shred", "rmdir", "unlink", "tee", "chmod", "touch"}
IN_BACKUPS = re.compile(r"(^|[\s'\"/=>])Backups(?=[/\s'\"]|$)", re.I)


def refuse(reason):
    print(f"Refused by .claude/hooks/guard.py: {reason}", file=sys.stderr)
    sys.exit(2)


def check_write(path):
    """A data folder counts only at the top of a checkout (this one or a worktree), since the app has a
    SupportFiles/Feedback/ of its own. Names compare without case, as the Mac's file system does."""
    parts = path.split(os.sep)
    for i, part in enumerate(parts):
        if part.lower() in PROJECTS:
            refuse(f"{part} is generated. Change its project.yml and run `make project`.")
        if part.lower() in DATA and os.path.exists(os.path.join(os.sep, *parts[:i], ".git")):
            refuse(f"{part}/ is the owner's data: read it, never write it.")


def check_command(command):
    in_backups = False
    for step in re.split(r"&&|\|\||[;|\n]", command):
        words = [w.strip("'\"") for w in step.split()]
        through_xargs = "xargs" in words[:1]
        while words and (words[0] in ("sudo", "env", "command", "xargs", "do", "then") or "=" in words[0]):
            words = words[1:]
        if not words:
            continue
        name = os.path.basename(words[0])
        if name == "git":
            check_git(words[1:])
        names_backups = bool(IN_BACKUPS.search(step))
        if name == "cd":
            in_backups = names_backups
            continue
        if not (names_backups or in_backups or through_xargs and IN_BACKUPS.search(command)):
            continue
        changes = (
            name in CHANGERS
            or name == "find" and ("-delete" in words or CHANGERS & set(words))
            or name in ("sed", "perl") and any(re.match(r"-[a-zA-Z]*i", w) for w in words[1:])
            or name in ("cp", "ditto", "rsync") and IN_BACKUPS.search(words[-1])
            or re.search(r">\s*['\"]?[^\s'\"]*Backups/", step, re.I)
        )
        if changes:
            refuse("a copy in Backups/ is never changed, opened in place, or deleted without the owner asking. "
                   "Copy it to the scratchpad and work on the duplicate.")


def check_git(words):
    while words and words[0].startswith("-"):
        words = words[2:] if words[0] in ("-C", "-c") else words[1:]
    flags = [w for w in words[1:] if w.startswith("-")]
    if words[:1] == ["add"] and any(w == "--force" or re.match(r"-[a-zA-Z]*f", w) for w in flags):
        refuse("a forced `git add` would stage an ignored file. Backups/ and Feedback/ are never committed.")
    if words[:1] == ["clean"] and any(re.match(r"-[a-zA-Z]*[xX]", w) for w in flags):
        refuse("`git clean` with -x or -X deletes ignored files, and Backups/ and Feedback/ are ignored. "
               "Use `make clean` for build products.")


call = json.load(sys.stdin)
args = call.get("tool_input") or {}
if call.get("tool_name") == "Bash":
    check_command(args.get("command") or "")
else:
    target = args.get("file_path") or args.get("notebook_path") or ""
    check_write(os.path.realpath(os.path.join(call.get("cwd") or ".", target)))
