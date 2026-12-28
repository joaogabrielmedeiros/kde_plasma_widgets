#!/usr/bin/env python3
"""Zero-dependency GNU gettext .po -> .mo compiler for Modern SysMonitor."""

import ast
import os
import struct
import sys


def parse_po(po_path: str) -> dict[str, str]:
    messages: dict[str, str] = {}
    msgid_parts: list[str] = []
    msgstr_parts: list[str] = []
    mode = None

    def flush():
        nonlocal msgid_parts, msgstr_parts
        if msgid_parts or msgstr_parts:
            key = "".join(msgid_parts)
            val = "".join(msgstr_parts)
            if val:
                messages[key] = val
        msgid_parts = []
        msgstr_parts = []

    def _eval_po_str(token: str) -> str:
        val = ast.literal_eval(token)
        if not isinstance(val, str):
            raise ValueError(f"Expected string literal in PO file, got {type(val).__name__}")
        return val

    with open(po_path, "r", encoding="utf-8") as f:
        for raw_line in f:
            line = raw_line.strip()
            if not line or line.startswith("#"):
                continue
            if line.startswith("msgid "):
                flush()
                mode = "id"
                msgid_parts.append(_eval_po_str(line[6:].strip()))
            elif line.startswith("msgstr "):
                mode = "str"
                msgstr_parts.append(_eval_po_str(line[7:].strip()))
            elif line.startswith('"') and mode in ("id", "str"):
                chunk = _eval_po_str(line)
                if mode == "id":
                    msgid_parts.append(chunk)
                else:
                    msgstr_parts.append(chunk)
        flush()

    return messages


def write_mo(messages: dict[str, str], mo_path: str) -> None:
    entries = sorted((k.encode("utf-8"), v.encode("utf-8")) for k, v in messages.items())
    count = len(entries)
    header_size = 28
    orig_table_offset = header_size
    trans_table_offset = orig_table_offset + count * 8
    strings_offset = trans_table_offset + count * 8

    orig_meta = []
    trans_meta = []
    ids_blob = bytearray()
    strs_blob = bytearray()

    for k_bytes, v_bytes in entries:
        orig_meta.append((len(k_bytes), strings_offset + len(ids_blob)))
        ids_blob.extend(k_bytes + b"\x00")

    strs_start = strings_offset + len(ids_blob)
    for _, v_bytes in entries:
        trans_meta.append((len(v_bytes), strs_start + len(strs_blob)))
        strs_blob.extend(v_bytes + b"\x00")

    os.makedirs(os.path.dirname(mo_path), exist_ok=True)
    with open(mo_path, "wb") as out:
        out.write(
            struct.pack(
                "<Iiiiiii",
                0x950412DE,
                0,
                count,
                orig_table_offset,
                trans_table_offset,
                0,
                0,
            )
        )
        for length, offset in orig_meta:
            out.write(struct.pack("<ii", length, offset))
        for length, offset in trans_meta:
            out.write(struct.pack("<ii", length, offset))
        out.write(ids_blob)
        out.write(strs_blob)


def main() -> int:
    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    translate_dir = os.path.join(repo_root, "translate")
    domain = "plasma_applet_org.kde.plasma.sysmonitor.modern"

    if not os.path.isdir(translate_dir):
        print("No translate/ directory found.", file=sys.stderr)
        return 1

    compiled = 0
    for fname in sorted(os.listdir(translate_dir)):
        if not fname.endswith(".po"):
            continue
        lang = fname[:-3]
        po_path = os.path.join(translate_dir, fname)
        mo_path = os.path.join(repo_root, "contents", "locale", lang, "LC_MESSAGES", f"{domain}.mo")
        msgs = parse_po(po_path)
        write_mo(msgs, mo_path)
        print(f"Compiled {fname} ({len(msgs)} entries) -> {os.path.relpath(mo_path, repo_root)}")
        compiled += 1

    return 0 if compiled > 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
