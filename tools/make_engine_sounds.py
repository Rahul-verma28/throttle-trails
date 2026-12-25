"""Builds the motorcycle engine loops in assets/sfx/engine/ (original, nothing sampled or downloaded).

  python tools/make_engine_sounds.py            # writes <engine>_<band>.ogg and pop_*.ogg

How it works: every combustion event sends a pressure pulse down a modelled exhaust (an open pipe that
reflects the pulse back inverted, plus the muffler's own resonances). Around it: gas-flow hiss that breathes
with each pulse, intake honk, and valve/chain clatter. No two cycles are quite equal, as in a real engine.
Each engine is made at several revs; Sfx crossfades them and bends the pitch in between. All filtering is
circular, so every loop joins up exactly.
"""
import os
import subprocess
from concurrent.futures import ThreadPoolExecutor
import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sfx", "engine")

# strokes: revs per cycle = strokes / 2.  fire: (crank angle, strength).  pipe: metres.
# res: muffler/airbox resonances (Hz, decay s, gain).
ENGINES = {
    # 450-class four-stroke single: the classic dirt-bike thump turning into a bark
    "single": dict(strokes=4, fire=[(0, 1.0)], bands=[1700, 2600, 3900, 5700, 8000], pipe=1.05, width=0.30e-3,
                   res=[(118, .030, .8), (265, .016, .9), (610, .008, .75), (1350, .004, .5), (2700, .002, .28)],
                   hiss=.30, clatter=.16, drive=2.6, jitter=.10),
    # 45-degree V-twin: uneven potato-potato beat
    "vtwin": dict(strokes=4, fire=[(0, 1.0), (315, .86)], bands=[1000, 1500, 2300, 3400, 4900], pipe=1.35, width=0.42e-3,
                  res=[(88, .045, 1.0), (190, .024, .95), (430, .011, .7), (980, .005, .42), (2000, .0025, .2)],
                  hiss=.22, clatter=.20, drive=2.4, jitter=.13),
    # small two-stroke: fires every turn, ringing expansion chamber
    "twostroke": dict(strokes=2, fire=[(0, 1.0)], bands=[1900, 3000, 4600, 6600, 9200], pipe=.62, width=.20e-3,
                      res=[(240, .018, .7), (560, .013, 1.0), (1180, .008, .8), (2300, .004, .5), (3900, .002, .25)],
                      hiss=.26, clatter=.12, drive=2.3, jitter=.12),
    # inline four race bike: smooth scream
    "four": dict(strokes=4, fire=[(0, 1.0), (180, .95), (360, .98), (540, .93)], bands=[2200, 3500, 5400, 8200, 12000],
                 pipe=.80, width=.18e-3,
                 res=[(150, .022, .6), (390, .014, .9), (820, .009, .9), (1700, .005, .65), (3300, .0025, .35)],
                 hiss=.24, clatter=.10, drive=2.2, jitter=.05),
}


def circ(x, h):
    """Circular convolution, so the loop has no seam."""
    n = len(x)
    k = np.zeros(n)
    for i in range(0, len(h), n):
        k[:len(h[i:i + n])] += h[i:i + n]
    return np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(k), n)


def band(x, lo, hi, order=2):
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = 1 / np.sqrt(1 + (np.maximum(f, 1e-3) / hi) ** (2 * order))
    g = g * (1 / np.sqrt(1 + (lo / np.maximum(f, 1e-3)) ** (2 * order)))
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))


def pulse(width):
    t = np.arange(int(SR * width * 9)) / SR
    p = (t / width) * np.exp(1 - t / width)                      # blow-down
    q = (t / (width * 2.6)) * np.exp(1 - t / (width * 2.6))      # the suction behind it
    return p - 0.40 * q


def exhaust(e):
    """Impulse response: pipe reflections (inverted, duller each trip) + muffler modes."""
    n = int(SR * .12)
    h = np.zeros(n)
    h[0] = 1.0
    d = 2 * e["pipe"] / 520.0        # speed of sound in hot exhaust gas
    amp = 1.0
    for k in range(1, 9):
        amp *= -.58
        i = int(k * d * SR)
        w = 1 + 2 * k
        if i + w < n:
            h[i:i + w] += amp * np.hanning(w + 2)[1:-1] / (np.hanning(w + 2).sum())
    t = np.arange(n) / SR
    for f, dec, g in e["res"]:
        h += g * 5.0 / (dec * SR) * np.sin(2 * np.pi * f * t) * np.exp(-t / dec)   # same loudness however long it rings
    return h


def radiate(x):
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = 1j * f / np.sqrt(f ** 2 + 1500.0 ** 2)
    y = np.fft.irfft(np.fft.rfft(x) * g, len(x))
    return y / (np.abs(y).max() + 1e-9)


def add_at(x, pos, amp):
    i = int(np.floor(pos))
    fr = pos - i
    x[i % len(x)] += amp * (1 - fr)
    x[(i + 1) % len(x)] += amp * fr


