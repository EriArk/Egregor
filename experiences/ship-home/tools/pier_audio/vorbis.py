# SPDX-License-Identifier: GPL-3.0-or-later
"""Local libsndfile binding for short stereo effects. No audio devices or subprocesses."""
import ctypes as c
from os import fsencode
from pathlib import Path
from tempfile import TemporaryFile
from zlib import crc32

RATE = 32000
OGG_VORBIS = 0x200060
ROOT = Path(__file__).resolve().parents[2] / "assets/pier_audio"
LICENSE = b"GPL-3.0-or-later"


class Info(c.Structure):
    _fields_ = [("frames", c.c_int64), ("rate", c.c_int), ("channels", c.c_int),
                ("format", c.c_int), ("sections", c.c_int), ("seekable", c.c_int)]


sf = c.CDLL("libsndfile.so.1")
handle = c.c_void_p
sf.sf_open.argtypes = [c.c_char_p, c.c_int, c.POINTER(Info)]
sf.sf_open_fd.argtypes = [c.c_int, c.c_int, c.POINTER(Info), c.c_int]
sf.sf_open.restype = sf.sf_open_fd.restype = handle
sf.sf_close.argtypes = [handle]
sf.sf_command.argtypes = [handle, c.c_int, c.c_void_p, c.c_int]
sf.sf_set_string.argtypes = [handle, c.c_int, c.c_char_p]
sf.sf_readf_float.argtypes = sf.sf_writef_float.argtypes = [handle, c.POINTER(c.c_float), c.c_int64]
sf.sf_readf_float.restype = sf.sf_writef_float.restype = c.c_int64


def read(path):
    info = Info()
    f = sf.sf_open(fsencode(path), 0x10, c.byref(info))
    if not f:
        raise OSError(f"Cannot open {path}")
    try:
        if (info.format, info.rate, info.channels, info.sections) != (OGG_VORBIS, RATE, 2, 1) \
                or not 0 < info.frames <= RATE * 2:
            raise ValueError(f"Unexpected stream layout in {path}")
        x = (c.c_float * (2 * info.frames))()
        if sf.sf_readf_float(f, x, info.frames) != info.frames:
            raise OSError(f"Short read in {path}")
        return x[::2], x[1::2]
    finally:
        sf.sf_close(f)


def stable_pages(data, name):
    """Strip libsndfile's random stream serial, then recompute each Ogg page CRC."""
    # libsndfile offers COMMENT but no Vorbis LICENSE tag. Both have seven
    # letters, so changing just the field name leaves packet lacing intact.
    tag = data.index(b"COMMENT=" + LICENSE)
    data[tag:tag+7] = b"LICENSE"
    serial = crc32(("Pier / " + name).encode()).to_bytes(4, "little")
    pos = 0
    while pos < len(data):
        if data[pos:pos+4] != b"OggS":
            raise ValueError("Bad Ogg capture pattern")
        body = pos + 27 + data[pos+26]
        end = body + sum(data[pos+27:body])
        data[pos+14:pos+18] = serial
        data[pos+22:pos+26] = bytes(4)
        checksum = 0
        for byte in data[pos:end]:
            checksum ^= byte << 24
            for _ in range(8):
                checksum = ((checksum << 1) ^ (0x04c11db7 if checksum >> 31 else 0)) & 0xffffffff
        data[pos+22:pos+26] = checksum.to_bytes(4, "little")
        pos = end
    return bytes(data)


def encode(name, left, right):
    info = Info(0, RATE, 2, OGG_VORBIS)
    x = (c.c_float * (len(left) * 2))()
    x[::2], x[1::2] = left, right
    with TemporaryFile(dir=Path(__file__).resolve().parent) as file:
        f = sf.sf_open_fd(file.fileno(), 0x20, c.byref(info), 0)
        if not f:
            raise OSError("Cannot create Vorbis stream")
        try:
            quality = c.c_double(.52)
            if not sf.sf_command(f, 0x1300, c.byref(quality), c.sizeof(quality)):
                raise ValueError("Vorbis VBR quality unavailable")
            for tag, text in [(1, b"Egregore / " + name.encode()), (5, LICENSE)]:
                if sf.sf_set_string(f, tag, text):
                    raise ValueError(f"Cannot write Vorbis tag {tag}")
            if sf.sf_writef_float(f, x, len(left)) != len(left):
                raise OSError("Short audio write")
        finally:
            if sf.sf_close(f):
                raise OSError("Cannot finish Vorbis stream")
        file.seek(0)
        return stable_pages(bytearray(file.read()), name)
