# Copyright (c) 2026 Jed Brown
# SPDX-License-Identifier: GPL-3.0-only
# Part of SendIt: https://github.com/jedbrnth-eng/sendit

"""SendIt music beds, rendered from code (numpy + scipy + tools/audio/dsp.py only, no samples).

Two seamless loops in B minor (the relative minor of the D major score/UI set, so stingers never
clash with the music), night-drive synthwave:
  * night_drive_menu.ogg  96 BPM, 16 bars: warm pad, slow ping-pong arp, soft kick, sub bass.
  * night_drive_run.ogg  124 BPM, 32 bars: four-on-the-floor kick, clap, hats, side-chained saw bass,
                          16th arp, pad and a lead hook, with a lighter breakdown at bars 17-24.
Progression i - VI - III - VII (Bm G D A). Every note's tail past the loop end is wrapped onto the
start, so the loop point is seamless. Output: stereo 44.1 kHz Ogg Vorbis (oggenc -q 4) under
assets/music/; the importer loop flag is set in each .import (MusicPlayer never sets loop points).
Run:  cd <repo> && python3 tools/audio/synth_music.py      (needs numpy + scipy + oggenc)
The owner dedicates the generated files to the public domain (CC0); this script is GPL-3.0.
"""
import os, subprocess, sys, tempfile, wave
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dsp import SR, rng, lp, hp, bp, midi_hz, soft_clip, filt_circular  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "music")
CHORDS = [[47, 50, 54], [43, 47, 50], [50, 54, 57], [45, 49, 52]]  # Bm G D A (MIDI, low voicing)
LEAD = [  # (bar offset in 8 bars, beat, length beats, midi) - a simple hook over the progression
    (0, 0, 1.5, 66), (0, 1.5, 0.5, 69), (0, 2, 2, 71), (1, 0, 1, 69), (1, 1, 1, 66), (1, 2, 2, 64),
    (2, 0, 1.5, 62), (2, 1.5, 0.5, 64), (2, 2, 2, 66), (3, 0, 3, 61),
    (4, 0, 1.5, 66), (4, 1.5, 0.5, 69), (4, 2, 2, 74), (5, 0, 1, 73), (5, 1, 1, 71), (5, 2, 2, 69),
    (6, 0, 2, 66), (6, 2, 2, 69), (7, 0, 4, 66),
]


class Track:
    def __init__(self, bpm, bars, tail_s=3.0):
        self.beat = 60.0 / bpm
        self.n = int(round(bars * 4 * self.beat * SR))
        self.buf = np.zeros((self.n + int(tail_s * SR), 2))
        self.kicks = []

    def at(self, bar, beat):
        return (bar * 4 + beat) * self.beat

    def add(self, x, t, gain=1.0, pan=0.0):
        """Mono x placed at t seconds; pan -1 left .. +1 right (equal power)."""
        i = int(round(t * SR))
        x = x[: max(0, len(self.buf) - i)]
        a = (pan + 1) * np.pi / 4
        self.buf[i:i + len(x), 0] += x * gain * np.cos(a)
        self.buf[i:i + len(x), 1] += x * gain * np.sin(a)

    def add_st(self, x2, t, gain=1.0):
        i = int(round(t * SR))
        x2 = x2[: max(0, len(self.buf) - i)]
        self.buf[i:i + len(x2)] += x2 * gain

    def loop(self):
        """Wrap everything past the loop end onto the start: a seamless loop."""
        out = self.buf[: self.n].copy()
        tail = self.buf[self.n:]
        out[: len(tail)] += tail[: self.n]
        return out


def env(n, a, d, sustain=0.0, release=0.0):
    """Attack (s), exponential decay time-constant (s) toward sustain, linear release at the end."""
    t = np.arange(n) / SR
    e = np.minimum(1.0, t / max(a, 1e-4))
    e = e * (sustain + (1 - sustain) * np.exp(-np.maximum(0, t - a) / max(d, 1e-4)))
    if release > 0:
        r = int(release * SR)
        if r < n:
            e[-r:] *= np.linspace(1, 0, r)
    return e


