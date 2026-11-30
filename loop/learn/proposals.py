import difflib
import fcntl
import hashlib
import json
import os
import re
import time

import lessons

LINES = 30
HEADER = "# Learned\n\nRules the owner approved from loop-learn. One line each; undo one with `loop-learn revert <id>`.\n\n"
SKILLS = ("work", "design", "triage", "review")


class Refused(Exception):
    pass


def number_of(text):
    return hashlib.sha256(text.encode()).hexdigest()[:8]


class Proposals:
    def __init__(self, folder, config, loop_dir):
        self.folder = os.path.join(folder, "proposals")
        self.config = config
        self.loop_dir = loop_dir
        os.makedirs(self.folder, exist_ok=True)

    def target(self, place):
        if place in SKILLS:
            return os.path.join(self.loop_dir, "learned", place + ".md")
        return os.path.join(self.config, "rules/learned.md")

    def path(self, proposal):
        if not re.fullmatch(r"[0-9a-f]{8}", proposal):
            raise Refused("no proposal " + proposal)
        return os.path.join(self.folder, proposal + ".json")

    def load(self, proposal):
        try:
            row = json.load(open(self.path(proposal)))
            return dict(row, id=row["id"], lesson=row["lesson"], status=row["status"])
        except (OSError, ValueError, KeyError, TypeError):
            raise Refused("no proposal " + proposal)

    def save(self, row):
        path = self.path(row["id"])
        with open(path + ".tmp", "w") as out:
            json.dump(row, out, ensure_ascii=False, indent=1)
        os.replace(path + ".tmp", path)

    def all(self, status=None):
        names = [name[:-5] for name in sorted(os.listdir(self.folder)) if re.fullmatch(r"[0-9a-f]{8}\.json", name)]
        rows = []
        for name in names:
            try:
                rows.append(self.load(name))
            except Refused:
                continue
        return sorted((row for row in rows if status in (None, row["status"])), key=lambda row: row.get("created", 0))

    def add(self, lesson, status, **more):
        proposal = number_of(lesson["lesson"])
        if os.path.exists(self.path(proposal)) and self.load(proposal)["status"] != "refused":
            return
        self.save(dict(more, id=proposal, lesson=lesson["lesson"], status=status, created=time.time()))

    def line(self, row):
        return "- " + row["lesson"]

    def content(self, row):
        path = self.checked(row)
        if os.path.isdir(path):
            raise Refused("%s is a folder" % path)
        return open(path).read() if os.path.exists(path) else ""

    def checked(self, row):
        path = self.target(row.get("place"))
        if row.get("target") != path:
            raise Refused("the proposal names a file it may not change")
        why = lessons.unsafe(row["lesson"])
        if row["id"] != number_of(row["lesson"]) or why:
            raise Refused("the proposal was changed after it was made" + (" (%s)" % why if why else ""))
        return path

    def diff(self, row):
        old = self.content(row)
        new = (old or HEADER) + self.line(row) + "\n"
        return "".join(difflib.unified_diff(old.splitlines(True), new.splitlines(True), row["target"], row["target"]))

    def replace(self, path, text):
        real = os.path.realpath(path)
        try:
            os.makedirs(os.path.dirname(real), exist_ok=True)
            with open(real + ".loop-learn", "w") as out:
                out.write(text)
            os.replace(real + ".loop-learn", real)
        except OSError as problem:
            raise Refused("could not write %s: %s" % (path, problem.strerror))

    def decide(self, proposal, needed, change):
        with open(os.path.join(self.folder, ".lock"), "w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            row = self.load(proposal)
            if row["status"] != needed:
                raise Refused("%s is %s, not %s" % (proposal, row["status"], needed))
            done, path = change(row)
            self.save(dict(row, status=done, decided=time.time()))
            return path

    def approve(self, proposal):
        return self.decide(proposal, "pending", self.write_line)

    def reject(self, proposal):
        return self.decide(proposal, "pending", lambda row: ("rejected", None))

    def revert(self, proposal):
        return self.decide(proposal, "approved", self.remove_line)

    def write_line(self, row):
        path, old = self.checked(row), self.content(row)
        if sum(line.startswith("- ") for line in old.splitlines()) >= LINES:
            raise Refused("%s is full (%d lines): revert one that no longer helps, or move one into a script" % (path, LINES))
        if old and not old.endswith("\n"):
            old += "\n"
        self.replace(path, (old or HEADER) + self.line(row) + "\n")
        return "approved", path

    def remove_line(self, row):
        path = self.checked(row)
        lines = self.content(row).splitlines(True)
        kept = [line for line in lines if line.strip() != self.line(row)]
        if len(kept) == len(lines):
            raise Refused("its line is not in %s any more" % path)
        self.replace(path, "".join(kept))
        return "reverted", path
