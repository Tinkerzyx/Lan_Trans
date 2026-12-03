"""Independent parser for actual Windows header-only export; no formatter."""
import pathlib
import sys


def verify(path):
    fields = {}
    for line in pathlib.Path(path).read_text(encoding="utf-8").splitlines():
        if not line or line.startswith("#"):
            continue
        key, value = line.split(" ", 1)
        assert key not in fields, key
        fields[key] = bytes.fromhex(value)
    expected = {
        "root": ("目录 资料 👋", 0, 2),
        "nested": ("嵌套", 0, 2),
        "empty-directory": ("空目录", 0, 2),
        "regular0": ("zero.bin", 0, 1),
        "regular17": ("中文 文件.bin", 17, 1),
        "retparent": (".", 0, 3),
        "retparent-times": (".", 0, 3),
        "large64": ("large.bin", 0x100000001, 1),
    }
    assert set(fields) == {key + ".header" for key in expected} | {"regular17.body-example"}
    for key, metadata in expected.items():
        wire = fields[key + ".header"]
        assert wire[4:5] == b":" and wire[-1:] == b":" and b"\0" not in wire
        assert len(wire[:4]) == 4 and all(c in b"0123456789abcdef" for c in wire[:4])
        assert int(wire[:4], 16) == len(wire), (key, "self-inclusive UTF8 byte length")
        parts = wire[5:].decode("utf-8", errors="strict").split(":")
        assert (parts[0], int(parts[1], 16), int(parts[2], 16)) == metadata, key
        extras = dict(part.split("=", 1) for part in parts[3:] if part)
        assert extras == ({} if key == "retparent" else {"14": "6553f100", "16": "6553f0ff"}), key
    assert fields["regular17.body-example"] == b"directory fixture"
    assert len(fields["regular17.body-example"]) == expected["regular17"][1]
    print("PASS independent Windows directory headers: 8 records, UTF8 byte boundaries, types 1/2/3, times, 4GiB+1 metadata; HEADER-ONLY")


if __name__ == "__main__":
    verify(sys.argv[1])
