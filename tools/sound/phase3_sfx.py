"""Synthesize Phase 3 audio assets (pet voices & vehicle SFX) into game/sound/."""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

TOOLS_DIR = Path(__file__).resolve().parent.parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

from synth_audio import SAMPLE_RATE, adsr, bandpass_noise, normalize, save_ogg, tone

SOUND_DIR = TOOLS_DIR.parent / "game" / "sound"


def _chirp(freqs: np.ndarray, sr: int) -> np.ndarray:
    phase = 2.0 * np.pi * np.cumsum(freqs, dtype=np.float64) / sr
    return np.sin(phase).astype(np.float32)


def make_cat_meow() -> np.ndarray:
    sr = SAMPLE_RATE
    dur = 0.52
    n = int(round(dur * sr))
    t = np.arange(n, dtype=np.float32) / sr
    u = t / dur
    # Smooth pitch glide: 540 -> 780 -> 430 Hz with gentle vibrato.
    base = np.where(
        u < 0.38,
        540.0 + (780.0 - 540.0) * np.sin((u / 0.38) * (np.pi * 0.5)),
        780.0 + (430.0 - 780.0) * (np.maximum(u - 0.38, 0.0) / 0.62) ** 1.15,
    )
    vibrato = 14.0 * np.sin(2.0 * np.pi * 6.5 * t) * np.clip((u - 0.12) / 0.3, 0.0, 1.0)
    f0 = (base + vibrato).astype(np.float32)
    voice = (
        _chirp(f0, sr) * 0.68
        + _chirp(f0 * 2.0, sr) * 0.28
        + _chirp(f0 * 3.0, sr) * 0.10
    )
    breath = bandpass_noise(dur, 1400.0, 3600.0, sr=sr, seed=71) * 0.06
    env = adsr(n, attack=0.05, decay=0.14, sustain=0.55, release=0.16, sr=sr)
    # Soft purr tail pulse.
    purr = (0.78 + 0.22 * np.sin(2.0 * np.pi * 24.0 * t)) * np.clip((u - 0.45) / 0.35, 0.0, 1.0) + (
        1.0 - np.clip((u - 0.45) / 0.35, 0.0, 1.0)
    )
    return normalize((voice + breath) * env * purr, peak_db=-4.5)


def make_dog_bark() -> np.ndarray:
    sr = SAMPLE_RATE
    dur = 0.42
    n = int(round(dur * sr))
    sig = np.zeros(n, dtype=np.float32)
    bursts = ((0.01, 0.135, 245.0, 178.0, 1.0), (0.21, 0.145, 260.0, 172.0, 0.92))
    for start_s, len_s, f_hi, f_lo, gain in bursts:
        i0 = int(round(start_s * sr))
        m = int(round(len_s * sr))
        if i0 + m > n:
            m = n - i0
        t = np.arange(m, dtype=np.float32) / sr
        u = t / max(len_s, 1e-4)
        f0 = f_hi + (f_lo - f_hi) * (u ** 0.7)
        woof = (
            _chirp(f0, sr) * 0.62
            + _chirp(f0 * 2.0, sr) * 0.26
            + _chirp(f0 * 3.1, sr) * 0.10
        )
        chest = bandpass_noise(m / sr, 320.0, 1250.0, sr=sr, seed=81 + i0) * 0.22
        env = adsr(m, attack=0.012, decay=0.045, sustain=0.42, release=0.05, sr=sr)
        sig[i0 : i0 + m] += (woof + chest) * env * gain
    return normalize(sig, peak_db=-4.0)


def make_oar_splash() -> np.ndarray:
    sr = SAMPLE_RATE
    dur = 0.48
    n = int(round(dur * sr))
    t = np.arange(n, dtype=np.float32) / sr
    swish_l = bandpass_noise(dur, 350.0, 2600.0, sr=sr, seed=91)
    swish_r = bandpass_noise(dur, 390.0, 2450.0, sr=sr, seed=97)
    env = adsr(n, attack=0.04, decay=0.14, sustain=0.38, release=0.20, sr=sr)
    plop_f = 140.0 * np.exp(-t * 9.0) + 72.0
    plop = _chirp(plop_f, sr) * np.exp(-t * 16.0) * 0.42
    return normalize(np.column_stack((swish_l * env + plop, swish_r * env + plop)), peak_db=-5.0)


def make_ice_skate() -> np.ndarray:
    sr = SAMPLE_RATE
    dur = 0.40
    n = int(round(dur * sr))
    t = np.arange(n, dtype=np.float32) / sr
    scrape_l = bandpass_noise(dur, 2400.0, 7200.0, sr=sr, seed=103)
    scrape_r = bandpass_noise(dur, 2600.0, 6900.0, sr=sr, seed=109)
    shimmer = tone(3120.0, dur, "sine", sr) * 0.05 + tone(4180.0, dur, "sine", sr) * 0.03
    env = np.sin(np.pi * np.clip(t / dur, 0.0, 1.0)) ** 1.15
    return normalize(np.column_stack(((scrape_l + shimmer) * env, (scrape_r + shimmer * 0.8) * env)), peak_db=-6.0)


def make_scooter_hum() -> np.ndarray:
    sr = SAMPLE_RATE
    dur = 0.45
    n = int(round(dur * sr))
    t = np.arange(n, dtype=np.float32) / sr
    swell = np.sin(np.pi * np.clip(t / dur, 0.0, 1.0)) ** 0.75
    f_sweep = 185.0 + 18.0 * np.sin(np.pi * np.clip(t / dur, 0.0, 1.0))
    motor = _chirp(f_sweep, sr) * 0.52 + _chirp(f_sweep * 2.0, sr) * 0.24 + tone(570.0, dur, "sine", sr) * 0.06
    air = bandpass_noise(dur, 220.0, 950.0, sr=sr, seed=127) * 0.08
    return normalize((motor + air) * swell, peak_db=-7.5)


def main() -> int:
    SOUND_DIR.mkdir(parents=True, exist_ok=True)
    items = (
        ("cat_meow.ogg", make_cat_meow()),
        ("dog_bark.ogg", make_dog_bark()),
        ("oar_splash.ogg", make_oar_splash()),
        ("ice_skate.ogg", make_ice_skate()),
        ("scooter_hum.ogg", make_scooter_hum()),
    )
    for name, sig in items:
        out = save_ogg(SOUND_DIR / name, sig, sr=SAMPLE_RATE, quality=4)
        print(f"[OK] {out.name} ({out.stat().st_size} B)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
