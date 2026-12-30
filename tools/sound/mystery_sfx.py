"""Synthesize Phase 6 horror soundscape and ending themes into game/sound/."""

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
    return out[:-m]


def make_footsteps_corridor() -> np.ndarray:
    """Reverberant slow-to-steady dark corridor footsteps (loopable stereo)."""
    sr = SAMPLE_RATE
    dur = 2.68
    n = int(round(dur * sr))
    left = np.zeros(n, dtype=np.float32)
    right = np.zeros(n, dtype=np.float32)
    # 4 staggered steps with subtle left/right panning and hollow corridor tail
    events = (
        (0.14, 0.72, 0.45, 301),
        (0.79, 0.48, 0.74, 302),
        (1.44, 0.76, 0.42, 303),
        (2.08, 0.45, 0.78, 304),
    )
    for onset, pan_l, pan_r, seed in events:
        i0 = int(round(onset * sr))
        m = min(n - i0, int(round(0.42 * sr)))
        if m <= 0:
            continue
        t = np.arange(m, dtype=np.float32) / sr
        thump = tone(88.0, m / sr, "sine", sr) * np.exp(-t * 28.0) * 0.55
        scuff = bandpass_noise(m / sr, 320.0, 2100.0, sr=sr, seed=seed) * np.exp(-t * 36.0) * 0.65
        slap = bandpass_noise(m / sr, 240.0, 1450.0, sr=sr, seed=seed + 20) * np.exp(-t * 9.5) * 0.28
        step = thump + scuff + slap
        # Add brief delayed echo inside concrete hallway
        echo_off = int(round(0.115 * sr))
        echo = np.zeros(m, dtype=np.float32)
        if echo_off < m:
            echo[echo_off:] = slap[: m - echo_off] * 0.45
        dry = step + echo
        left[i0 : i0 + m] += dry * pan_l
        right[i0 : i0 + m] += dry * pan_r
    room_air_l = bandpass_noise(dur, 120.0, 620.0, sr=sr, seed=340) * 0.03
    room_air_r = bandpass_noise(dur, 140.0, 650.0, sr=sr, seed=341) * 0.03
    stereo = np.column_stack((left + room_air_l, right + room_air_r))
    return normalize(_make_loopable(stereo, 80.0, sr), peak_db=-4.5)


def make_stalker_drone() -> np.ndarray:
    """Tense pulsing sub-bass and minor-second dread drone (loopable stereo)."""
    sr = SAMPLE_RATE
    dur = 3.28
    n = int(round(dur * sr))
    t = np.arange(n, dtype=np.float32) / sr
    pulse = 0.70 + 0.30 * np.sin(2.0 * np.pi * 1.25 * t)
    sub = (tone(55.0, dur, "sine", sr) * 0.42 + tone(58.27, dur, "sine", sr) * 0.34) * pulse
    oct_drone = (tone(110.0, dur, "triangle", sr) * 0.16 + tone(116.54, dur, "sine", sr) * 0.14)
    breath_l = bandpass_noise(dur, 90.0, 460.0, sr=sr, seed=351) * (0.20 + 0.12 * np.sin(2.0 * np.pi * 0.62 * t))
    breath_r = bandpass_noise(dur, 105.0, 490.0, sr=sr, seed=352) * (0.20 + 0.12 * np.sin(2.0 * np.pi * 0.62 * t + 0.9))
    wobble_r = 0.70 + 0.30 * np.sin(2.0 * np.pi * 1.25 * t + 0.45)
    sig_l = sub + oct_drone * pulse + breath_l
    sig_r = (tone(55.0, dur, "sine", sr) * 0.40 + tone(58.27, dur, "sine", sr) * 0.36) * wobble_r + oct_drone * wobble_r + breath_r
    return normalize(_make_loopable(np.column_stack((sig_l, sig_r)), 80.0, sr), peak_db=-5.0)


def make_jumpscare_stinger() -> np.ndarray:
    """Sharp horror brass/metallic screech cluster with sub-bass slam (one-shot stereo)."""
    sr = SAMPLE_RATE
    dur = 1.25
    n = int(round(dur * sr))
    t = np.arange(n, dtype=np.float32) / sr
    # Pitch-dropping sub-bass impact (90 Hz -> 34 Hz)
    f_sub = 34.0 + 56.0 * np.exp(-t * 9.5)
    ph_sub = 2.0 * np.pi * np.cumsum(f_sub, dtype=np.float64) / sr
    slam = np.sin(ph_sub).astype(np.float32) * np.exp(-t * 3.8) * 0.92
    # Dissonant screech cluster with slight upward bend
    bend = 1.0 + 0.035 * np.sin(2.0 * np.pi * 5.2 * t)
    screech_l = np.zeros(n, dtype=np.float32)
    screech_r = np.zeros(n, dtype=np.float32)
    for idx, freq in enumerate((740.0, 783.99, 1479.98, 1567.98)):
        ph = 2.0 * np.pi * np.cumsum(freq * bend * (1.0 + 0.004 * idx), dtype=np.float64) / sr
        raw = np.sin(ph).astype(np.float32) * 0.45 + np.tanh(2.4 * np.sin(ph)).astype(np.float32) * 0.35
        env = adsr(n, 0.006, 0.14, 0.42, 0.48, sr) * np.exp(-t * 2.2)
        if idx % 2 == 0:
            screech_l += raw * env * 0.46
            screech_r += raw * env * 0.34
        else:
            screech_l += raw * env * 0.34
            screech_r += raw * env * 0.46
    blast_l = bandpass_noise(dur, 420.0, 6200.0, sr=sr, seed=361) * np.exp(-t * 6.5) * 0.65
    blast_r = bandpass_noise(dur, 460.0, 6400.0, sr=sr, seed=362) * np.exp(-t * 6.5) * 0.65
    stereo = np.column_stack((slam + screech_l + blast_l, slam + screech_r + blast_r))
    return normalize(stereo, peak_db=-3.0)


