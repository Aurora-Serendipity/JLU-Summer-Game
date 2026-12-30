"""Synthesize Phase 2 audio assets (15 piano notes + 5 SFX) into game/sound/."""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

TOOLS_DIR = Path(__file__).resolve().parent.parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

from synth_audio import SAMPLE_RATE, adsr, bandpass_noise, normalize, save_ogg, tone

SOUND_DIR = TOOLS_DIR.parent / "game" / "sound"

# C4..B4 chromatic (0..11) + C5, D5, E5 (12..14)
PIANO_FREQS = (
    261.63, 277.18, 293.66, 311.13, 329.63, 349.23,
    369.99, 392.00, 415.30, 440.00, 466.16, 493.88,
    523.25, 587.33, 659.25,
)


def make_piano_note(freq: float) -> np.ndarray:
    sr = SAMPLE_RATE
    dur = 0.95
    n = int(round(dur * sr))
    t = np.arange(n, dtype=np.float32) / sr
    body = (
        tone(freq, dur, "piano", sr) * 0.90
        + tone(freq * 2.0, dur, "sine", sr) * 0.14 * np.exp(-t * 4.5)
    )
    hammer = bandpass_noise(dur, max(400.0, freq * 2.0), min(6000.0, freq * 8.0), sr=sr, seed=int(freq)) * np.exp(-t * 65.0) * 0.08
    env = adsr(n, attack=0.004, decay=0.18, sustain=0.32, release=0.28, sr=sr)
    return normalize((body + hammer) * env, peak_db=-4.5)


def make_swish() -> np.ndarray:
    sr = SAMPLE_RATE
    dur = 0.38
    n = int(round(dur * sr))
    t = np.arange(n, dtype=np.float32) / sr
    net_l = bandpass_noise(dur, 1400.0, 5200.0, sr=sr, seed=21)
    net_r = bandpass_noise(dur, 1600.0, 5400.0, sr=sr, seed=31)
    env = adsr(n, 0.015, 0.10, 0.32, 0.22, sr) * np.exp(-t * 4.2)
    pop = tone(380.0, dur, "sine", sr) * np.exp(-t * 28.0) * 0.25
    return normalize(np.column_stack((net_l * env + pop, net_r * env + pop)), peak_db=-4.0)


def make_rim_clank() -> np.ndarray:
    sr = SAMPLE_RATE
    dur = 0.32
    n = int(round(dur * sr))
    t = np.arange(n, dtype=np.float32) / sr
    clang = (
        tone(420.0, dur, "sine", sr) * 0.55
        + tone(690.0, dur, "sine", sr) * 0.45
        + tone(1120.0, dur, "triangle", sr) * 0.18
    ) * np.exp(-t * 15.0)
    thump = tone(125.0, dur, "sine", sr) * np.exp(-t * 24.0) * 0.55
    return normalize(clang + thump, peak_db=-4.0)


def make_whoosh() -> np.ndarray:
    sr = SAMPLE_RATE
    dur = 0.55
    n = int(round(dur * sr))
    t = np.arange(n, dtype=np.float32) / sr
    air_l = bandpass_noise(dur, 320.0, 2400.0, sr=sr, seed=41)
    air_r = bandpass_noise(dur, 360.0, 2600.0, sr=sr, seed=43)
    env = np.sin(np.pi * np.clip(t / dur, 0.0, 1.0)) ** 1.4
    return normalize(np.column_stack((air_l * env, air_r * env)), peak_db=-5.0)


def make_page_turn() -> np.ndarray:
    sr = SAMPLE_RATE
    dur = 0.30
    n = int(round(dur * sr))
    t = np.arange(n, dtype=np.float32) / sr
    rustle = bandpass_noise(dur, 900.0, 4600.0, sr=sr, seed=55) * adsr(n, 0.02, 0.09, 0.25, 0.16, sr) * 0.65
    chime = tone(880.0, dur, "sine", sr) * np.exp(-t * 14.0) * 0.22
    return normalize(rustle + chime, peak_db=-6.0)


def make_meal_bell() -> np.ndarray:
    sr = SAMPLE_RATE
    dur = 0.55
    n = int(round(dur * sr))
    t = np.arange(n, dtype=np.float32) / sr
    d5 = tone(587.33, dur, "piano", sr) * 0.65 + tone(1174.66, dur, "sine", sr) * 0.22
    a5 = tone(880.0, dur, "sine", sr) * 0.42
    env = adsr(n, 0.004, 0.12, 0.34, 0.28, sr) * np.exp(-t * 2.1)
    return normalize(np.column_stack((d5 * env, (d5 * 0.85 + a5 * 0.35) * env)), peak_db=-4.5)


def main() -> int:
    SOUND_DIR.mkdir(parents=True, exist_ok=True)
    for idx, freq in enumerate(PIANO_FREQS):
        out = save_ogg(SOUND_DIR / f"piano_{idx:02d}.ogg", make_piano_note(freq), sr=SAMPLE_RATE, quality=3)
        print(f"[OK] {out.name} ({out.stat().st_size} B)")
    extras = (
        ("swish.ogg", make_swish()),
        ("rim_clank.ogg", make_rim_clank()),
        ("whoosh.ogg", make_whoosh()),
        ("page_turn.ogg", make_page_turn()),
        ("meal_bell.ogg", make_meal_bell()),
    )
    for name, sig in extras:
        out = save_ogg(SOUND_DIR / name, sig, sr=SAMPLE_RATE, quality=4)
        print(f"[OK] {out.name} ({out.stat().st_size} B)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
