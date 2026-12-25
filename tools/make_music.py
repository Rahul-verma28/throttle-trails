"""Compose original chiptune loops for Throttle Trails (menu + 6 worlds).

Everything here is generated from code (no samples), so the music is original
and free to ship. Output: assets/music/<track>.ogg (needs ffmpeg on PATH).
Run:  python tools/make_music.py
"""
import os, subprocess, tempfile, wave
import numpy as np

SR = 32000
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "music")

def midi_hz(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)

def osc(kind, f, n, duty=0.5):
    t = np.arange(n) / SR
    ph = (f * t) % 1.0
    if kind == "sq":
        return np.where(ph < duty, 1.0, -1.0)
    if kind == "tri":
        return 4.0 * np.abs(ph - 0.5) - 1.0
    if kind == "saw":
        return 2.0 * ph - 1.0
    return np.sin(2 * np.pi * ph)

def env(n, a=0.005, d=0.08, s=0.6, r=0.05):
    e = np.ones(n) * s
    na, nd, nr = int(a * SR), int(d * SR), int(r * SR)
    na = min(na, n); e[:na] = np.linspace(0, 1, na)
    nd2 = min(nd, max(n - na, 0)); e[na:na + nd2] = np.linspace(1, s, nd2)
    nr = min(nr, n); e[n - nr:] *= np.linspace(1, 0, nr)
    return e

def note(buf, start, dur, m, kind, vol, duty=0.5, vib=0.0, adsr=(0.005, 0.08, 0.6, 0.05)):
    n = int(dur * SR)
    i0 = int(start * SR)
    if i0 >= len(buf):
        return
    n = min(n, len(buf) - i0)
    f = midi_hz(m)
    if vib:
        t = np.arange(n) / SR
        f = f * (1 + vib * np.sin(2 * np.pi * 5.5 * t) * np.clip(t * 3, 0, 1))
        ph = np.cumsum(f / SR) % 1.0
        if kind == "sq":
            w = np.where(ph < duty, 1.0, -1.0)
        else:
            w = 4.0 * np.abs(ph - 0.5) - 1.0
    else:
        w = osc(kind, f, n, duty)
    buf[i0:i0 + n] += w * env(n, *adsr) * vol

def drum(buf, start, kind, vol, rng):
    i0 = int(start * SR)
    if kind == "k":
        n = int(0.16 * SR); t = np.arange(n) / SR
        f = 150 * np.exp(-t * 28) + 45
        w = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 18)
    elif kind == "s":
        n = int(0.14 * SR); t = np.arange(n) / SR
        w = (rng.uniform(-1, 1, n) * 0.8 + np.sin(2 * np.pi * 190 * t) * 0.4) * np.exp(-t * 22)
    else:  # hat
        n = int(0.04 * SR); t = np.arange(n) / SR
        w = rng.uniform(-1, 1, n) * np.exp(-t * 90)
        w = np.diff(np.concatenate([[0], w]))  # brighter
    n = min(len(w), len(buf) - i0)
    if n > 0:
        buf[i0:i0 + n] += w[:n] * vol

SCALES = {"major": [0, 2, 4, 5, 7, 9, 11], "minor": [0, 2, 3, 5, 7, 8, 10],
          "dorian": [0, 2, 3, 5, 7, 9, 10], "mixo": [0, 2, 4, 5, 7, 9, 10],
          "pent": [0, 2, 4, 7, 9], "harm": [0, 2, 3, 5, 7, 8, 11]}

