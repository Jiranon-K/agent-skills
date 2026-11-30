import difflib
import hashlib
import json
import os
import re
import time

LINES = 30
HEADER = "# Learned\n\nRules the owner approved from loop-learn. One line each; undo one with `loop-learn revert <id>`.\n\n"
SKILLS = ("work", "design", "triage", "review", "design-review", "merge-approved", "e2e", "summary", "start", "board")


class Refused(Exception):
    pass


class Proposals:
    def __init__(self, folder, home, loop_dir):
        self.folder = os.path.join(folder, "proposals")
        self.home = home
        self.loop_dir = loop_dir
        os.makedirs(self.folder, exist_ok=True)

    def target(self, place):
        if place in SKILLS:
            return os.path.join(self.loop_dir, "learned", place + ".md")
        return os.path.join(self.home, ".claude/rules/learned.md")

    def path(self, proposal):
        if not re.fullmatch(r"[0-9a-f]{8}", proposal):
            raise Refused("no proposal " + proposal)
        return os.path.join(self.folder, proposal + ".json")

    def load(self, proposal):
        try:
            return json.load(open(self.path(proposal)))
        except (OSError, ValueError):
            raise Refused("no proposal " + proposal)

    def save(self, row):
        path = self.path(row["id"])
        with open(path + ".tmp", "w") as out:
            json.dump(row, out, ensure_ascii=False, indent=1)
        os.replace(path + ".tmp", path)

    def all(self, status=None):
        rows = [json.load(open(os.path.join(self.folder, name))) for name in sorted(os.listdir(self.folder)) if name.endswith(".json")]
        return sorted((row for row in rows if status in (None, row["status"])), key=lambda row: row["created"])

    def add(self, lesson, status, **more):
        proposal = hashlib.sha256(lesson["lesson"].encode()).hexdigest()[:8]
        if not os.path.exists(self.path(proposal)):
            self.save(dict(more, id=proposal, lesson=lesson["lesson"], status=status, created=time.time()))
        return proposal

    def line(self, row):
        return "- " + row["lesson"]

    def content(self, row):
        path = self.checked(row)
        return open(path).read() if os.path.exists(path) else ""

    def checked(self, row):
        path = self.target(row.get("place"))
        if row.get("target") != path:
            raise Refused("the proposal names a file it may not change")
        return path

    def diff(self, row):
        old = self.content(row)
        new = (old or HEADER) + self.line(row) + "\n"
        return "".join(difflib.unified_diff(old.splitlines(True), new.splitlines(True), row["target"], row["target"]))

    def replace(self, path, text):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path + ".tmp", "w") as out:
            out.write(text)
        os.replace(path + ".tmp", path)

    def approve(self, proposal):
        row = self.load(proposal)
        if row["status"] != "pending":
            raise Refused("%s is %s, not pending" % (proposal, row["status"]))
        path, old = self.checked(row), self.content(row)
        lines = [line for line in old.splitlines() if line.startswith("- ")]
        if len(lines) >= LINES:
            raise Refused("%s is full (%d lines): revert one that no longer helps, or move one into a script" % (path, LINES))
        if old and not old.endswith("\n"):
            old += "\n"
        self.replace(path, (old or HEADER) + self.line(row) + "\n")
        self.save(dict(row, status="approved", decided=time.time()))
        return path

    def reject(self, proposal):
        row = self.load(proposal)
        if row["status"] != "pending":
            raise Refused("%s is %s, not pending" % (proposal, row["status"]))
        self.save(dict(row, status="rejected", decided=time.time()))

    def revert(self, proposal):
        row = self.load(proposal)
        if row["status"] != "approved":
            raise Refused("%s is %s, not approved" % (proposal, row["status"]))
        path = self.checked(row)
        lines = self.content(row).splitlines(True)
        kept = [line for line in lines if line.rstrip("\n") != self.line(row)]
        self.replace(path, "".join(kept))
        self.save(dict(row, status="reverted", decided=time.time()))
        return path
