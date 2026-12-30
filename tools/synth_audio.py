"""Procedural audio synthesis helper using NumPy, SciPy, and FFmpeg."""

from __future__ import annotations

import argparse
import math
import shutil
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np
from scipy import signal

SAMPLE_RATE = 44100


def adsr(
    n: int,
    attack: float = 0.01,
    decay: float = 0.08,
    sustain: float = 0.7,
    release: float = 0.12,
    sr: int = SAMPLE_RATE,
) -> np.ndarray:
    if n <= 0:
        return np.zeros(0, dtype=np.float32)
    env = np.full(n, sustain, dtype=np.float32)
    a = min(n, max(0, int(round(attack * sr))))
    d = min(max(0, n - a), max(0, int(round(decay * sr))))
    r = min(max(0, n - a - d), max(0, int(round(release * sr))))
    if a > 0:
        env[:a] = np.linspace(0.0, 1.0, a, endpoint=False, dtype=np.float32)
    if d > 0:
        env[a : a + d] = np.linspace(1.0, sustain, d, endpoint=False, dtype=np.float32)
    if r > 0:
        end_val = env[n - r - 1] if n - r > 0 else sustain
        env[n - r :] = np.linspace(end_val, 0.0, r, dtype=np.float32)
    return env


def tone(freq: float, duration: float, wave_type: str = "sine", sr: int = SAMPLE_RATE) -> np.ndarray:
    n = max(1, int(round(duration * sr)))
    t = np.arange(n, dtype=np.float64) / sr
    phase = 2.0 * np.pi * freq * t
    if wave_type == "sine":
        out = np.sin(phase)
    elif wave_type == "triangle":
        out = signal.sawtooth(phase, width=0.5)
    elif wave_type == "saw":
        out = signal.sawtooth(phase)
    elif wave_type == "square":
        out = signal.square(phase)
    elif wave_type == "piano":
        harmonics = ((1, 1.0, 2.2), (2, 0.42, 3.8), (3, 0.22, 5.4), (4, 0.11, 7.1), (5, 0.05, 8.8))
        out = sum(amp * np.sin(k * phase) * np.exp(-damp * t) for k, amp, damp in harmonics)
    else:
        raise ValueError(f"Unsupported wave_type: {wave_type!r}")
    return out.astype(np.float32)


def bandpass_noise(
    duration: float,
    low_hz: float,
    high_hz: float,
    sr: int = SAMPLE_RATE,
    seed: int = 0,
) -> np.ndarray:
    n = max(1, int(round(duration * sr)))
    rng = np.random.default_rng(seed)
    noise = rng.standard_normal(n).astype(np.float64)
    nyq = sr * 0.5
    low = max(1e-4, min(0.98, low_hz / nyq))
    high = max(low + 1e-4, min(0.99, high_hz / nyq))
    sos = signal.butter(4, [low, high], btype="bandpass", output="sos")
    return signal.sosfilt(sos, noise).astype(np.float32)


def normalize(samples: np.ndarray, peak_db: float = -3.0) -> np.ndarray:
    arr = np.asarray(samples, dtype=np.float32)
    peak = float(np.max(np.abs(arr))) if arr.size else 0.0
    if peak < 1e-9:
        return arr
    target = float(10.0 ** (peak_db / 20.0))
    return (arr * (target / peak)).astype(np.float32)


def save_wav(path: str | Path, samples: np.ndarray, sr: int = SAMPLE_RATE) -> Path:
    arr = np.asarray(samples, dtype=np.float32)
    if arr.ndim == 1:
        channels = 1
    elif arr.ndim == 2 and arr.shape[1] in (1, 2):
        channels = arr.shape[1]
    else:
        raise ValueError(f"Expected 1D or (N, 1|2) samples, got shape {arr.shape}")
    pcm = np.clip(arr, -1.0, 1.0)
    pcm16 = (pcm * 32767.0).astype("<i2")
    target = Path(path)
    target.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(target), "wb") as wf:
        wf.setnchannels(channels)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(pcm16.tobytes())
    return target


def save_ogg(path: str | Path, samples: np.ndarray, sr: int = SAMPLE_RATE, quality: int = 4) -> Path:
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        raise FileNotFoundError("ffmpeg not found on PATH")
    target = Path(path)
    target.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        tmp_wav = Path(tmp.name)
    try:
        save_wav(tmp_wav, samples, sr=sr)
        cmd = [
            ffmpeg,
            "-y",
            "-loglevel",
            "error",
            "-i",
            str(tmp_wav),
            "-c:a",
            "libvorbis",
            "-q:a",
            str(quality),
            str(target),
        ]
        subprocess.run(cmd, check=True)
    finally:
        if tmp_wav.exists():
            tmp_wav.unlink()
    return target


def run_selftest(out_ogg: Path) -> int:
    dur = 0.6
    n = int(round(dur * SAMPLE_RATE))
    env = adsr(n, attack=0.012, decay=0.14, sustain=0.35, release=0.22)
    chime_l = (tone(523.25, dur, "piano") * 0.7 + tone(659.25, dur, "sine") * 0.3) * env
    chime_r = (tone(523.25, dur, "piano") * 0.65 + tone(783.99, dur, "sine") * 0.35) * env
    breeze_l = bandpass_noise(dur, 400.0, 2200.0, seed=1) * adsr(n, 0.08, 0.1, 0.6, 0.2) * 0.12
    breeze_r = bandpass_noise(dur, 450.0, 2400.0, seed=2) * adsr(n, 0.08, 0.1, 0.6, 0.2) * 0.12
    stereo = normalize(np.column_stack((chime_l + breeze_l, chime_r + breeze_r)), peak_db=-3.0)
    save_ogg(out_ogg, stereo, sr=SAMPLE_RATE, quality=4)
    size = out_ogg.stat().st_size if out_ogg.is_file() else 0
    if size <= 1000:
        print(f"[FAIL] Output OGG too small: {out_ogg} ({size} bytes)", file=sys.stderr)
        return 1
    rms = float(np.sqrt(np.mean(stereo**2)))
    print(f"[OK] synth_audio self-test wrote {out_ogg} ({size} bytes, {dur}s, rms={rms:.3f})")
    return 0


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Procedural audio synthesis helper.")
    parser.add_argument("--self-test", help="Synthesize a 0.6s stereo chime + breeze clip to an OGG path.")
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    if args.self_test:
        return run_selftest(Path(args.self_test))
    print("Specify --self-test <out_ogg> or import this module.", file=sys.stderr)
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
