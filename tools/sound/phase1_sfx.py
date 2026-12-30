"""Synthesize Phase 1 gameplay SFX assets into game/sound/."""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

TOOLS_DIR = Path(__file__).resolve().parent.parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

from synth_audio import SAMPLE_RATE, adsr, bandpass_noise, normalize, save_ogg, tone

SOUND_DIR = TOOLS_DIR.parent / "game" / "sound"


def make_gate_pass() -> np.ndarray:
    sr = SAMPLE_RATE
    dur = 0.36
    n = int(round(dur * sr))
    out = np.zeros((n, 2), dtype=np.float32)

    # C6 followed closely by G6 crisp rising chime.
    n1 = int(round(0.24 * sr))
    c6 = (tone(1046.5, 0.24, "sine", sr) * 0.72 + tone(2093.0, 0.24, "sine", sr) * 0.18) * adsr(
        n1, 0.005, 0.07, 0.3, 0.12, sr
    )
    out[:n1, 0] += c6 * 0.95
    out[:n1, 1] += c6 * 0.85

    start2 = int(round(0.08 * sr))
    n2 = n - start2
    g6 = (tone(1567.98, n2 / sr, "sine", sr) * 0.75 + tone(3135.96, n2 / sr, "sine", sr) * 0.16) * adsr(
        n2, 0.005, 0.09, 0.26, 0.15, sr
    )
    out[start2:, 0] += g6 * 0.85
    out[start2:, 1] += g6 * 0.98
    return normalize(out, peak_db=-4.0)


def make_race_finish() -> np.ndarray:
    sr = SAMPLE_RATE
    dur = 0.88
    n = int(round(dur * sr))
    out = np.zeros((n, 2), dtype=np.float32)
    notes = (
        (0.00, 523.25, 0.48, -0.30),  # C5
        (0.11, 659.25, 0.48, -0.10),  # E5
        (0.22, 783.99, 0.50, 0.12),   # G5
        (0.34, 1046.5, 0.54, 0.32),   # C6
    )
    for offset, freq, ndur, pan in notes:
        s0 = int(round(offset * sr))
        s1 = min(n, s0 + int(round(ndur * sr)))
        ln = s1 - s0
        sig = (
            tone(freq, ln / sr, "piano", sr) * 0.78
            + tone(freq * 2.0, ln / sr, "sine", sr) * 0.18
        ) * adsr(ln, 0.006, 0.11, 0.35, 0.26, sr)
        gain_l = float(np.cos((pan + 1.0) * np.pi * 0.25))
        gain_r = float(np.sin((pan + 1.0) * np.pi * 0.25))
        out[s0:s1, 0] += sig * gain_l
        out[s0:s1, 1] += sig * gain_r
    return normalize(out, peak_db=-3.5)


def make_splash() -> np.ndarray:
    sr = SAMPLE_RATE
    dur = 0.46
    n = int(round(dur * sr))
    t = np.arange(n, dtype=np.float64) / sr

    # Water plop: frequency drops quickly from 340 Hz to 110 Hz.
    freq = 110.0 + 230.0 * np.exp(-t * 22.0)
    phase = 2.0 * np.pi * np.cumsum(freq) / sr
    plop = (np.sin(phase) * np.exp(-t * 14.0)).astype(np.float32) * 0.85

    # Short splash burst filtered 700-3400 Hz.
    burst_l = bandpass_noise(dur, 700.0, 3400.0, sr=sr, seed=11)
    burst_r = bandpass_noise(dur, 720.0, 3600.0, sr=sr, seed=19)
    env_burst = np.zeros(n, dtype=np.float32)
    s0 = int(round(0.015 * sr))
    ln = n - s0
    env_burst[s0:] = adsr(ln, 0.01, 0.14, 0.18, 0.25, sr) * np.exp(-np.arange(ln, dtype=np.float32) / (0.14 * sr))

    left = plop * 0.9 + burst_l * env_burst * 0.55
    right = plop * 0.9 + burst_r * env_burst * 0.55
    return normalize(np.column_stack((left, right)), peak_db=-4.0)


def make_reel_tick() -> np.ndarray:
    sr = SAMPLE_RATE
    dur = 0.09
    n = int(round(dur * sr))
    t = np.arange(n, dtype=np.float32) / sr
    ping = (
        tone(1720.0, dur, "triangle", sr) * 0.45
        + tone(2680.0, dur, "sine", sr) * 0.35
    ) * np.exp(-t * 58.0)
    click = bandpass_noise(dur, 1800.0, 5200.0, sr=sr, seed=7) * np.exp(-t * 95.0) * 0.35
    mono = normalize(ping + click, peak_db=-6.0)
    return mono


def main() -> int:
    SOUND_DIR.mkdir(parents=True, exist_ok=True)
    jobs = (
        ("gate_pass.ogg", make_gate_pass(), 4),
        ("race_finish.ogg", make_race_finish(), 4),
        ("splash.ogg", make_splash(), 4),
        ("reel_tick.ogg", make_reel_tick(), 4),
    )
    for name, samples, quality in jobs:
        out = save_ogg(SOUND_DIR / name, samples, sr=SAMPLE_RATE, quality=quality)
        print(f"[OK] {out} ({out.stat().st_size} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
