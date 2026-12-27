#!/usr/bin/env python3
"""Add <queries> for the text-to-speech service to the compiled manifest of an APK.

  patch_manifest.py in.apk out.apk

Since Android 11 an app may only speak if its manifest asks for that service. Godot's
prebuilt template does not. This avoids a full Gradle build. The result must be
zipaligned and signed afterwards.
"""
import struct, sys, zipfile

ACTION = "android.intent.action.TTS_SERVICE"
ANDROID_NS = "http://schemas.android.com/apk/res/android"
POOL, START, END = 0x0001, 0x0102, 0x0103
NONE = 0xFFFFFFFF


def read_pool(chunk):
    _, header, _, count, styles, flags, start, _ = struct.unpack_from("<HHIIIIII", chunk)
    assert styles == 0, "styled strings are not supported"
    strings = []
    for off in struct.unpack_from(f"<{count}I", chunk, header):
        p = start + off
        if flags & 0x100:  # UTF-8: length in characters, then in bytes
            p += 2 if chunk[p] & 0x80 else 1
            n = chunk[p]
            p += 1
            if n & 0x80:
                n = (n & 0x7F) << 8 | chunk[p]
                p += 1
            strings.append(chunk[p:p + n].decode("utf-8"))
        else:
            n, = struct.unpack_from("<H", chunk, p)
            assert n < 0x8000
            strings.append(chunk[p + 2:p + 2 + n * 2].decode("utf-16-le"))
    return strings


def write_pool(strings):
    offsets, data = [], b""
    for s in strings:
        offsets.append(len(data))
        raw = s.encode("utf-16-le")
        data += struct.pack("<H", len(raw) // 2) + raw + b"\0\0"
    data += b"\0" * (-len(data) % 4)
    start = 28 + 4 * len(strings)
    return struct.pack("<HHIIIIII", POOL, 28, start + len(data), len(strings), 0, 0, start, 0) + struct.pack(f"<{len(offsets)}I", *offsets) + data


def patch(xml):
    chunks, p = [], 8
    while p < len(xml):
        size, = struct.unpack_from("<I", xml, p + 4)
        chunks.append(xml[p:p + size])
        p += size
    strings = read_pool(chunks[0])
    if ACTION in strings:
        return xml

    def index(s):
        if s not in strings:
            strings.append(s)  # Appending keeps all existing indices valid.
        return strings.index(s)

    def start(tag, attrs=()):
        body = struct.pack("<IIIIHHHHHH", 1, NONE, NONE, index(tag), 20, 20, len(attrs), 0, 0, 0)
        for name, value in attrs:
            body += struct.pack("<IIIHBBI", index(ANDROID_NS), index(name), index(value), 8, 0, 3, index(value))
        return struct.pack("<HHI", START, 16, 8 + len(body)) + body

    def end(tag):
        return struct.pack("<HHIIIII", END, 16, 24, 1, NONE, NONE, index(tag))

    assert "name" in strings, "attribute android:name missing"
    new = [start("queries"), start("intent"), start("action", [("name", ACTION)]), end("action"), end("intent"), end("queries")]
    last = max(i for i, c in enumerate(chunks) if struct.unpack_from("<H", c)[0] == END)  # </manifest>
    chunks[last:last] = new
    chunks[0] = write_pool(strings)
    body = b"".join(chunks)
    return xml[:4] + struct.pack("<I", 8 + len(body)) + body


with zipfile.ZipFile(sys.argv[1]) as src, zipfile.ZipFile(sys.argv[2], "w") as dst:
    for item in src.infolist():
        data = src.read(item)
        if item.filename == "AndroidManifest.xml":
            data = patch(data)
        info = zipfile.ZipInfo(item.filename, item.date_time)
        info.compress_type = item.compress_type
        info.external_attr = item.external_attr
        dst.writestr(info, data)
