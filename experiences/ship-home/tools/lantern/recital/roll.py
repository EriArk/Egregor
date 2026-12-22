#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Last Window · original piano roll for the Lantern waiting room.

Render with the Upright Piano from Versilian Studios' VSCO 2 CE (CC0).
Recordings by Simon Dalzell / Ivy Audio. No sampler runs on the device.
"""
from array import array
from functools import lru_cache
import json
from math import ceil, sqrt
from pathlib import Path
import random
import subprocess
import sys

RATE = 44100
# 6/8. Left hand in quavers, right-hand groups are a quaver unless lengthened.
# + plays voices together. * is one breath, a comma rolls a chord low to high.
BARS = [
    ("Db2 Ab2 F3 Ab3 Eb4 Ab3", "*:3 F4:2 Ab4", .56),
    ("Gb2 Db3 Bb3 Db4 Ab3 Db4", "Db5:3 C5:2 Ab4", .61),
    ("Bb2 F3 Db4 Ab3 F3 C4", "F4+Bb4:2 Ab4 Eb4+F4:2 Db4", .62),
    ("Ab2 Eb3 C4 Eb4 Bb3 Eb4", "C4+Eb4:3 *:1 Eb4 F4", .48),
    ("Gb2 Db3 Ab3 Bb3 Db4 Ab3", "Gb4+Bb4:2 Ab4 Bb4:2 Db5", .69),
    ("F2 C3 F3 Ab3 Eb4 Ab3", "Ab4+C5:3 Ab4:2 F4", .57),
    ("Eb2 Bb2 Gb3 Bb3 F4 Gb3", "Gb4+Bb4:3 Eb5:2 Db5", .68),
    ("Ab2 Eb3 Gb3 Eb4 C4 *", "Gb4+C5:2 Bb4 Ab4:3", .55),
    ("Bb2 F3 Db4 Ab3 C4 Db4", "F4+Db5:3 F5:2 Eb5", .74),
    ("F2 C3 Ab3 Eb4 C4 Ab3", "Ab4+C5:2 Ab4 Eb5:2 C5", .66),
    ("Gb2 Db3 Bb3 Ab3 Db4 Gb4", "Db5:2 Eb5 F5:2 Ab5", .80),
    ("Ab2 Eb3 C4 Gb4 Eb4 Bb3", "Gb5:2 F5 Eb5:1.5 C5:.5 Bb4", .80),
    ("Gb2 Db3 Gb3 Bb3 F4 Db4", "F4+Bb4:3 Db5:2 Bb4", .65),
    ("Eb2 Bb2 Gb3 Db4 Bb3 F3", "Gb4+Eb5:3 Db5 C5 Bb4", .66),
    ("Ab2 Eb3 Ab3 Db4 Gb4 Eb4", "Db5:2 Ab4 Gb4+Bb4:2 C5", .60),
    ("Db2 Ab2 F3 Ab3 Eb4 *", "F4,Ab4,Db5:4 *:2", .51),
    ("Db3 F3 Ab3 C4 Db4 F4", "* Ab4 Db5 Ab4+C5:2 F4", .52),
    ("Gb2 Db3 Bb3 Db4 Ab3 Db4", "Db5:3 C5:2 Ab4", .56),
    ("Bb2 F3 Db4 Ab3 F3 C4", "F4+Bb4:2 Ab4 F4:2 Db4", .59),
    ("Ab2 Eb3 C4 Eb4 Ab3 C4", "C4+Eb4:2 F4 Ab4:2 C5", .56),
    ("Gb2 Db3 Gb3 Bb3 Db4 Ab3", "Gb4+Db5:3 F5:2 Eb5", .65),
    ("Ab2 Eb3 Gb3 C4 Eb4 *", "Gb4+C5:2 Bb4 Ab4:2 Eb4", .54),
    ("Db2 Ab2 F3 Eb4 Ab3 C4", "F4+Ab4:3 Eb5:2 C5", .49),
    ("Db2 Ab2 F3 Ab3 Db4 *", "F4,Ab4,Db5:4 Ab5:2", .41),
]


def midi(key):
    return 12*(int(key[-1])+1)+"C D EF G A B".index(key[0])-int("b" in key)


def score():
    out = []
    start = .137
    hand = random.Random(2057)
    for bar, (bass, melody, pressure) in enumerate(BARS):
        pace = (1.11 if bar in (7,15) else 1.) * (1.19 if bar==22 else 1.43 if bar==23 else 1.)
        pulse = .341*pace*(1.02 if bar%4==3 else .99)
        length = pulse*6.
        for side,line in enumerate([bass,melody]):
            t=0.
            for group in line.split():
                keys, _, beats = group.partition(":")
                beats = float(beats or 1.)
                strong = t in [0,3]
                for j,pitch in enumerate(keys.replace(",", "+").split("+")):
                    if pitch=="*":
                        continue
                    accent=1.03 if strong else .86
                    vol=pressure*accent*(1.11 if side else .69 if t==0 else .52)
                    if "," in keys: vol *= .85
                    if "+" in keys and not j: vol *= .72
                    onset=t*pulse+hand.uniform(-.013,.013)+(.019 if side else 0.)
                    onset+=j*(.034 if "," in keys else .004)
                    if bar==23 and pitch=="Ab5":
                        onset+=.257
                    down=pulse*beats*(.88 if side else .74)
                    release=max(down,length-onset-.057)
                    if bar==23:
                        release+=2.91
                    out.append([midi(pitch),start+onset,down,release,vol*hand.uniform(.95,1.05)])
                t+=beats
            assert t==6, line
        start+=length
    return sorted(out,key=lambda k:k[1]), start+4.8


def record(source, output):
    notes, seconds=score()
    result=array("f",[0.])*ceil(RATE*seconds)

    @lru_cache(None)
    def sample(pitch, velocity):
        # The community mapping table uses 21 + 2 * index, with even
        # indices recorded, and the pianist's soft and medium touches.
        index=2*round((pitch-21)/4)
        wav=source/f"Player_dyn{velocity}_rr1_{index:03}.wav"
        freq=round(RATE*2**((pitch-21-2*index)/12))
        frame=subprocess.check_output([
            "ffmpeg","-loglevel","error","-nostdin","-i",str(wav),
            "-af",f"asetrate={freq},aresample={RATE}","-t","7.2","-ac","1",
            "-f","f32le","-"])
        bank=array("f",frame)
        rms=sqrt(sum(x*x for x in bank[:RATE//4])/(RATE//4))
        return bank,.104/max(.0002,rms)

    struck=[]
    for key,at,hold,release,level in notes:
        samples,gain=sample(key, 1 if level<.465 else 2)
        gain*=level
        offset=int(RATE*at)
        end=int(RATE*release)
        ring=.304 if key>=50 else .547
        stop=min(len(samples),end+int(RATE*ring),len(result)-offset)
        for i in range(stop):
            tail=1. if i<end else (1.-(i-end)/(stop-end))**3
            result[offset+i]+=samples[i]*gain*tail
        struck.append([round(at,4),key,round(hold,4)])
    output.mkdir(parents=True,exist_ok=True)
    args=["ffmpeg","-loglevel","error","-y","-f","f32le","-ac","1","-ar",str(RATE),"-i","-",
          "-af","highpass=f=39,lowpass=f=12300,aecho=0.78:0.86:27|41|83|132|183:0.14|0.098|0.076|0.044|0.015,"
                "loudnorm=I=-18.3:TP=-2:LRA=10", "-ar",str(RATE),
          "-c:a","libvorbis","-q:a","5","-fflags","+bitexact","-flags:a","+bitexact",
          str(output/"last_window.ogg")]
    subprocess.run(args,input=result.tobytes(),check=True)
    (output/"roll.json").write_text(json.dumps(struck,separators=(",",":"))+"\n",encoding="ascii")
    print(f"{len(notes)} notes, {seconds:.1f} s, {min(n[0] for n in notes)}–{max(n[0] for n in notes)}")


if __name__=="__main__":
    record(Path(sys.argv[1]),Path(sys.argv[2]))
