#!/bin/sh
# Re-check the library-entry packet. Offline. Python 3 standard library only.
set -eu
cd "$(dirname "$0")"
export PYTHONDONTWRITEBYTECODE=1
python3 - <<'PY'
import hashlib, importlib.util, re, shutil, tempfile
from pathlib import Path

root = Path(".").resolve()
bundles = root / "bundles"
common = bundles / "common"
spec = importlib.util.spec_from_file_location("register", common / "register.py")
register = importlib.util.module_from_spec(spec)
spec.loader.exec_module(register)

def parse(text):
    rows = []
    for line in text.splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        line = line[len("CHECK "):] if line.startswith("CHECK ") else line
        left, right = line.split("=>")
        flags, final, values = [part.strip() for part in right.split("|")]
        head, *steps = [part.strip() for part in left.split("|")]
        name, rule = head.split()
        writes = [tuple(int(x) for x in pair.split()) for pair in steps]
        flag_list = [tok == "true" for tok in flags.split()]
        fr, fv = final.split()
        seen = [int(x) for x in values.split()]
        rows.append((name, rule, writes, flag_list, (int(fr), int(fv)), seen))
    return rows

def check_rows(rows, fn):
    bad = []
    for name, rule, writes, flags, final, seen in rows:
        got_flags, got_state, got_seen = fn(rule, writes)
        if got_flags != flags or got_state != final or got_seen != seen:
            bad.append(name + " " + rule)
    return bad

examples = (common / "examples.txt").read_text()
rows = parse(examples)
entry = (bundles / "entry" / "README.md").read_text()
baseline = (bundles / "baseline" / "README.md").read_text()
corrections = (bundles / "entry" / "corrections.md").read_text()
checks = [ln.strip()[6:] for ln in entry.splitlines() if ln.strip().startswith("CHECK ")]
example_body = [ln.strip() for ln in examples.splitlines() if ln.strip() and not ln.startswith("#")]

def words(text):
    return len(re.findall(r"\S+", text))

failures = []

def expect(cond, label):
    print(("PASS " if cond else "FAIL ") + label)
    if not cond:
        failures.append(label)

expect(check_rows(rows, register.run) == [], "examples match register.py")
expect(checks == example_body, "entry CHECK lines match examples.txt")
expect(words(entry) < 2000 and words(baseline) < 2000, "both notes under 2000 words (%d, %d)" % (words(entry), words(baseline)))
blob = "\n".join(
    p.read_text()
    for p in bundles.rglob("*")
    if p.is_file() and p.suffix in {".py", ".txt", ".md"}
)
for banned in ("/Users/", "http://", "https://", "MetaCoding", "Duke"):
    expect(banned not in blob, "packet has no %s" % banned)
expect("## Dissent" in entry and "## Dissent" not in baseline and "CHECK " not in baseline, "dissent is only in the entry")
expect("Failed alternative" in entry and "Failed alternative" not in baseline, "failed alternative is only in the entry")
expect("## C0 — withdrawn" in corrections and "Claim: any two writes that share a rank" in corrections and "## C1 — current" in corrections and "Do not remove" in corrections, "correction history keeps the withdrawn claim")
expect((bundles / "SEPARATION.txt").is_file(), "separation note exists beside the packets")
for sub in ("common", "baseline", "entry"):
    expect(not (bundles / sub / "SEPARATION.txt").exists(), "separation note is outside " + sub)
    expect(not (bundles / sub / "finding.md").exists(), "finding is outside " + sub)

def isolated(edit):
    tmp = Path(tempfile.mkdtemp(prefix="libentry-"))
    try:
        shutil.copytree(bundles, tmp / "bundles")
        edit(tmp / "bundles")
        spec2 = importlib.util.spec_from_file_location("register_bad", tmp / "bundles" / "common" / "register.py")
        mod = importlib.util.module_from_spec(spec2)
        spec2.loader.exec_module(mod)
        text = (tmp / "bundles" / "common" / "examples.txt").read_text()
        return check_rows(parse(text), mod.run)
    finally:
        shutil.rmtree(tmp)

def flip_flag(b):
    p = b / "common" / "examples.txt"
    p.write_text(p.read_text().replace("true false | 10 7", "true true | 10 7", 1))

def relax_strict(b):
    p = b / "common" / "register.py"
    p.write_text(p.read_text().replace("rank > current", "rank >= current", 1))

expect(isolated(flip_flag) == ["retry strict"], "negative control: flipped retry flag is caught")
expect(isolated(relax_strict) == ["retry strict", "hidden strict"], "negative control: strict rewritten as >= is caught")
print("words entry %d baseline %d corrections %d" % (words(entry), words(baseline), words(corrections)))
for rel in ("common/register.py", "common/examples.txt"):
    digest = hashlib.sha256((common / rel.split("/")[-1]).read_bytes()).hexdigest()
    print("sha256 %s %s" % (rel, digest))
if failures:
    raise SystemExit(1)
print("ok")
PY
