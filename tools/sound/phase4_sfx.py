"""Synthesize Phase 4 atmospheric audio assets into game/sound/."""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

TOOLS_DIR = Path(__file__).resolve().parent.parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

from synth_audio import SAMPLE_RATE, adsr, bandpass_noise, normalize, save_ogg, tone

SOUND_DIR = TOOLS_DIR.parent / "game" / "sound"


def _make_loopable(sig: np.ndarray, fade_ms: float = 80.0, sr: int = SAMPLE_RATE) -> np.ndarray:
    m = max(1, int(round(sr * fade_ms / 1000.0)))
    if len(sig) <= m * 2:
        return sig
    out = sig.copy()
    w = np.linspace(0.0, 1.0, m, dtype=np.float32)
    if out.ndim == 2:
        w = w[:, None]
    out[:m] = out[:m] * w + sig[-m:] * (1.0 - w)
    out = out[:-m]
    return out


def make_flashlight_click() -> np.ndarray:
    sr = SAMPLE_RATE
    dur = 0.12
    n = int(round(dur * sr))
    t = np.arange(n, dtype=np.float32) / sr
    snap = bandpass_noise(dur, 1800.0, 6800.0, sr=sr, seed=201) * np.exp(-t * 115.0) * 0.9
    pop = tone(310.0, dur, "triangle", sr) * np.exp(-t * 85.0) * 0.55
    latch_i = int(round(0.028 * sr))
    latch = np.zeros(n, dtype=np.float32)
    latch[latch_i:] = bandpass_noise((n - latch_i) / sr, 2400.0, 7600.0, sr=sr, seed=202) * np.exp(-t[: n - latch_i] * 140.0) * 0.65
    return normalize(snap + pop + latch, peak_db=-4.0)


def make_radio_static() -> np.ndarray:
    sr = SAMPLE_RATE
    dur = 2.48
    n = int(round(dur * sr))
    rng = np.random.default_rng(211)
    hiss_l = bandpass_noise(dur, 600.0, 5200.0, sr=sr, seed=212) * 0.42
    hiss_r = bandpass_noise(dur, 640.0, 5000.0, sr=sr, seed=213) * 0.42
    # Gentle analog crackles
    crackle = np.zeros(n, dtype=np.float32)
    for _ in range(38):
        pos = int(rng.integers(0, n - 120))
        crackle[pos : pos + 18] += rng.uniform(-0.7, 0.7) * np.exp(-np.arange(18) / 4.0)
    hum = tone(60.0, dur, "sine", sr) * 0.08 + tone(120.0, dur, "sine", sr) * 0.04
    stereo = np.column_stack((hiss_l + crackle + hum, hiss_r + crackle * 0.8 + hum))
    return normalize(_make_loopable(stereo, 80.0, sr), peak_db=-8.0)


def make_radio_signal() -> np.ndarray:
    sr = SAMPLE_RATE
    dur = 2.28
    n = int(round(dur * sr))
    t = np.arange(n, dtype=np.float32) / sr
    # Haunting detuned carrier + subtle pulsing 23:47 chime motif
    carrier = (
        tone(220.0, dur, "sine", sr) * 0.30
        + tone(223.4, dur, "sine", sr) * 0.24
        + tone(329.63, dur, "triangle", sr) * 0.14
        + tone(440.0, dur, "sine", sr) * 0.10
    )
    pulse = np.zeros(n, dtype=np.float32)
    for onset, freq in ((0.18, 659.25), (0.62, 587.33), (1.16, 493.88), (1.62, 440.0)):
        i0 = int(round(onset * sr))
        m = min(n - i0, int(round(0.46 * sr)))
        if m > 0:
            lt = np.arange(m, dtype=np.float32) / sr
            pulse[i0 : i0 + m] += tone(freq, m / sr, "sine", sr) * np.exp(-lt * 6.5) * 0.24
    bed = bandpass_noise(dur, 900.0, 3400.0, sr=sr, seed=229) * 0.12
    trem = 0.78 + 0.22 * np.sin(2.0 * np.pi * 1.4 * t)
    sig_l = (carrier * trem + pulse + bed)
    sig_r = (carrier * (0.78 + 0.22 * np.sin(2.0 * np.pi * 1.4 * t + 0.7)) + pulse * 0.85 + bed)
    return normalize(_make_loopable(np.column_stack((sig_l, sig_r)), 80.0, sr), peak_db=-6.5)


def make_shutter_spectral() -> np.ndarray:
    sr = SAMPLE_RATE
    dur = 0.48
    n = int(round(dur * sr))
    t = np.arange(n, dtype=np.float32) / sr
    click1 = bandpass_noise(dur, 1200.0, 6200.0, sr=sr, seed=241) * np.exp(-t * 95.0) * 0.85
    c2_i = int(round(0.055 * sr))
    click2 = np.zeros(n, dtype=np.float32)
    click2[c2_i:] = bandpass_noise((n - c2_i) / sr, 900.0, 4800.0, sr=sr, seed=242) * np.exp(-t[: n - c2_i] * 70.0) * 0.7
    shimmer = (
        tone(880.0, dur, "sine", sr) * 0.18
        + tone(1318.5, dur, "sine", sr) * 0.14
        + tone(1760.0, dur, "sine", sr) * 0.08
    ) * np.exp(-t * 5.2) * np.clip(t / 0.04, 0.0, 1.0)
    return normalize(np.column_stack((click1 + click2 + shimmer, click1 * 0.9 + click2 + shimmer * 1.1)), peak_db=-4.0)


def make_heartbeat_low() -> np.ndarray:
    sr = SAMPLE_RATE
    dur = 0.95
    n = int(round(dur * sr))
    sig = np.zeros(n, dtype=np.float32)
    for onset, freq, gain, length in ((0.03, 58.0, 1.0, 0.22), (0.28, 46.0, 0.74, 0.26)):
        i0 = int(round(onset * sr))
        m = min(n - i0, int(round(length * sr)))
        t = np.arange(m, dtype=np.float32) / sr
        f = freq * np.exp(-t * 3.8) + 28.0
        phase = 2.0 * np.pi * np.cumsum(f, dtype=np.float64) / sr
        beat = np.sin(phase).astype(np.float32) * adsr(m, 0.015, 0.06, 0.35, 0.11, sr)
        sub = bandpass_noise(m / sr, 40.0, 160.0, sr=sr, seed=251 + i0) * 0.22 * np.exp(-t * 14.0)
        sig[i0 : i0 + m] += (beat + sub) * gain
    return normalize(sig, peak_db=-3.5)


def main() -> int:
    SOUND_DIR.mkdir(parents=True, exist_ok=True)
    items = (
        ("flashlight_click.ogg", make_flashlight_click()),
        ("radio_static.ogg", make_radio_static()),
        ("radio_signal.ogg", make_radio_signal()),
        ("shutter_spectral.ogg", make_shutter_spectral()),
        ("heartbeat_low.ogg", make_heartbeat_low()),
    )
    for name, sig in items:
        out = save_ogg(SOUND_DIR / name, sig, sr=SAMPLE_RATE, quality=4)
        print(f"[OK] {out.name} ({out.stat().st_size} B)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
