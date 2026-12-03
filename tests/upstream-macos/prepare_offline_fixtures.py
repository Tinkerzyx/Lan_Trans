"""Prepare independent bytes/metadata from existing synthetic Windows references."""
import base64
import json
from pathlib import Path
import sys

root = Path(__file__).resolve().parents[2]
result = {"binary": [], "offers": []}
for name in ("v1-packets.txt", "ipdict-reference.txt", "crypto-capability-reference.txt", "file-offer-reference.txt"):
    for line in (root / "tests/protocol" / name).read_text().splitlines():
        if not line or line.startswith("#"):
            continue
        label, encoded = line.split()
        data = bytes.fromhex(encoded)
        b64 = base64.b64encode(data).decode()
        result["binary"].append({"name": name + ":" + label, "hex": encoded.lower(), "base64": b64})
        if name == "file-offer-reference.txt" and label.endswith(".legacy"):
            files = []
            for item in data.decode("utf-8").split("\x07"):
                if not item:
                    continue
                fields = item.split(":")
                attr = int(fields[4], 16)
                files.append({"id": int(fields[0]), "name": fields[1], "size": int(fields[2], 16),
                              "type": 1 if (attr & 255) == 2 else 0})
            result["offers"].append({"name": label, "base64": b64, "files": files})
Path(sys.argv[1]).write_text(json.dumps(result, ensure_ascii=False) + "\n")
