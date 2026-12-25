import json
import re
import subprocess
import time
from functools import lru_cache

RETRY_PAUSES = (5, 15, 30, 0)


@lru_cache(maxsize=None)
def glab(host, path):
    for pause in RETRY_PAUSES:
        answer = subprocess.run(["glab", "api", "--hostname", host, path], capture_output=True, text=True, stdin=subprocess.DEVNULL)
        if "HTTP 429" not in answer.stderr:
            break
        time.sleep(pause)
    if answer.returncode != 0:
        raise LookupError(f"{host}/{path}: {answer.stderr.strip()[:200]}")
    return json.loads(answer.stdout)


def glab_pages(host, path):
    found, page = [], 1
    while True:
        rows = glab(host, f"{path}&per_page=100&page={page}")
        found += rows
        if len(rows) < 100:
            return found
        page += 1


def notes_of(host, project, number):
    return glab_pages(host, f"projects/{project}/merge_requests/{number}/notes?sort=asc")


def people_notes(host, project, number, own):
    return [note for note in notes_of(host, project, number) if not note["system"] and note["author"]["username"] != own and not note["body"].startswith(":tada:")]


def first_pass(host, project, number):
    times = [note["created_at"] for note in notes_of(host, project, number) if note["body"].startswith("**Loop verdict: PASS")]
    return min(times, default=None)


def project_of(repo, checkout, config):
    known = config.get("LOOP_GLAB_REPO_" + re.sub(r"\W", "_", repo))
    if known:
        return known.split("/", 1)
    origin = subprocess.run(["git", "-C", checkout, "remote", "get-url", "origin"], capture_output=True, text=True).stdout.strip()
    found = re.match(r"(?:\w+://)?(?:[^@/]+@)?([^:/]+)(?::\d+)?[:/](.+?)(?:\.git)?$", origin)
    if not found:
        raise LookupError(f"{repo}: no GitLab project for {checkout}")
    return found.groups()