def make_radio_broadcast_947() -> np.ndarray:
    """Eerie bittersweet 1998 Qing Lake 94.7 MHz radio motif (loopable stereo)."""
    sr = SAMPLE_RATE
    dur = 4.48
    n = int(round(dur * sr))
    t = np.arange(n, dtype=np.float32) / sr
    melody = np.zeros(n, dtype=np.float32)
    # A minor bell/chime phrase: A4 - E5 - D5 - C5 - B4 - A4
    notes = (
        (0.20, 440.00, 0.72),
        (0.86, 659.25, 0.74),
        (1.52, 587.33, 0.70),
        (2.18, 523.25, 0.72),
        (2.84, 493.88, 0.70),
        (3.48, 440.00, 0.88),
    )
    for onset, freq, length in notes:
        i0 = int(round(onset * sr))
        m = min(n - i0, int(round(length * sr)))
        if m <= 0:
            continue
        lt = np.arange(m, dtype=np.float32) / sr
        env = adsr(m, 0.015, 0.08, 0.35, 0.25, sr) * np.exp(-lt * 2.4)
        chime = tone(freq, m / sr, "sine", sr) * 0.55 + tone(freq * 2.0, m / sr, "triangle", sr) * 0.16
        melody[i0 : i0 + m] += chime * env * 0.42
    # Warm lo-fi carrier hum & vinyl crackle
    hum = (tone(110.0, dur, "sine", sr) * 0.11 + tone(164.81, dur, "sine", sr) * 0.08) * (
        0.85 + 0.15 * np.sin(2.0 * np.pi * 0.5 * t)
    )
    hiss_l = bandpass_noise(dur, 480.0, 2900.0, sr=sr, seed=371) * 0.11
    hiss_r = bandpass_noise(dur, 520.0, 2800.0, sr=sr, seed=372) * 0.11
    rng = np.random.default_rng(373)
    crackle = np.zeros(n, dtype=np.float32)
    for _ in range(32):
        pos = int(rng.integers(0, n - 40))
        crackle[pos : pos + 16] += rng.uniform(-0.35, 0.35) * np.exp(-np.arange(16, dtype=np.float32) / 3.5)
    sig_l = melody + hum + hiss_l + crackle
    sig_r = melody * 0.92 + np.roll(melody, int(round(0.014 * sr))) * 0.16 + hum + hiss_r + crackle * 0.78
    return normalize(_make_loopable(np.column_stack((sig_l, sig_r)), 80.0, sr), peak_db=-5.5)


def make_ending_piano() -> np.ndarray:
    """Warm melancholic solo piano chord progression: Fmaj7 -> G6 -> Em7 -> Am9."""
    sr = SAMPLE_RATE
    dur = 6.88
    n = int(round(dur * sr))
    left = np.zeros(n, dtype=np.float32)
    right = np.zeros(n, dtype=np.float32)
    chords = (
        (0.08, (174.61, 220.00, 261.63, 329.63, 440.00)),  # Fmaj7
        (1.76, (196.00, 246.94, 293.66, 329.63, 392.00)),  # G6
        (3.44, (164.81, 196.00, 246.94, 293.66, 392.00)),  # Em7
        (5.12, (110.00, 164.81, 196.00, 246.94, 329.63)),  # Am9
    )
    for start_t, freqs in chords:
        for k, freq in enumerate(freqs):
            onset = start_t + k * 0.055
            i0 = int(round(onset * sr))
            m = min(n - i0, int(round(1.95 * sr)))
            if m <= 0:
                continue
            lt = np.arange(m, dtype=np.float32) / sr
            # Soft piano partials with gentle hammer attack
            note = (
                tone(freq, m / sr, "sine", sr) * 0.56 * np.exp(-lt * 1.4)
                + tone(freq * 2.0, m / sr, "sine", sr) * 0.24 * np.exp(-lt * 2.4)
                + tone(freq * 3.0, m / sr, "sine", sr) * 0.11 * np.exp(-lt * 3.6)
                + tone(freq * 4.0, m / sr, "sine", sr) * 0.05 * np.exp(-lt * 4.8)
            )
            env = np.clip(lt / 0.014, 0.0, 1.0) * adsr(m, 0.014, 0.16, 0.62, 0.42, sr)
            pan = 0.38 + 0.08 * k
            left[i0 : i0 + m] += note * env * (1.0 - pan * 0.55) * 0.26
            right[i0 : i0 + m] += note * env * (0.45 + pan * 0.55) * 0.26
    air_l = bandpass_noise(dur, 260.0, 1800.0, sr=sr, seed=381) * 0.008
    air_r = bandpass_noise(dur, 280.0, 1900.0, sr=sr, seed=382) * 0.008
    stereo = np.column_stack((left + air_l, right + air_r))
    return normalize(_make_loopable(stereo, 80.0, sr), peak_db=-5.0)


def main() -> int:
    SOUND_DIR.mkdir(parents=True, exist_ok=True)
    items = (
        ("footsteps_corridor.ogg", make_footsteps_corridor()),
        ("stalker_drone.ogg", make_stalker_drone()),
        ("jumpscare_stinger.ogg", make_jumpscare_stinger()),
        ("radio_broadcast_947.ogg", make_radio_broadcast_947()),
        ("ending_piano.ogg", make_ending_piano()),
    )
    for name, sig in items:
        out = save_ogg(SOUND_DIR / name, sig, sr=SAMPLE_RATE, quality=4)
        print(f"[OK] {out.name} ({out.stat().st_size} B)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
