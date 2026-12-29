#!/usr/bin/env python3
"""Synthesize original, cohesive Cuan Track sound identity assets.

All three chimes share the same warm acoustic marimba/bell harmonic palette in
C major so the app has a unified, calm, premium sonic identity without harsh
arcade or alarm tones.

Outputs (44.1 kHz, 16-bit mono PCM WAV — low latency on Android & iOS):
  - assets/sounds/splash_chime.wav  ("Ting-Tung!" startup success chime)
  - assets/sounds/income_chime.wav  (warm rising positive income chime)
  - assets/sounds/expense_soft.wav  (soft settled transaction sound)

Usage:
    python3 tool/generate_brand_sounds.py
"""

from __future__ import annotations

import math
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOUNDS_DIR = ROOT / "assets" / "sounds"
SAMPLE_RATE = 44100


def add_warm_bell_note(
    buffer: list[float],
    start_sec: float,
    freq_hz: float,
    duration_sec: float,
    amplitude: float,
    brightness: float = 0.25,
    decay_rate: float = 6.5,
) -> None:
    """Synthesizes a soft acoustic marimba/bell note with natural envelope."""
    start_idx = int(start_sec * SAMPLE_RATE)
    num_samples = int(duration_sec * SAMPLE_RATE)
    attack_sec = 0.008  # 8 ms smooth mallet attack (no click)

    for i in range(num_samples):
        idx = start_idx + i
        if idx >= len(buffer):
            break
        t = i / SAMPLE_RATE

        # Smooth cosine-shaped attack + natural exponential decay + soft tail fade
        if t < attack_sec:
            env = 0.5 * (1.0 - math.cos(math.pi * t / attack_sec))
        else:
            env = math.exp(-decay_rate * (t - attack_sec))

        tail_start = duration_sec - 0.04
        if t > tail_start:
            tail_t = (t - tail_start) / 0.04
            env *= max(0.0, 0.5 * (1.0 + math.cos(math.pi * tail_t)))

        # Warm harmonic blend: fundamental + gentle octave + subtle shimmer
        w = 2.0 * math.pi * freq_hz * t
        tone = (
            1.00 * math.sin(w)
            + (0.24 * brightness) * math.sin(2.0 * w) * math.exp(-10.0 * t)
            + (0.09 * brightness) * math.sin(3.0 * w) * math.exp(-16.0 * t)
            + 0.06 * math.sin(0.5 * w) * math.exp(-8.0 * t)  # subtle warm body
        )

        buffer[idx] += amplitude * env * tone


def write_wav(path: Path, samples: list[float], target_peak: float = 0.78) -> None:
    peak = max((abs(s) for s in samples), default=1.0)
    scale = (target_peak / peak) if peak > 0 else 1.0

    pcm = bytearray()
    for s in samples:
        clamped = max(-1.0, min(1.0, s * scale))
        pcm.extend(struct.pack("<h", int(round(clamped * 32767.0))))

    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(bytes(pcm))


def generate_splash_chime() -> Path:
    """Splash 'Ting-Tung!' — crystalline G5 -> warm resolved C6 (0.62s)."""
    dur = 0.62
    buf = [0.0] * int(dur * SAMPLE_RATE)
    # "Ting" (G5 = 783.99 Hz)
    add_warm_bell_note(
        buf,
        start_sec=0.01,
        freq_hz=783.99,
        duration_sec=0.34,
        amplitude=0.58,
        brightness=0.55,
        decay_rate=7.2,
    )
    # "Tung" (C6 = 1046.50 Hz + warm C5 undertone for rounded resonance)
    add_warm_bell_note(
        buf,
        start_sec=0.145,
        freq_hz=1046.50,
        duration_sec=0.45,
        amplitude=0.66,
        brightness=0.42,
        decay_rate=5.8,
    )
    add_warm_bell_note(
        buf,
        start_sec=0.145,
        freq_hz=523.25,
        duration_sec=0.42,
        amplitude=0.22,
        brightness=0.18,
        decay_rate=6.4,
    )
    out = SOUNDS_DIR / "splash_chime.wav"
    write_wav(out, buf, target_peak=0.74)
    return out


def generate_income_chime() -> Path:
    """Income — warm, rising positive C5 -> E5 -> G5 chime (0.54s)."""
    dur = 0.54
    buf = [0.0] * int(dur * SAMPLE_RATE)
    add_warm_bell_note(
        buf,
        start_sec=0.01,
        freq_hz=523.25,  # C5
        duration_sec=0.24,
        amplitude=0.48,
        brightness=0.36,
        decay_rate=8.5,
    )
    add_warm_bell_note(
        buf,
        start_sec=0.085,
        freq_hz=659.25,  # E5
        duration_sec=0.28,
        amplitude=0.56,
        brightness=0.44,
        decay_rate=7.6,
    )
    add_warm_bell_note(
        buf,
        start_sec=0.165,
        freq_hz=783.99,  # G5
        duration_sec=0.36,
        amplitude=0.68,
        brightness=0.50,
        decay_rate=6.2,
    )
    out = SOUNDS_DIR / "income_chime.wav"
    write_wav(out, buf, target_peak=0.76)
    return out


def generate_expense_soft() -> Path:
    """Expense — soft, calm, tactile E5 -> C5 wooden/marimba settle (0.38s)."""
    dur = 0.38
    buf = [0.0] * int(dur * SAMPLE_RATE)
    add_warm_bell_note(
        buf,
        start_sec=0.01,
        freq_hz=659.25,  # E5 soft tap
        duration_sec=0.18,
        amplitude=0.44,
        brightness=0.20,
        decay_rate=11.5,
    )
    add_warm_bell_note(
        buf,
        start_sec=0.085,
        freq_hz=523.25,  # C5 warm gentle settle
        duration_sec=0.28,
        amplitude=0.58,
        brightness=0.16,
        decay_rate=9.0,
    )
    out = SOUNDS_DIR / "expense_soft.wav"
    write_wav(out, buf, target_peak=0.70)
    return out


def main() -> None:
    SOUNDS_DIR.mkdir(parents=True, exist_ok=True)
    outputs = [
        generate_splash_chime(),
        generate_income_chime(),
        generate_expense_soft(),
    ]
    for p in outputs:
        print(f"Generated {p.name} ({p.stat().st_size / 1024:.1f} KB)")


if __name__ == "__main__":
    main()
