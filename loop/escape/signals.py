import re

from cards import created_at, names
from gitlab import glab, people_notes


def excerpt(text, key=None):
    text = re.sub(r"\s+", " ", text)
    place = names(text, key) if key else None
    start = max(0, place.start() - 100) if place else 0
    return text[start:start + 300]


def signal(kind, ident, url, text):
    return {"id": f"{kind}:{ident}", "url": url, "text": text}


def note_signals(host, project, mr, verdict, own):
    notes = people_notes(host, project, mr["iid"], own)
    return [signal("note", note["id"], f"{mr['web_url']}#note_{note['id']}", excerpt(note["body"])) for note in notes if note["created_at"] > verdict]


def epic_signals(host, project, mr, keys, own):
    if not mr["target_branch"].startswith("epic/"):
        return []
    found = []
    for epic in glab(host, f"projects/{project}/merge_requests?state=all&source_branch={mr['target_branch']}&per_page=100"):
        for note in people_notes(host, project, epic["iid"], own):
            key = next((key for key in keys if names(note["body"], key)), None)
            if key:
                found.append(signal("epic", note["id"], f"{epic['web_url']}#note_{note['id']}", excerpt(note["body"], key)))
    return found


def card_signals(keys, cards, verdict_at):
    found = []
    for key, card in cards.items():
        text = f"{card['title']} {card.get('description') or ''}"
        if key in keys and card["status"].lower().startswith("cancel"):
            found.append(signal("cancelled", key, key, card["title"]))
        if key not in keys and created_at(card) > verdict_at:
            named = next((name for name in keys if names(text, name)), None)
            if named:
                found.append(signal("card", key, key, f"{card['title']} | {excerpt(text, named)}"))
    return found


def revert_signals(mr, mrs):
    pattern = rf"(?i)\brevert\w*[^.\n]{{0,80}}!{mr['iid']}\b"
    return [signal("revert", other["iid"], other["web_url"], other["title"]) for other in mrs if re.search(pattern, other.get("description") or "")]
