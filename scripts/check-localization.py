"""Check every translation row and every literal localization lookup."""
import pathlib, re

root = pathlib.Path(__file__).resolve().parents[1]
source = (root / "Sources/AetherNote/Support/Localization.swift").read_text()
rows = re.findall(r'"([A-Za-z]+)": \[(.*)\],?$', source, re.M)
assert rows, "No localization entries found."
keys = set()
for key, row in rows:
    assert key not in keys, f"Duplicate localization: {key}"
    keys.add(key)
    translations = re.findall(r'"((?:[^"\\]|\\.)*)"', row)
    assert len(translations) == 3, key
    assert all(t.strip() for t in translations), f"Empty translation in: {key}"

used = set()
for file in (root / "Sources/AetherNote").rglob("*.swift"):
    for key in re.findall(r'\.l\("([A-Za-z]+)"\)', file.read_text()):
        assert key in keys, f"Missing localization key '{key}' in {file.relative_to(root)}"
        used.add(key)

print(f"Validated {len(keys)} trilingual strings across all Swift modules ({len(used)} literal call sites).")
