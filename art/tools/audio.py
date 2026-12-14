"""Rebuild original Bearicado Island audio with Python, NumPy and SciPy."""

import math
import random
import struct
import wave
from pathlib import Path

RATE = 24_000
DESTINATION = Path(__file__).resolve().parents[2] / "game" / "assets" / "audio"


def noise(duration, seed, smoothing):
    generator = random.Random(seed)
    state = 0.0
    for _ in range(round(duration * RATE)):
        state += (generator.uniform(-1, 1) - state) * smoothing
        yield state


def aurora():
    samples = []
    for i in range(round(RATE * 0.65)):
        t = i / RATE
        breath = min(1, t * 14) * math.exp(-t * 6)
        chord = sum(math.sin(math.tau * f * t) for f in (329.6, 493.9, 659.2))
        samples.append(breath * chord * 0.17)
    return samples


def ferry_horn():
    clip = []
    phase = 0.0
    for i, air in enumerate(noise(2.65, 982, 0.13)):
        t = i / RATE
        envelope = min(1.0, t * 4.2) * min(1.0, max(0, (2.28 - t) * 2.1))
        phase += math.tau * (111 - 6 * math.exp(-8 * t) + math.sin(3.3 * t) * 0.32) / RATE
        reed = math.sin(phase) + 0.46 * math.sin(phase * 2) + 0.21 * math.sin(phase * 3)
        interval = 0.47 * math.sin(phase * 1.491) + 0.18 * math.sin(phase * 2.982)
        clip.append(envelope * (0.34 * (reed + interval) + 0.09 * air))
    delay = round(RATE * 0.29)
    return [s + (clip[i - delay] * 0.18 if i >= delay else 0) for i, s in enumerate(clip)]


def radio_key():
    return [air * 0.43 * math.exp(-i / RATE * 20) for i, air in enumerate(noise(0.17, 408, 0.81))]


def lens_latch():
    sounds = []
    for i, grit in enumerate(noise(0.49, 360, 0.47)):
        t = i / RATE
        click = math.exp(-t * 73) + (math.exp(-(t - 0.14) * 99) if t > 0.14 else 0)
        glass = 0.12 * math.sin(math.tau * 1092 * t) * math.exp(-t * 9)
        sounds.append(grit * click * 0.8 + glass)
    return sounds


def line_ashore():
    sounds = []
    for i, friction in enumerate(noise(0.9, 41, 0.19)):
        t = i / RATE
        creak = (0.5 + 0.5 * math.sin(91 * t + 68 * t * t)) ** 5
        sounds.append((friction * (0.44 + creak) + 0.18 * math.sin(475 * t) * creak)
                      * min(1, t * 23) * max(0.0, 1 - t / 0.9))
    return sounds


def skiff():
    samples = []
    for i, hiss in enumerate(noise(2.0, 84, 0.15)):
        t = i / RATE
        firing = math.tau * (23 * t + 0.024 * math.sin(math.tau * 1.5 * t))
        pulse = 0.48 * math.sin(firing) + 0.28 * math.sin(firing * 2) + 0.12 * math.sin(firing * 5)
        samples.append(pulse * (0.7 + 0.12 * math.sin(firing / 2)) + hiss * (0.1 + 0.12 * math.cos(firing)))
    return samples


def sawmill():
    """Valve clicks, the crank accelerating under load and shavings on the bed."""
    clip = []
    phase = 0.0
    rub = 0.0
    knock = 0.0
    duration = 6.85
    flecks = noise(duration, 714, .86)

    def smooth(x):
        x = max(0.0, min(1.0, x))
        return x*x*(3-2*x)

    for i, low in enumerate(noise(duration, 791, .05)):
        t = i / RATE
        speed = smooth(t/.68)-smooth((t-4.85)/1.76)
        phase += 19.4 * speed/RATE
        crank = math.sin(phase)
        rasp = smooth((t-2.85)/.48)-smooth((t-4.62)/.51)
        belt = .38*math.sin(phase*26)+.19*math.sin(phase*39+.86)
        belt += .1*math.sin(phase*86)*(.48+.44*crank)
        tap = max(0., math.cos(2*phase-.79))**11
        knock = knock*.991+tap*.009
        rub = .73*rub+.27*next(flecks)
        engine = .26*belt + .38*low + knock*(.15*math.sin(phase*51) + .42*rub)
        dust = (.26+abs(crank)**1.35)*(.67*rub+.27*low)*rasp
        pop = sum(.41*math.exp(-43*(t-at))*(math.sin(1205*(t-at))+.66*low)
                  for at in (.02, .084, 5.528) if at < t < at+.26)
        clip.append(math.tanh(engine*speed+dust+pop)*.88)
    return clip


def press():
    """Hammer impact, off-axis ringing of the platen and cliff reflections."""
    modes = ((91, .54, .12), (181, .31, .19), (387, .27, .33), (636, .16, .42),
             (953, .15, .41), (952, .09, .3), (1597, .12, .23), (2434, .11, .13),
             (3934, .08, .11), (5714, .075, .05))
    clip = []
    for i, n in enumerate(noise(1.95, 1703, .92)):
        t = i / RATE
        bed = sum(strength * math.sin(math.tau * freq * t) * math.exp(-t / sustain)
                  for freq, strength, sustain in modes)
        floor = math.sin(math.tau * (42.3*t + .76*(1-math.exp(-121*t))))
        dry = bed + .55 * floor * math.exp(-13*t) + 1.28 * n * math.exp(-54*t)
        rattle = math.exp(-77 * abs(t-.041)) + .61 * math.exp(-87 * abs(t-.104))
        wet = sum(clip[i-delay]*amp for delay, amp in ((647, .155), (1877, .11),
                  (3496, .08), (5243, .049)) if i >= delay)
        clip.append(.88 * math.tanh(1.09 * dry + .57 * n * rattle + wet))
    return clip


def quench():
    """The spout opens. Water hits the hot surface before turning to steam."""
    clip = []
    generator = random.Random(418)
    low = mid = pop = bubble = 0.
    for i, n in enumerate(noise(2.94, 873, .84)):
        t = i / RATE
        low += .061 * (n-low)
        mid += .397 * (n-mid)
        spray = min(1., 5*t) * max(0., min(1., (2.-t)*4.))
        breath = max(0., min(1., 12*(t-.183))) * max(0., 1.-(t/2.94)**1.691)
        if generator.random() < .008:
            bubble = generator.uniform(.29, .72)
        bubble *= .943
        pop += .366 * (bubble-pop)
        rush = 1.13 * low + .15 * (mid-low)
        hiss = .505 * (n-low) + pop * (mid-n)
        clip.append(math.tanh(spray * rush + breath * hiss * (1. + .135*math.sin(31*t))))
    return clip


def heartbeat():
    clip = []
    for i in range(RATE):
        t = i / RATE
        pulse = sum(volume * math.sin(math.tau*52*(t-at)) * math.exp(-28*(t-at))
                    for at, volume in ((0.019, .72), (.17, .47)) if t >= at)
        clip.append(pulse)
    return clip


def write_clip(name, samples):
    clip = bytes().join(struct.pack("<h", round(max(-0.99, min(0.99, s)) * 32767)) for s in samples)
    with wave.open(str(DESTINATION / (name + ".wav")), "wb") as output:
        output.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        output.writeframes(clip)


if __name__ == "__main__":
    import foley
    foley.render()
    for synth in (aurora, ferry_horn, radio_key, lens_latch, line_ashore, skiff, sawmill, press, quench, heartbeat):
        write_clip(synth.__name__, synth())