def saw(f, n, detune=0.0, phase=0.0):
    t = np.arange(n) / SR
    f = f * (1 + detune)
    x = np.zeros(n)
    for k in range(1, int((SR / 2 * 0.9) // f) + 1):
        x += np.sin(2 * np.pi * k * f * t + phase * k) / k
    return x * 0.6


def square(f, n):
    t = np.arange(n) / SR
    x = np.zeros(n)
    for k in range(1, int((SR / 2 * 0.9) // f) + 1, 2):
        x += np.sin(2 * np.pi * k * f * t) / k
    return x * 0.8


def kick(r, soft=False):
    n = int(0.42 * SR)
    t = np.arange(n) / SR
    f = 46 + 110 * np.exp(-t / 0.035)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / (0.22 if soft else 0.3))
    click = bp(r.standard_normal(n), 1500, 6000) * np.exp(-t / 0.004) * (0.08 if soft else 0.25)
    x = x + click
    x[: 40] *= np.linspace(0, 1, 40)
    return soft_clip(x * 1.3, 1.2) * 0.9


def clap(r):
    n = int(0.3 * SR)
    t = np.arange(n) / SR
    burst = np.zeros(n)
    for o in (0.0, 0.011, 0.022):  # three hand hits, then the room
        burst += (t >= o) * np.exp(-np.maximum(0, t - o) / 0.007)
    x = bp(r.standard_normal(n), 900, 5200) * (burst + 0.35 * np.exp(-t / 0.09))
    x[: 44] *= np.linspace(0, 1, 44)
    return x * 0.6


def hat(r, open_=False):
    n = int((0.22 if open_ else 0.06) * SR)
    t = np.arange(n) / SR
    x = hp(r.standard_normal(n), 7000, 3) * np.exp(-t / (0.07 if open_ else 0.018))
    x[: 44] *= np.linspace(0, 1, 44)
    return x * 0.6


def pad_chord(notes, dur, bright=1800.0):
    n = int(dur * SR)
    L = np.zeros(n)
    R = np.zeros(n)
    for m in notes:
        f = midi_hz(m + 12)
        L += saw(f, n, -0.004, 0.3) + saw(f, n, 0.006, 1.1)
        R += saw(f, n, 0.004, 0.7) + saw(f, n, -0.006, 2.0)
    e = env(n, 0.45, 3.0, 0.7, 0.5)
    return np.stack([lp(L, bright, 2) * e, lp(R, bright, 2) * e], 1) * 0.1


def pluck(m, dur, cutoff=3200.0):
    """Two detuned saws through a low-pass whose cutoff snaps open and closes (a synth pluck, not a
    chip square)."""
    n = int(dur * SR)
    f = midi_hz(m)
    x = saw(f, n, -0.005) + saw(f, n, 0.005, 0.9)
    t = np.arange(n) / SR
    bright = lp(x, cutoff * 2.2, 2)
    dark = lp(x, cutoff * 0.35, 2)
    k = np.exp(-t / 0.05)
    x = bright * k + dark * (1 - k)
    return x * env(n, 0.002, 0.16, 0.0, 0.01) * 0.22


def bass_note(m, dur):
    n = int(dur * SR)
    f = midi_hz(m)
    x = saw(f, n) + 0.5 * np.sin(2 * np.pi * f * np.arange(n) / SR)
    t = np.arange(n) / SR
    x = lp(x, 500, 2) + hp(lp(x, 2400, 2), 500, 2) * np.exp(-t / 0.06) * 0.5  # a bit of bite on the attack
    return x * env(n, 0.004, 0.25, 0.55, 0.012) * 0.3


def lead_note(m, dur):
    n = int(dur * SR)
    t = np.arange(n) / SR
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * t) * np.minimum(1, t / 0.25)
    f = midi_hz(m) * vib
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.zeros(n)
    for k in range(1, 24):
        x += np.sin(k * ph) / k
    return lp(x, 2600, 2) * env(n, 0.02, 0.6, 0.6, 0.06) * 0.16


def delay_st(x, t_s, fb=0.35, mix=0.35, taps=5):
    """Ping-pong delay of mono x -> stereo."""
    d = int(t_s * SR)
    out = np.zeros((len(x) + d * taps, 2))
    out[: len(x), 0] += x
    out[: len(x), 1] += x
    g = mix
    for k in range(1, taps + 1):
        ch = k % 2
        out[k * d: k * d + len(x), ch] += lp(x, 2500) * g
        g *= fb
    return out


def sidechain(tr, depth=0.55, rel=0.16):
    """Duck a stereo buffer under every kick (the pump)."""
    g = np.ones(len(tr.buf))
    t = np.arange(int(0.6 * SR)) / SR
    shape = 1 - depth * np.exp(-t / rel)
    for k in tr.kicks:
        i = int(k * SR)
        j = min(len(g), i + len(shape))
        g[i:j] = np.minimum(g[i:j], shape[: j - i])
    return g


def render_run():
    r = rng(124)
    tr = Track(124, 32)
    music = Track(124, 32)  # everything the kick pumps
    b = tr.beat
    for bar in range(32):
        ch = CHORDS[(bar // 2) % 4]
        sect = bar // 8  # 0 intro-groove, 1 full, 2 breakdown, 3 full + lead
        for beat in range(4):
            t = tr.at(bar, beat)
            if sect != 2 or bar >= 22:
                tr.add(kick(r), t, 0.9)
                tr.kicks.append(t)
            if beat in (1, 3) and (sect != 2 or bar >= 20):
                tr.add(clap(r), t, 0.55, 0.05)
            tr.add(hat(r), t + b * 0.5, 0.5 if sect != 2 else 0.3, 0.3)
            if sect != 2:
                tr.add(hat(r), t, 0.22, -0.3)
            if beat == 3 and bar % 2 == 1 and sect != 2:
                tr.add(hat(r, True), t + b * 0.5, 0.45, 0.35)
            # bass: 8ths, root with an octave hop on the off-beat
            if sect != 2 or bar >= 20:
                for h in (0, 1):
                    m = ch[0] - 12 + (12 if h == 1 and beat in (1, 3) else 0)
                    music.add(bass_note(m, b * 0.5), t + h * b * 0.5, 1.0)
        # arp: 16ths over chord tones, up an octave, ping-pong delay
        arp = [ch[0] + 24, ch[1] + 24, ch[2] + 24, ch[1] + 36]
        cutoff = 1500 + 2200 * (1 if sect != 2 else (bar - 16) / 8)
        for s in range(16):
            m = arp[s % 4]
            music.add_st(delay_st(pluck(m, b * 0.25, cutoff), b * 0.75, 0.38, 0.3), tr.at(bar, s * 0.25), 0.85)
        if bar % 2 == 0 and sect >= 1:
            music.add_st(pad_chord(ch, 8 * b, 1800 if sect == 2 else 3000), tr.at(bar, 0), 1.0)
    for sect_start in (8, 24):
        for (bo, beat, ln, m) in LEAD:
            music.add_st(delay_st(lead_note(m, ln * b), b * 0.75, 0.3, 0.22), tr.at(sect_start + bo, beat), 1.0)
    g = sidechain(tr)
    tr.buf += music.buf * g[:, None]
    return tr.loop()


def render_menu():
    r = rng(96)
    tr = Track(96, 16, 4.0)
    music = Track(96, 16, 4.0)
    b = tr.beat
    for bar in range(16):
        ch = CHORDS[(bar // 2) % 4]
        if bar % 2 == 0:
            music.add_st(pad_chord(ch, 8 * b, 1300), tr.at(bar, 0), 1.25)
        for beat in (0, 2):
            if bar >= 4:
                tr.add(kick(r, True), tr.at(bar, beat), 0.55)
                tr.kicks.append(tr.at(bar, beat))
        for beat in range(4):
            if bar >= 8:
                tr.add(hat(r), tr.at(bar, beat + 0.5), 0.25, 0.4)
            music.add(bass_note(ch[0] - 12, b * 0.9), tr.at(bar, beat), 0.7)
        arp = [ch[0] + 24, ch[2] + 24, ch[1] + 36, ch[2] + 24]
        for s in range(8):
            music.add_st(delay_st(pluck(arp[s % 4], b * 0.5, 2200), b * 0.75, 0.45, 0.4), tr.at(bar, s * 0.5), 0.7)
    g = sidechain(tr, 0.35, 0.22)
    tr.buf += music.buf * g[:, None]
    return tr.loop()


def master(x, peak_db=-2.0):
    x = x - x.mean(0)
    # Tame the sub so the music sits under the engine (which owns 40-200 Hz in the mix), lift air.
    # Circular filters (three copies, keep the middle) so the loop seam stays seamless.
    def shape(y):
        y = hp(y, 45)
        return y - 0.35 * lp(y, 120) + 0.25 * hp(y, 3500)
    x = np.stack([filt_circular(x[:, c], shape) for c in (0, 1)], 1)
    x = soft_clip(x / (np.max(np.abs(x)) + 1e-9) * 1.4, 1.0)
    return x / np.max(np.abs(x)) * 10 ** (peak_db / 20)


def write_ogg(name, x):
    os.makedirs(OUT, exist_ok=True)
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with tempfile.TemporaryDirectory() as td:
        wav = os.path.join(td, "m.wav")
        with wave.open(wav, "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        dst = os.path.join(OUT, name)
        subprocess.run(["oggenc", "-Q", "-q", "4", "-o", dst, wav], check=True)
    rms = 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-12)
    seam = np.max(np.abs(x[0] - x[-1]))
    print(f"{name}: {len(x) / SR:.2f}s  rms {rms:.1f} dBFS  seam step {seam:.4f}  {os.path.getsize(dst) / 1e6:.2f} MB")


if __name__ == "__main__":
    write_ogg("night_drive_menu.ogg", master(render_menu()))
    write_ogg("night_drive_run.ogg", master(render_run()))