def loop(e, rpm, rng):
    T = (60.0 * e["strokes"] / 2) / rpm
    cycles = max(8, int(round(1.9 / T)))
    n = int(round(cycles * T * SR))
    per = n / cycles
    full = 360.0 * e["strokes"] / 2
    imp, env_src, ticks, intake = np.zeros(n), np.zeros(n), np.zeros(n), np.zeros(n)
    top = rpm / e["bands"][-1]
    jit = e["jitter"] * (1.25 - .7 * top)                        # idles lumpily, evens out with revs
    for c in range(cycles):
        for ang, s in e["fire"]:
            pos = (c + ang / full) * per + rng.normal(0, .010 * per * jit * 3)
            a = s * (1 + rng.normal(0, jit))
            add_at(imp, pos, a)
            add_at(env_src, pos, abs(a))
            add_at(intake, pos + .47 * per / len(e["fire"]), a * .5)
            for k in range(2):
                add_at(ticks, pos + (.2 + .33 * k) * per / len(e["fire"]) + rng.normal(0, 4), rng.uniform(.5, 1))
    ex = circ(circ(imp, pulse(e["width"])), exhaust(e))
    # what you hear outside is the change in flow at the pipe's mouth, not the flow itself
    ex = ex / np.abs(ex).max() * .30 + radiate(ex) * .70
    ex /= np.abs(ex).max() + 1e-9
    # gas flow: noise that swells with every pulse
    t = np.arange(int(SR * .02)) / SR
    env = circ(env_src, np.exp(-t / (.0022 + .10 * T * .1)))
    env /= env.max() + 1e-9
    flow = band(rng.normal(0, 1, n), 500, 5200) * (.25 + env)
    flow /= np.abs(flow).max() + 1e-9
    ti = np.arange(int(SR * .05)) / SR
    honk = circ(intake, np.sin(2 * np.pi * (170 + 170 * top) * ti) * np.exp(-ti / .009))
    honk /= np.abs(honk).max() + 1e-9
    tk = np.arange(int(SR * .004)) / SR
    clat = circ(ticks, np.sin(2 * np.pi * 3300 * tk) * np.exp(-tk / .0007) + .7 * np.sin(2 * np.pi * 5100 * tk) * np.exp(-tk / .0005))
    clat /= np.abs(clat).max() + 1e-9
    x = ex + e["hiss"] * (.6 + .7 * top) * flow + .30 * honk + e["clatter"] * (1.15 - .75 * top) * clat
    x = np.tanh(e["drive"] * x) - .12 * np.tanh(e["drive"] * x) ** 2     # hard exhaust edge, slightly lopsided
    x = band(x, 90, 7000 + 3000 * top)
    # small speakers can't play the bottom octave: lean on the body of the sound instead
    f = np.fft.rfftfreq(n, 1 / SR)
    tilt = 1 + 1.7 * np.exp(-((np.log2(np.maximum(f, 1) / 800)) ** 2) / 1.8)
    x = np.fft.irfft(np.fft.rfft(x) * tilt, n)
    return x


def electric(freq, rng):
    """Motor whine: slot harmonics, gear mesh, a little inverter buzz."""
    n = int(SR * 2.0)
    t = np.arange(n) / SR
    f = round(freq * 2) / 2
    wob = .004 * np.sin(2 * np.pi * 3 * t)
    x = np.zeros(n)
    for m, a in ((1, .55), (2, .32), (3, .16), (6, .20), (6.5, .07), (12, .05)):
        ff = round(f * m * 2) / 2
        x += a * np.sin(2 * np.pi * ff * t + m * wob * 12)
    x *= 1 + .08 * np.sin(2 * np.pi * 14 * t)
    x += .10 * band(rng.normal(0, 1, n), 700, 4500)
    return band(np.tanh(1.3 * x), 80, 9000)


def save(name, x, rms=.17):
    x = x - x.mean()
    x = x * rms / (np.sqrt((x ** 2).mean()) + 1e-9)
    pk = np.abs(x).max()
    if pk > .97:
        x = np.tanh(x / pk * 1.6) / np.tanh(1.6) * .97
        x *= min(1.0, rms / np.sqrt((x ** 2).mean()))     # peaky idles must not end up louder than the rest
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    p = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "5", "-map_metadata", "-1", p], input=pcm, check=True)
    return p


def _job(a):
    kind, name, b, val = a
    rng = np.random.default_rng([12, b] + [ord(c) for c in name])    # same file every time it's built
    if kind == "loop":
        save("%s_%d" % (name, b), loop(ENGINES[name], val, rng))
    else:
        save("%s_%d" % (name, b), electric(val, rng), .11)


def main():
    os.makedirs(OUT, exist_ok=True)
    jobs = [("loop", n, b, r) for n, e in ENGINES.items() for b, r in enumerate(e["bands"])]
    jobs += [("electric", "electric", b, f) for b, f in enumerate((130, 210, 330, 510, 780))]
    with ThreadPoolExecutor(6) as ex:
        list(ex.map(_job, jobs))
    rng = np.random.default_rng(5)
    # overrun pops: fuel lighting up in the pipe when the throttle shuts
    h = exhaust(ENGINES["single"])
    for k in range(3):
        n = int(SR * .28)
        x = np.zeros(n)
        for q in range(1 + k):
            add_at(x, 40 + q * SR * rng.uniform(.035, .06), 1.0 - .25 * q)
        x = np.convolve(np.convolve(x, pulse(.0004 + .0001 * k)), h)[:n]
        x = radiate(x)
        t = np.arange(n) / SR
        x = x / np.abs(x).max() + .35 * band(rng.normal(0, 1, n), 400, 5000) * np.exp(-t / .03) * .3
        x = np.tanh(2.6 * x) * np.exp(-t / .07)
        save("pop_%d" % k, x, .13)


if __name__ == "__main__":
    main()
