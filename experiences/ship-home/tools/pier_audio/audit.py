#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Measure the decoded one-shots against the actual Wayfarer freight sample."""
import ctypes as c
from math import ceil, fsum, isfinite, log10, sqrt

from materials import rms, strongest
from render import TAKES
from vorbis import LICENSE, RATE, ROOT, read

# Single-threaded FFTW, estimate plans only. Zero-pad the DFT for 4x peak estimation.
fft = c.CDLL("libfftw3.so.3")
for plan in (fft.fftw_plan_dft_r2c_1d, fft.fftw_plan_dft_c2r_1d):
    plan.argtypes = [c.c_int, c.c_void_p, c.c_void_p, c.c_uint]
    plan.restype = c.c_void_p
for op in (fft.fftw_execute, fft.fftw_destroy_plan):
    op.argtypes = [c.c_void_p]
    op.restype = None


def transform(plan, n, src, dst):
    work = plan(n, src, dst, 64)  # FFTW_ESTIMATE
    if not work:
        raise RuntimeError("No FFTW plan")
    fft.fftw_execute(work)
    fft.fftw_destroy_plan(work)


def analyse(x):
    n = len(x)
    pcm = (c.c_double * (4*n))()
    pcm[:n] = x
    bins = (c.c_double * (4*n+2))()
    transform(fft.fftw_plan_dft_r2c_1d,n,pcm,bins)
    power = [bins[i]**2 + bins[i+1]**2 for i in range(0,n+1,2)]
    power[0] *= .5
    if n % 2 == 0:
        power[-1] *= .5
        bins[n] *= .5  # Split original Nyquist between the positive and negative bins.
    transform(fft.fftw_plan_dft_c2r_1d,4*n,bins,pcm)
    if max(abs(p/n-v) for p,v in zip(pcm[::4],x)) > 1.e-7:
        raise ValueError("Interpolation did not reproduce decoded PCM")
    return power, max(map(abs,pcm))/n


def db(x):
    return 20*log10(max(x,1.e-9))


def a_power(hz):
    # A weighting of spectral power, normalised at 1 kHz. Relative comparison
    # only, without an SPL calibration or a model of the player's speakers.
    f2 = hz*hz
    a = 12194**2*f2*f2 / ((f2+20.6**2) * sqrt((f2+107.7**2)*(f2+737.9**2)) * (f2+12194**2))
    return 10**.2*a*a


def measure(path):
    left, right = read(path)
    n = len(left)
    if not all(isfinite(v) for ch in (left,right) for v in ch):
        raise ValueError(path)
    a, top_l = analyse(left)
    b, top_r = analyse(right)
    spectrum = [x+y for x,y in zip(a,b)]
    power = [(x*x+y*y)*.5 for x,y in zip(left,right)]
    level = sqrt(fsum(power)/n)
    if abs(fsum(spectrum)/n**2 - level**2) > 1.e-9:
        raise ValueError("Unexpected spectral energy")
    weighted = sqrt(fsum(p*a_power(i*RATE/n) for i,p in enumerate(spectrum)))/n

    def band(lo, hi=RATE):
        return 100*fsum(spectrum[ceil(lo*n/RATE):ceil(hi*n/RATE)])/fsum(spectrum)
    def peak(start, end):
        return db(max(abs(v) for ch in (left,right) for v in ch[start:end]))
    onset = next(i for i,(x,y) in enumerate(zip(left,right)) if max(abs(x),abs(y)) > .005)
    return dict(size=path.stat().st_size, seconds=n/RATE, rms=db(level), a_rms=db(weighted), peak=peak(0,n),
                peak4=db(max(top_l,top_r)), ms10=db(strongest(power,320)),
                ms150=db(strongest(power,4800)), sub=band(0,55), low=band(55,170),
                mid=band(170,6900), high=band(6000), treble=band(4000),
                onset=1000*onset/RATE, start=peak(0,64), end=peak(n-256,n),
                mono=db(rms([(x+y)*.5 for x,y in zip(left,right)])/level),
                lr=db(rms(left)/rms(right)), dc=max(abs(fsum(ch)/n) for ch in (left,right)))


def audit():
    reference = ROOT.parent / "audio/effects/freight.ogg"
    ref = measure(reference)
    print("Seconds, dBFS (sample and 4x, sliding 10/150 ms), band energy %, onset ms, edges dBFS, fold/balance dB")
    print("take", *ref)
    def show(name, row):
        print(name, *(f"{v:.5f}" if isinstance(v,float) else v for v in row.values()))
    show("freight",ref)
    if {p.stem for p in ROOT.glob("*.ogg")} != set(TAKES):
        raise ValueError("Incorrect set of files")
    size = 0
    for key, (_,length,*_) in TAKES.items():
        path = ROOT/(key+".ogg")
        m = measure(path)
        show(key,m)
        size += m["size"]
        data = path.read_bytes()
        if b"LICENSE="+LICENSE not in data or b"TITLE=Egregore / "+key.encode() not in data \
                or m["seconds"] != length:
            raise ValueError(f"{key}: metadata or duration")
        if not all(m[k] < ref[k] for k in ("peak","peak4","rms","ms10","ms150","a_rms")):
            raise ValueError(f"{key}: louder than freight")
        if not (-32 < m["rms"] < -24 and m["peak4"] < -9 and m["dc"] < .0002
                and m["a_rms"] <= ref["a_rms"]-1
                and m["start"] < -60 and m["end"] < -74 and 4 < m["onset"] < 32
                and m["mono"] > -1 and abs(m["lr"]) < 1.2
                and m["sub"] < 2 and m["mid"] > 39 and m["high"] < 4):
            raise ValueError(f"{key}: outside the mix limits")
    if size > 64*1024:
        raise ValueError("Bank exceeds 64 KiB")
    print(f"PASS · {size:,} source bytes")


if __name__ == "__main__":
    audit()
