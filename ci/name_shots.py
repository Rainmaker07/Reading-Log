"""Copies test screenshots out under the names the tests gave them."""
import json, pathlib, re, shutil, sys

source, target = map(pathlib.Path, sys.argv[1:3])
target.mkdir(parents=True, exist_ok=True)
for test in json.loads((source / "manifest.json").read_text()):
    for item in test.get("attachments", []):
        name = re.sub(r"_\d+_[0-9A-F-]{36}(?=\.\w+$)", "", item["suggestedHumanReadableName"])
        # Failure reports have quotes in their names, which stops the whole upload.
        name = re.sub(r'["<>|*?:\r\n]', "", name)
        shutil.copy(source / item["exportedFileName"], target / name)
