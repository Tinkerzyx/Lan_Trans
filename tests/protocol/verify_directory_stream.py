"""Independent parser of captured tree bytes; never formats a producer stream."""
import hashlib
import pathlib
import sys


def load(path):
    fields = {}
    for line in pathlib.Path(path).read_text(encoding="utf-8").splitlines():
        if line and not line.startswith("#"):
            key, value = line.split(" ", 1)
            assert key not in fields
            fields[key] = bytes.fromhex(value)
    return fields


def verify(kind, path):
    fields = load(path)
    wire = fields["tree.stream"]
    root = "目录 资料 👋"
    stack, entries = [], {}
    at, closed, headers = 0, False, 0
    while at < len(wire):
        assert not closed and len(wire) - at >= 5
        assert all(c in b"0123456789abcdefABCDEF" for c in wire[at:at + 4])
        length = int(wire[at:at + 4], 16)
        assert 8 <= length <= 8192 and length <= len(wire) - at
        record = wire[at:at + length]
        assert record[4:5] == b":" and record[-1:] == b":" and b"\0" not in record
        end = 5
        while end < len(record):
            if record[end:end + 1] == b":":
                if record[end:end + 2] == b"::":
                    end += 2
                    continue
                break
            end += 1
        assert end < len(record)
        # Original Windows ConvertShareMsgEscape maps double colons to semicolon.
        name = record[5:end].decode("utf-8").replace("::", ";")
        assert name and "/" not in name and "\\" not in name and name != ".."
        parts = record[end + 1:].decode("ascii").split(":")
        assert len(parts) >= 3 and parts[-1] == ""
        size, attr = int(parts[0], 16), int(parts[1], 16)
        mode = attr & 255
        assert mode in (1, 2, 3) and 0 <= size <= 2 * 1024 * 1024
        at += length
        headers += 1
        if mode == 3:
            assert stack and name == "." and size == 0
            stack.pop()
            closed = not stack
            continue
        assert name != "."
        if not stack:
            assert not entries and mode == 2 and name == root
        path_name = "/".join(stack + [name])
        assert path_name not in entries
        if mode == 2:
            assert size == 0 and len(stack) < 32
            entries[path_name] = None
            stack.append(name)
        else:
            assert stack and size <= len(wire) - at
            entries[path_name] = wire[at:at + size]
            at += size
    assert closed and not stack and at == len(wire)
    expected = {
        root: None,
        root + "/嵌套": None,
        root + "/嵌套/empty": None,
        root + "/嵌套/中文 文件.bin": b"directory fixture",
        root + "/zero.bin": b"",
    }
    if kind == "windows":
        expected[root + "/嵌套/chunks.bin"] = bytes((i * 37 + 11) & 255 for i in range(65553))
        expected[root + "/表情 👋.txt"] = b"emoji"
    else:
        assert kind == "mac"
        expected[root + "/a;b.bin"] = b"colon"
    assert entries == expected, (set(entries), set(expected))
    manifest = "".join(
        f"D\t{name}\n" if value is None else
        f"F\t{name}\t{len(value)}\t{hashlib.sha256(value).hexdigest()}\n"
        for name, value in sorted(entries.items())
    ).encode("utf-8")
    if "tree.manifest" in fields:
        assert fields["tree.manifest"] == manifest
    print(f"PASS independent {kind} tree: {headers} headers, {len(entries)} entries, "
          f"{sum(len(v) for v in entries.values() if v is not None)} body bytes, exact contents/root return")
    print("stream SHA256", hashlib.sha256(wire).hexdigest())
    print("Windows-decoded manifest SHA256", hashlib.sha256(manifest).hexdigest())


if __name__ == "__main__":
    verify(sys.argv[1], sys.argv[2])
