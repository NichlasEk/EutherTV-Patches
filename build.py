"""Reconstruct the documented 8 MiB images from local files."""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import sys

ROOT = Path(__file__).resolve().parent
HASHES = json.loads((ROOT / "checksums.json").read_text())
SIZE = 8 * 1024 * 1024
WAD_AT = 0x115000
WAD_SIZE = 4196020


def check(data, expected, label):
    actual = hashlib.sha256(data).hexdigest()
    if actual != expected:
        raise ValueError(f"{label}: expected SHA-256 {expected}, got {actual}")


def apply(image, name):
    patch = (ROOT / "patches" / name).read_bytes()
    check(patch, HASHES["patches"][name], name)
    if not patch.startswith(b"PATCH"):
        raise ValueError("Invalid IPS signature")
    pos = 5
    while patch[pos:pos + 3] != b"EOF":
        offset = int.from_bytes(patch[pos:pos + 3], "big")
        length, = struct.unpack_from(">H", patch, pos + 3)
        pos += 5
        if length:
            data = patch[pos:pos + length]
            pos += length
        else:
            length, value = struct.unpack_from(">HB", patch, pos)
            pos += 3
            data = bytes([value]) * length
        if not length or len(data) != length or offset + length > len(image):
            raise ValueError("Invalid IPS record")
        image[offset:offset + length] = data
    if pos + 3 != len(patch):
        raise ValueError("Unexpected IPS trailer")


def lumps(wad):
    kind, count, directory = struct.unpack_from("<4sII", wad)
    if kind != b"IWAD" or not 0 < count <= (len(wad) - directory) // 16:
        raise ValueError("Invalid IWAD directory")
    for i in range(count):
        start, size, name = struct.unpack_from("<II8s", wad, directory + i * 16)
        if start + size > len(wad):
            raise ValueError("Invalid IWAD lump bounds")
        yield name, wad[start:start + size]


def compact(wad):
    # Identical Miniwad lumps share storage. Preserve every directory entry.
    output = bytearray(12)
    directory = bytearray()
    offsets = {}
    for name, data in lumps(wad):
        if data not in offsets:
            offsets[data] = len(output)
            output.extend(data)
        directory.extend(struct.pack("<II8s", offsets[data], len(data), name))
    struct.pack_into("<4sII", output, 0, b"IWAD", len(directory) // 16, len(output))
    return output + directory


def encode(sound):
    fmt, rate, count = struct.unpack_from("<HHI", sound)
    if fmt != 3 or not rate or count != len(sound) - 8:
        raise ValueError("Unexpected DMX sound format")
    mp3 = subprocess.run([
        "ffmpeg", "-v", "error", "-f", "u8", "-ar", str(rate), "-ac", "1",
        "-i", "pipe:0", "-ar", "44100", "-ac", "2", "-c:a", "libmp3lame",
        "-b:a", "192k", "-id3v2_version", "3", "-write_xing", "0", "-f", "mp3", "pipe:1",
    ], input=sound[8:], stdout=subprocess.PIPE, check=True).stdout
    if mp3[:6] != b"ID3\x03\0\0":
        raise ValueError("Expected an ID3v2.3 header")
    shifts = (21, 14, 7, 0)
    tag = sum(x << shift for x, shift in zip(mp3[6:10], shifts))
    pad = -len(mp3) % 2048
    length = bytes((tag + pad) >> s & 127 for s in shifts)
    return mp3[:6] + length + mp3[10:10 + tag] + bytes(pad) + mp3[10 + tag:]


def build(args):
    parents = {"power": "factory4019", "v37": "v36", "v38": "v37", "v27": "factory4020"}
    image = bytearray(args.base.read_bytes())
    check(image, HASHES["images"][parents[args.target]], "base image")
    if args.target in ("v27", "v38"):
        if args.wad is None:
            raise ValueError("Supply the local Doom shareware 1.9 IWAD with --wad")
        wad = args.wad.read_bytes()
        check(wad, HASHES["iwad"], "IWAD")
    if args.target == "v27":
        if args.miniwad is None:
            raise ValueError("Supply the local Miniwad IWAD with --miniwad")
        mini = compact(args.miniwad.read_bytes())
        if len(mini) > WAD_AT:
            raise ValueError("Compacted Miniwad overlaps the shareware slot")
        image[:len(mini)] = mini
        image[WAD_AT:WAD_AT + WAD_SIZE] = wad
    if args.target == "v37":
        image[0x7f0000:0x7f1800] = image[0x5d6408:0x5d7c08]
        apply(image, "36-to-37-code.ips")
    if args.target in ("v37", "power"):
        apply(image, "power.ips")
    if args.target == "v38":
        apply(image, "37-to-38-code.ips")
        sounds = dict(lumps(wad))
        for name, at, size in [(b"DSDOROPN", 0x7f1800, 32768), (b"DSITEMUP", 0x7f9800, 6144)]:
            clip = encode(sounds[name.ljust(8, b"\0")])
            if len(clip) != size:
                raise ValueError(f"Encoded length differs for {name.decode()}")
            image[at:at + size] = clip
    check(image, HASHES["images"][args.target], f"{args.target} output")
    with args.output.open("xb") as out:
        out.write(image)
    print(HASHES["images"][args.target], args.output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target", choices=("power", "v37", "v38", "v27"))
    parser.add_argument("base", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--wad", type=Path)
    parser.add_argument("--miniwad", type=Path)
    try:
        build(parser.parse_args())
    except (ValueError, OSError, struct.error, subprocess.CalledProcessError) as error:
        sys.exit(str(error))
