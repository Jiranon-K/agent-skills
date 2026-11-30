import re

NAMES = r"pass(?:word|wd|phrase|code)?|pwd|pw|secret|token|credential|api[_-]?key|access[_-]?key|private[_-]?key|client[_-]?secret|otp|pin|รหัสผ่าน|รหัส|โทเคน"

PATTERNS = [
    (r"-----BEGIN[^-\n]{0,40}KEY-----[\s\S]*?(?:-----END[^-\n]{0,40}KEY-----|$)", "<KEY>"),
    (r"https?://(?:hooks\.slack\.com|discord(?:app)?\.com/api/webhooks)/\S+", "<WEBHOOK>"),
    (r"(?i)\b(authorization|bearer|basic)\b[:\s]+[^\n]*", r"\1 <MASKED>"),
    (r"(?i)(\w*(?:%s)\w*)([\"'\\]*\s*[=:][^\n]*)" % NAMES, r"\1 <MASKED>"),
    (r"(?i)(--?(?:%s)\b)[ =][^\n]*" % NAMES, r"\1 <MASKED>"),
    (r"(?i)\b(%s)\b(\s+(?:is|=)?\s*)(?=\S*\d)\S+" % NAMES, r"\1 <MASKED>"),
    (r"(รหัสผ่าน|รหัส|โทเคน|ความลับ)[^\n]*[!-~]{2}[^\n]*", r"\1 <MASKED>"),
    (r"(?i)\b(%s)\s+(?:is|คือ)\s[^\n]*" % NAMES, r"\1 <MASKED>"),
    (r"(?i)\b(set-cookie|cookie)\s*:[^\n]*", r"\1 <MASKED>"),
    (r"(?i)\b(?:[0-9a-f]{1,4}:+){3,}[0-9a-f:]*", "<IP>"),
    (r"(?:(?<=\s)|^)(-u|--user)\s+\S+:\S+", r"\1 <MASKED>"),
    (r"(?:(?<=\s)|^)-p['\"]?[^\s'\"-][^\s'\"]{3,}['\"]?", "-p<MASKED>"),
    (r"(?i)\b(host|user(?:name)?|dsn|endpoint)\s*[:=]\s*\S+", r"\1: <HIDDEN>"),
    (r"\b[\w-]+(?:\.[\w-]+)*\.(?:amazonaws|tidbcloud|mongodb)\.[\w.]+", "<HOST>"),
    (r"(?i)\b(?:glpat|ghp|gho|ghs|ghu|github_pat|xox[abprs]|sk|pk|rk|npm|hf|AIza|ya29)[-_.A-Za-z0-9]{12,}", "<TOKEN>"),
    (r"\b(?:AKIA|ASIA)[A-Z0-9]{12,}", "<TOKEN>"),
    (r"eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}(?:\.[A-Za-z0-9_-]+)?", "<JWT>"),
    (r"([a-z][a-z0-9+.-]*://)[^/\s:@]+:[^/\s@]+@", r"\1<CRED>@"),
    (r"[\w.+-]+@[\w-]+\.[\w.]+", "<EMAIL>"),
    (r"\b(?:\d{1,3}\.){3}\d{1,3}\b", "<IP>"),
    (r"\b\d(?:[ -]?\d){8,}\b", "<NUMBER>"),
    (r"\b(?=[A-Fa-f]*\d|\d*[A-Fa-f])[A-Fa-f0-9]{20,}\b", "<HEX>"),
    (r"(?<![\w/.-])(?=[A-Za-z0-9+/]*\d)(?=[A-Za-z0-9+/]*[A-Z])(?=[A-Za-z0-9+/]*[a-z])[A-Za-z0-9+/]{32,}={0,2}", "<BLOB>"),
    (r"(?<![A-Za-z0-9/_.-])(?=[A-Za-z0-9_-]*\d)(?=[A-Za-z0-9_-]*[A-Z])(?=[A-Za-z0-9_-]*[a-z])[A-Za-z0-9_-]{14,}", "<BLOB>"),
]
COMPILED = [(re.compile(pattern), replacement) for pattern, replacement in PATTERNS]


def redact(text):
    for pattern, replacement in COMPILED:
        text = pattern.sub(replacement, text)
    return re.sub(r"[\x00-\x08\x0b-\x1f\x7f-\x9f]", " ", text)
