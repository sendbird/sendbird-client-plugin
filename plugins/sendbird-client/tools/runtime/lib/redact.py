"""Remove the App ID and the test users' tokens from every text file under a results folder, or from a stream.

    python3 -I redact.py <dir>
    <command> | python3 -I redact.py -

Sendbird endpoints carry the App ID in their host names (api-<app id>.sendbird.com), so logs and
console errors can contain it in any letter case. The value comes from RT_APP_ID. The test users'
tokens (RT_TOKEN_A and RT_TOKEN_B, from run.sh --test-users) are removed the same way, as <token>.
`<name>.raw` files are written out as `<name>` without the values and then removed.
With `-`, standard input is copied to standard output line by line without the values, so a host
driver's progress lines reach the terminal (and the agent reading it) already redacted.
"""
import os
import re
import sys

TEXT = (".json", ".jsonl", ".log", ".txt", ".raw", ".xml", ".md")


def secrets():
    """(pattern, replacement) pairs: the App ID, then each test user's token."""
    pairs = [(os.environ.get("RT_APP_ID", ""), "<app-id>")]
    pairs += [(os.environ.get(n, ""), "<token>") for n in ("RT_TOKEN_A", "RT_TOKEN_B")]
    return [(re.compile(re.escape(v), re.I), r) for v, r in pairs if v]


def clean(text, pats):
    for pat, rep in pats:
        text = pat.sub(rep, text)
    return text


def stream(pats):
    out = sys.stdout.buffer
    for line in iter(sys.stdin.buffer.readline, b""):
        text = line.decode("utf-8", "surrogateescape")
        out.write(clean(text, pats).encode("utf-8", "surrogateescape"))
        out.flush()
    return 0


def main():
    if len(sys.argv) != 2:
        print("usage: redact.py <dir> | redact.py -", file=sys.stderr)
        return 64
    pats = secrets()
    if sys.argv[1] == "-":
        return stream(pats)
    if not pats:
        return 0
    for d, _, names in os.walk(sys.argv[1]):
        for n in names:
            if not n.endswith(TEXT):
                continue
            p = os.path.join(d, n)
            try:
                text = open(p, encoding="utf-8", errors="replace").read()
            except OSError:
                continue
            cleaned = clean(text, pats)
            if n.endswith(".raw"):
                open(p[:-4], "w", encoding="utf-8").write(cleaned)
                os.remove(p)
            elif cleaned != text:
                open(p, "w", encoding="utf-8").write(cleaned)
    return 0


if __name__ == "__main__":
    sys.exit(main())