def compose(name, key, scale, prog, bpm, seed, lead="sq", duty=0.25, swing=0.0,
            drums="rock", bass_style="octave", arp=True, lead_vol=0.16, bars=16):
    rng = np.random.default_rng(seed)
    beat = 60.0 / bpm
    bar = beat * 4
    length = bar * bars
    L = np.zeros(int(length * SR) + SR)
    sc = SCALES[scale]

    def deg(d, octv=0):
        o, i = divmod(d, len(sc))
        return key + 12 * (o + octv) + sc[i]

    # motif: 2-bar phrase of (step, length-in-8ths), repeated with variation
    motif = []
    pos = 0
    while pos < 16:
        ln = int(rng.choice([1, 1, 2, 2, 3, 4]))
        ln = min(ln, 16 - pos)
        motif.append((pos, ln, int(rng.integers(-2, 6))))
        pos += ln
    for b in range(bars):
        chord = prog[b % len(prog)]
        t0 = b * bar
        # bass
        root = deg(chord, -2)
        for e in range(8):
            st = t0 + e * beat / 2
            if bass_style == "octave":
                m = root + (12 if e % 2 else 0)
            elif bass_style == "walk":
                m = deg(chord + [0, 2, 4, 2][e % 4], -2)
            else:  # pulse
                m = root
            note(L, st, beat * 0.45, m, "tri", 0.30)
        # arpeggio pad
        if arp:
            for e in range(16):
                st = t0 + e * beat / 4
                m = deg(chord + [0, 2, 4, 7][e % 4], 0)
                note(L, st, beat * 0.22, m, "sq", 0.045, duty=0.125, adsr=(0.002, 0.05, 0.3, 0.02))
        # lead (silent first 2 bars of every 8 to breathe; varies every other phrase)
        if b % 8 >= 2 or b >= 8:
            half = b % 2
            for (p8, ln, step) in motif:
                if p8 // 8 != half:
                    continue
                st = t0 + (p8 % 8) * beat / 2
                if swing and (p8 % 2):
                    st += swing * beat / 2
                d = chord + step + (1 if (b // 4) % 2 and step % 3 == 0 else 0)
                note(L, st, ln * beat / 2 * 0.92, deg(d, 1), lead, lead_vol, duty=duty, vib=0.006)
        # drums
        for e in range(8):
            st = t0 + e * beat / 2
            if drums == "rock":
                if e in (0, 4) or (e == 5 and b % 2): drum(L, st, "k", 0.55, rng)
                if e in (2, 6): drum(L, st, "s", 0.32, rng)
                drum(L, st, "h", 0.10, rng)
            elif drums == "half":
                if e == 0: drum(L, st, "k", 0.5, rng)
                if e == 4: drum(L, st, "s", 0.28, rng)
                if e % 2 == 0: drum(L, st, "h", 0.08, rng)
            elif drums == "four":
                if e % 2 == 0: drum(L, st, "k", 0.55, rng)
                if e % 2 == 1: drum(L, st, "h", 0.14, rng)
                if e in (2, 6): drum(L, st, "s", 0.22, rng)
            elif drums == "spooky":
                if e in (0, 3): drum(L, st, "k", 0.45, rng)
                if e == 4: drum(L, st, "s", 0.25, rng)
    L = L[:int(length * SR)]
    # gentle low-pass + soft clip
    k = np.ones(3) / 3.0
    L = np.convolve(L, k, mode="same")
    L = np.tanh(L * 1.4) * 0.72
    pcm = (L * 32767).astype(np.int16)
    os.makedirs(OUT, exist_ok=True)
    with tempfile.TemporaryDirectory() as td:
        wp = os.path.join(td, name + ".wav")
        with wave.open(wp, "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        op = os.path.join(OUT, name + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wp, "-c:a", "libvorbis", "-q:a", "3", op], check=True)
    print(name, "%.1fs" % length)

compose("menu", 60, "major", [0, 4, 5, 3], 116, 11, drums="half", bass_style="walk", lead="tri", lead_vol=0.2)
compose("w1", 62, "mixo", [0, 6, 3, 0], 140, 21, drums="rock", bass_style="octave")
compose("w2", 65, "major", [0, 3, 4, 3], 128, 32, drums="four", bass_style="walk", lead="tri", swing=0.3, lead_vol=0.2)
compose("w3", 64, "dorian", [0, 5, 3, 4], 132, 43, drums="rock", bass_style="pulse", duty=0.5)
compose("w4", 57, "harm", [0, 5, 3, 4], 118, 54, drums="spooky", bass_style="octave", lead="tri", lead_vol=0.2)
compose("w5", 61, "minor", [0, 5, 2, 6], 150, 65, drums="four", bass_style="octave", duty=0.125)
compose("w6", 60, "pent", [0, 3, 1, 4], 108, 76, drums="half", bass_style="pulse", lead="tri", arp=True, lead_vol=0.2)
