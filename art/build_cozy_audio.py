#!/usr/bin/env python3
"""
Ultra-cozy, ZERO-beep organic foley & warm lo-fi acoustic music generator.
Uses Karplus-Strong nylon guitar/harp plucks, warm felt piano, soft hollow wood
taps, muted brass chimes, and filtered real-style foley (leaves, water, drawer).
Everything is gently low-pass warmed so zero harsh/high-pitched beeps exist!
"""
import math
import os
import subprocess
import tempfile
import wave
import numpy as np

SR = 44100
OUT_DIR = "/home/cesardev/Downloads/juego/fabrica_tycoon/assets/audio"
os.makedirs(OUT_DIR, exist_ok=True)


def save_ogg(name: str, audio: np.ndarray, bitrate: str = "96k") -> None:
    if audio.ndim == 1:
        audio = np.stack([audio, audio], axis=-1)
    audio = np.clip(audio, -0.96, 0.96)
    pcm = (audio * 32767.0).astype("<i2")
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        wav_path = tf.name
    try:
        with wave.open(wav_path, "wb") as wf:
            wf.setnchannels(2)
            wf.setsampwidth(2)
            wf.setframerate(SR)
            wf.writeframes(pcm.tobytes())
        out_path = os.path.join(OUT_DIR, f"{name}.ogg")
        subprocess.run(
            ["ffmpeg", "-y", "-v", "error", "-i", wav_path, "-c:a", "libvorbis", "-b:a", bitrate, out_path],
            check=True,
        )
        print(f"BUILT {name}.ogg ({audio.shape[0]/SR:.2f}s, {os.path.getsize(out_path)//1024} KB)")
    finally:
        if os.path.exists(wav_path):
            os.remove(wav_path)


def normalize(x: np.ndarray, peak: float = 0.78) -> np.ndarray:
    m = float(np.max(np.abs(x)))
    return x * (peak / m) if m > 1e-6 else x


def lowpass(x: np.ndarray, cutoff_hz: float) -> np.ndarray:
    freqs = np.fft.rfftfreq(len(x), 1.0 / SR)
    resp = 1.0 / np.sqrt(1.0 + (freqs / max(20.0, cutoff_hz)) ** 4)
    return np.fft.irfft(np.fft.rfft(x) * resp, n=len(x)).astype(np.float32)


def bandpass(x: np.ndarray, f_lo: float, f_hi: float) -> np.ndarray:
    freqs = np.fft.rfftfreq(len(x), 1.0 / SR)
    lo = 1.0 / np.sqrt(1.0 + (f_lo / np.maximum(freqs, 1.0)) ** 4)
    hi = 1.0 / np.sqrt(1.0 + (freqs / max(40.0, f_hi)) ** 4)
    return np.fft.irfft(np.fft.rfft(x) * (lo * hi), n=len(x)).astype(np.float32)


def warm_reverb(stereo: np.ndarray, wet: float = 0.24, decay_s: float = 0.65, circular: bool = False) -> np.ndarray:
    rng = np.random.default_rng(3344)
    ir_len = int(SR * decay_s)
    t = np.linspace(0.0, decay_s, ir_len, endpoint=False)
    env = np.exp(-t * (5.8 / max(0.15, decay_s)))
    ir_l = rng.standard_normal(ir_len).astype(np.float32) * env
    ir_r = rng.standard_normal(ir_len).astype(np.float32) * env
    for delay_ms, amp in [(12, 0.72), (24, 0.56), (39, 0.40), (58, 0.26)]:
        d = int(SR * delay_ms * 0.001)
        if d + 1 < ir_len:
            ir_l[d] += amp
            ir_r[min(ir_len - 1, d + int(SR * 0.004))] += amp * 0.90
    ir_l = lowpass(ir_l, 2200.0)
    ir_r = lowpass(ir_r, 2000.0)
    ir_l /= max(1e-6, np.sqrt(np.sum(ir_l ** 2)))
    ir_r /= max(1e-6, np.sqrt(np.sum(ir_r ** 2)))

    n = stereo.shape[0]
    fft_n = n if circular else (1 << int(math.ceil(math.log2(n + ir_len))))
    wl = np.fft.irfft(np.fft.rfft(stereo[:, 0], fft_n) * np.fft.rfft(ir_l, fft_n), fft_n)[:n]
    wr = np.fft.irfft(np.fft.rfft(stereo[:, 1], fft_n) * np.fft.rfft(ir_r, fft_n), fft_n)[:n]
    out = np.empty_like(stereo)
    out[:, 0] = stereo[:, 0] * (1.0 - wet * 0.40) + wl * wet
    out[:, 1] = stereo[:, 1] * (1.0 - wet * 0.40) + wr * wet
    return out


def pan_stereo(mono: np.ndarray, pan: float = 0.0) -> np.ndarray:
    a = (pan + 1.0) * 0.25 * math.pi
    return np.stack([mono * math.cos(a), mono * math.sin(a)], axis=-1).astype(np.float32)


def add_at(buf: np.ndarray, clip: np.ndarray, start_s: float, gain: float = 1.0, circular: bool = False) -> None:
    s0 = int(start_s * SR)
    m = clip.shape[0]
    n = buf.shape[0]
    if circular:
        idx = (np.arange(m) + s0) % n
        buf[idx] += clip * gain
    else:
        if s0 >= n:
            return
        end = min(n, s0 + m)
        if end > s0:
            buf[s0:end] += clip[: end - s0] * gain


# ── Warm Organic Voices (NO shrill sine bells!) ──────────────────────────────

def nylon_guitar(freq: float, dur: float = 1.15, damping: float = 0.9945, seed: int = 1) -> np.ndarray:
    """Real Karplus-Strong plucked nylon acoustic guitar/harp string."""
    n = int(SR * dur)
    period = max(8, int(round(SR / max(50.0, freq))))
    rng = np.random.default_rng(seed)
    # Soft warm thumb-pluck noise burst (low-passed so zero clicky treble)
    buf = lowpass(rng.standard_normal(period).astype(np.float32), min(2200.0, freq * 5.0))
    buf -= np.mean(buf)
    out = np.zeros(n, dtype=np.float32)
    idx = 0
    prev = 0.0
    for i in range(n):
        cur = buf[idx]
        nxt = buf[(idx + 1) % period]
        val = 0.5 * (cur + nxt) * damping
        buf[idx] = val
        out[i] = val
        prev = cur
        idx = (idx + 1) % period
    # Soft thumb attack + smooth tail release
    t = np.linspace(0.0, dur, n, endpoint=False)
    env = np.minimum(1.0, t / 0.008) * np.minimum(1.0, (dur - t) / 0.12)
    return lowpass(out * env, 2400.0)


def wood_tap(freq: float, dur: float = 0.22, seed: int = 1) -> np.ndarray:
    """Hollow warm wooden block / marimba tap — feels cozy and tactile."""
    n = int(SR * dur)
    t = np.linspace(0.0, dur, n, endpoint=False)
    rng = np.random.default_rng(seed)
    body = np.sin(2 * math.pi * freq * t) * np.exp(-t * 16.0)
    overtone = np.sin(2 * math.pi * freq * 2.75 * t) * np.exp(-t * 42.0) * 0.12
    click = bandpass(rng.standard_normal(n).astype(np.float32), freq * 1.1, min(2600.0, freq * 3.0)) * np.exp(-t * 110.0) * 0.12
    return lowpass((body + overtone) * np.minimum(1.0, t / 0.004) + click, 1800.0)


def felt_rhodes(freq: float, dur: float = 2.0, vel: float = 0.55) -> np.ndarray:
    """Velvety lo-fi felt piano / warm electric piano chord voice."""
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    s = (
        np.sin(2 * math.pi * freq * t) * np.exp(-t * 1.8) * 0.85
        + np.sin(2 * math.pi * freq * 1.0018 * t) * np.exp(-t * 1.8) * 0.22
        + np.sin(2 * math.pi * freq * 2.0 * t) * np.exp(-t * 4.5) * 0.14
        + np.sin(2 * math.pi * freq * 3.0 * t) * np.exp(-t * 8.0) * 0.04
    )
    atk = np.minimum(1.0, t / 0.018)
    rel = np.minimum(1.0, (dur - t) / 0.18)
    return lowpass(s * atk * rel * vel, 1350.0)


def soft_brass_bell(freq: float, dur: float = 0.55) -> np.ndarray:
    """Mellow antique brass bell — rich mid warmth, rolled off gently above 2.6 kHz."""
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    s = (
        np.sin(2 * math.pi * freq * t) * np.exp(-t * 5.2) * 0.72
        + np.sin(2 * math.pi * freq * 2.0 * t) * np.exp(-t * 9.5) * 0.20
        + np.sin(2 * math.pi * freq * 2.75 * t) * np.exp(-t * 16.0) * 0.08
    )
    return lowpass(s * np.minimum(1.0, t / 0.006), 2550.0)


def upright_bass(freq: float, dur: float = 1.1) -> np.ndarray:
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    s = np.sin(2 * math.pi * freq * t) * 0.88 + np.sin(2 * math.pi * freq * 2.0 * t) * 0.18 * np.exp(-t * 6.0)
    return lowpass(s * np.minimum(1.0, t / 0.020) * np.exp(-t * 2.2) * np.minimum(1.0, (dur - t) / 0.12), 620.0)


def brush_shaker(dur: float = 0.075, seed: int = 3) -> np.ndarray:
    rng = np.random.default_rng(seed)
    n = int(SR * dur)
    t = np.linspace(0.0, dur, n, endpoint=False)
    noise = bandpass(rng.standard_normal(n).astype(np.float32), 2400.0, 5800.0)
    return (noise * np.sin(math.pi * t / dur) ** 1.6 * 0.13).astype(np.float32)


def note_hz(midi: int) -> float:
    return 440.0 * (2.0 ** ((midi - 69) / 12.0))


# ── Build ALL 24 Tactile Cozy Foley SFX ──────────────────────────────────────

def build_sfx() -> None:
    rng = np.random.default_rng(2026)

    # 1. pickup: warm low hollow wood pop (NO shrill beep)
    dur = 0.13
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    freq = 260.0 + 210.0 * (t / dur) ** 0.6
    ph = np.cumsum(2 * math.pi * freq / SR)
    pop = np.sin(ph) * np.minimum(1.0, t / 0.005) * np.exp(-t * 28.0)
    save_ogg("sfx_pickup", normalize(warm_reverb(pan_stereo(lowpass(pop + wood_tap(340.0, dur, 11) * 0.35, 1400.0)), wet=0.14, decay_s=0.18), 0.66))

    # 2. drop: soft padded wooden tray placement
    dur = 0.16
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    freq = 205.0 - 95.0 * (t / dur) ** 0.5
    thud = np.sin(np.cumsum(2 * math.pi * freq / SR)) * np.minimum(1.0, t / 0.004) * np.exp(-t * 28.0)
    cloth = bandpass(rng.standard_normal(len(t)).astype(np.float32), 360.0, 1400.0) * np.exp(-t * 50.0) * 0.18
    save_ogg("sfx_drop", normalize(warm_reverb(pan_stereo(thud + cloth), wet=0.12, decay_s=0.18), 0.68))

    # 3. cash: authentic warm wooden drawer slide + mellow antique brass cha-ching!
    dur = 0.90
    buf = np.zeros((int(SR * dur), 2), dtype=np.float32)
    cn = int(SR * 0.12)
    drawer = bandpass(rng.standard_normal(cn).astype(np.float32), 1100.0, 3800.0) * np.minimum(1.0, np.arange(cn) / (SR * 0.008)) * np.exp(-np.arange(cn) / (SR * 0.038))
    add_at(buf, pan_stereo(drawer * 0.52, -0.06), 0.0)
    add_at(buf, pan_stereo(wood_tap(175.0, 0.12, 21) * 0.62, 0.05), 0.0)
    # Warm lower brass register bell (C5 + E5 + G5 + C6 — zero piercing 3 kHz whine!)
    for idx, (f, p, g) in enumerate([(523.25, -0.14, 0.35), (783.99, 0.0, 0.55), (1046.50, 0.14, 0.45)]):
        add_at(buf, pan_stereo(soft_brass_bell(f, 0.78), p), 0.09 + idx * 0.008, g)
    save_ogg("sfx_cash", normalize(warm_reverb(buf, wet=0.25, decay_s=0.52), 0.78))

    # 4. sell: ultra-gentle warm coin/wood pouch clink (NOT a sharp arcade beep)
    buf = np.zeros((int(SR * 0.36), 2), dtype=np.float32)
    add_at(buf, pan_stereo(wood_tap(520.0, 0.14, 24), -0.10), 0.0, 0.52)
    add_at(buf, pan_stereo(soft_brass_bell(659.25, 0.28), 0.10), 0.05, 0.34)
    save_ogg("sfx_sell", normalize(warm_reverb(buf, wet=0.18, decay_s=0.25), 0.54))

    # 5. tick: super soft muted wooden kalimba tick
    save_ogg("sfx_tick", normalize(pan_stereo(wood_tap(380.0, 0.09, 31)), 0.44))

    # 6. buy: cozy warm nylon guitar strum Cmaj9!
    buf = np.zeros((int(SR * 1.15), 2), dtype=np.float32)
    for i, f in enumerate([261.63, 329.63, 392.00, 493.88, 587.33]):
        add_at(buf, pan_stereo(nylon_guitar(f, 0.95, 0.995, seed=40 + i), -0.22 + i * 0.11), i * 0.048, 0.46)
    save_ogg("sfx_buy", normalize(warm_reverb(buf, wet=0.28, decay_s=0.58), 0.76))

    # 7. produce: soft muted hollow wooden puff/tok (audible ONLY right beside machine!)
    dur = 0.14
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    puff = bandpass(rng.standard_normal(len(t)).astype(np.float32), 450.0, 1500.0) * np.exp(-t * 28.0) * 0.22
    save_ogg("sfx_produce", normalize(pan_stereo(wood_tap(310.0, dur, 55) * 0.75 + puff), 0.42))

    # 8. repair: cozy wooden wrench double tap + warm chord resolution
    buf = np.zeros((int(SR * 0.78), 2), dtype=np.float32)
    add_at(buf, pan_stereo(wood_tap(260.0, 0.16, 60), -0.14), 0.0, 0.62)
    add_at(buf, pan_stereo(wood_tap(330.0, 0.16, 61), 0.14), 0.09, 0.62)
    for i, f in enumerate([392.00, 493.88, 587.33]):
        add_at(buf, pan_stereo(nylon_guitar(f, 0.55, 0.994, seed=62 + i), -0.1 + i * 0.1), 0.19 + i * 0.045, 0.42)
    save_ogg("sfx_repair", normalize(warm_reverb(buf, wet=0.22, decay_s=0.40), 0.70))

    # 9. break: cute muffled spring clunk (low, warm, friendly)
    dur = 0.42
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    freq = 210.0 * np.exp(-t * 2.4) + 76.0 + 12.0 * np.sin(2 * math.pi * 15.0 * t)
    w = lowpass(np.sin(np.cumsum(2 * math.pi * freq / SR)) * 0.78, 650.0) * np.minimum(1.0, t / 0.01) * np.exp(-t * 5.2)
    save_ogg("sfx_break", normalize(warm_reverb(pan_stereo(w), wet=0.16, decay_s=0.25), 0.62))

    # 10. upgrade: warm lush acoustic guitar/harp ascending flourish
    buf = np.zeros((int(SR * 1.40), 2), dtype=np.float32)
    for i, f in enumerate([261.63, 329.63, 392.00, 523.25, 659.25, 783.99]):
        add_at(buf, pan_stereo(nylon_guitar(f, 1.05, 0.9955, seed=70 + i), -0.28 + i * 0.11), i * 0.055, 0.42)
    save_ogg("sfx_upgrade", normalize(warm_reverb(buf, wet=0.32, decay_s=0.72), 0.78))

    # 11 & 12. ui_open / ui_close: gentle parchment brush + soft wood tap
    for name, f0, seed in [("sfx_ui_open", 360.0, 71), ("sfx_ui_close", 270.0, 72)]:
        dur = 0.18
        t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
        sw = bandpass(rng.standard_normal(len(t)).astype(np.float32), 450.0, 1750.0) * np.sin(math.pi * t / dur) ** 1.5 * 0.20
        wt = wood_tap(f0, 0.14, seed) * 0.45
        b = sw.copy()
        b[: len(wt)] += wt
        save_ogg(name, normalize(warm_reverb(pan_stereo(b), wet=0.14, decay_s=0.18), 0.48))

    # 13. harvest: crisp organic snip + leafy rustle
    dur = 0.24
    t = np.linspace(0.0, dur, int(SR * dur), endpoint=False)
    rustle = bandpass(rng.standard_normal(len(t)).astype(np.float32), 1100.0, 3900.0) * np.exp(-t * 20.0) * 0.42
    wt = wood_tap(280.0, 0.13, 81) * 0.55
    b = rustle.copy()
    b[: len(wt)] += wt
    save_ogg("sfx_harvest", normalize(warm_reverb(pan_stereo(b), wet=0.14, decay_s=0.18), 0.68))

    # 14 & 15. trimmer_idle & trimmer_cut (soft cozy 2.0 s mower purr loops)
    for name, cutting in [("sfx_trimmer_idle", False), ("sfx_trimmer_cut", True)]:
        dur = 2.0
        n = int(SR * dur)
        t = np.linspace(0.0, dur, n, endpoint=False)
        base_hz = 58.0 if cutting else 44.0
        lfo = 0.74 + 0.26 * np.sin(2 * math.pi * (10.0 if cutting else 4.0) * t)
        hum = (np.sin(2 * math.pi * base_hz * t) * 0.55 + np.sin(2 * math.pi * base_hz * 2.0 * t) * 0.22) * lfo
        raw = rng.standard_normal(n).astype(np.float32)
        if cutting:
            leaf = bandpass(raw, 900.0, 3200.0) * (0.45 + 0.55 * np.abs(np.sin(2 * math.pi * 8.0 * t)) ** 2)
            sig = lowpass(hum, 320.0) * 0.45 + leaf * 0.34
        else:
            air = bandpass(raw, 180.0, 760.0) * 0.14
            sig = lowpass(hum, 220.0) * 0.52 + air
        save_ogg(name, normalize(pan_stereo(sig), 0.36 if cutting else 0.24), bitrate="80k")

    # 16. water_cast: soft rod swish + warm bubbling plop
    buf = np.zeros((int(SR * 0.52), 2), dtype=np.float32)
    sw_n = int(SR * 0.18)
    sw = bandpass(rng.standard_normal(sw_n).astype(np.float32), 480.0, 2200.0) * np.sin(np.linspace(0, math.pi, sw_n)) ** 1.3 * 0.35
    add_at(buf, pan_stereo(sw, -0.14), 0.0)
    pl_n = int(SR * 0.22)
    pt = np.linspace(0.0, 0.22, pl_n, endpoint=False)
    plop = np.sin(np.cumsum(2 * math.pi * (180.0 + 360.0 * (pt / 0.22) ** 0.72) / SR)) * np.exp(-pt * 22.0) * np.minimum(1.0, pt / 0.005)
    splash = bandpass(rng.standard_normal(pl_n).astype(np.float32), 700.0, 2900.0) * np.exp(-pt * 18.0) * 0.24
    add_at(buf, pan_stereo(plop + splash, 0.10), 0.14, 0.78)
    save_ogg("sfx_water_cast", normalize(warm_reverb(buf, wet=0.26, decay_s=0.38), 0.70))

    # 17. water_bite: happy splash + double bubble bloop (NO harsh chirp!)
    buf = np.zeros((int(SR * 0.44), 2), dtype=np.float32)
    for idx, f0 in enumerate([320.0, 440.0]):
        pt = np.linspace(0.0, 0.16, int(SR * 0.16), endpoint=False)
        bb = np.sin(np.cumsum(2 * math.pi * (f0 + 260.0 * (pt / 0.16) ** 0.65) / SR)) * np.exp(-pt * 20.0)
        add_at(buf, pan_stereo(bb, -0.1 + idx * 0.2), idx * 0.075, 0.58)
    sp = bandpass(rng.standard_normal(int(SR * 0.20)).astype(np.float32), 800.0, 3200.0) * np.exp(-np.linspace(0, 1, int(SR * 0.20)) * 4.5) * 0.30
    add_at(buf, pan_stereo(sp, 0.0), 0.0, 0.68)
    save_ogg("sfx_water_bite", normalize(warm_reverb(buf, wet=0.24, decay_s=0.32), 0.72))

    # 18. reel_tick: soft bamboo click
    save_ogg("sfx_reel_tick", normalize(pan_stereo(wood_tap(460.0, 0.06, 91)), 0.42))

    # 19. fish_catch: gentle water splash + cheerful acoustic chord
    buf = np.zeros((int(SR * 0.95), 2), dtype=np.float32)
    sp = bandpass(rng.standard_normal(int(SR * 0.30)).astype(np.float32), 650.0, 3100.0) * np.exp(-np.linspace(0, 1, int(SR * 0.30)) * 4.2) * 0.38
    add_at(buf, pan_stereo(sp, 0.0), 0.0, 0.72)
    for i, f in enumerate([261.63, 329.63, 392.00, 523.25]):
        add_at(buf, pan_stereo(nylon_guitar(f, 0.72, 0.9945, seed=100 + i), -0.2 + i * 0.13), 0.06 + i * 0.048, 0.48)
    save_ogg("sfx_fish_catch", normalize(warm_reverb(buf, wet=0.28, decay_s=0.52), 0.76))

    # 20. cacao_knock: warm hollow wooden tree knock + cascading leaf rustle
    buf = np.zeros((int(SR * 0.50), 2), dtype=np.float32)
    add_at(buf, pan_stereo(wood_tap(165.0, 0.22, 110), -0.10), 0.0, 0.85)
    add_at(buf, pan_stereo(wood_tap(220.0, 0.18, 111), 0.08), 0.075, 0.65)
    leaves = bandpass(rng.standard_normal(int(SR * 0.38)).astype(np.float32), 750.0, 2900.0) * np.sin(np.linspace(0, math.pi, int(SR * 0.38))) ** 1.3 * 0.32
    add_at(buf, pan_stereo(leaves, 0.0), 0.04, 0.78)
    save_ogg("sfx_cacao_knock", normalize(warm_reverb(buf, wet=0.20, decay_s=0.30), 0.74))

    # 21. treasure_chime: chest thump + warm harp arpeggio
    buf = np.zeros((int(SR * 1.25), 2), dtype=np.float32)
    add_at(buf, pan_stereo(wood_tap(175.0, 0.18, 120), 0.0), 0.0, 0.68)
    for i, f in enumerate([293.66, 369.99, 440.00, 587.33, 739.99]):
        add_at(buf, pan_stereo(nylon_guitar(f, 0.92, 0.9955, seed=121 + i), -0.26 + i * 0.13), 0.06 + i * 0.052, 0.44)
    save_ogg("sfx_treasure_chime", normalize(warm_reverb(buf, wet=0.32, decay_s=0.68), 0.78))

    # 22. barge_horn: cozy mellow wooden riverboat horn (G3+D4) + water lap
    dur = 1.10
    n = int(SR * dur)
    t = np.linspace(0.0, dur, n, endpoint=False)
    horn = lowpass((np.sin(2 * math.pi * 196.0 * t) * 0.65 + np.sin(2 * math.pi * 293.66 * t) * 0.45) * (1.0 + 0.04 * np.sin(2 * math.pi * 4.0 * t)), 620.0)
    henv = np.minimum(1.0, t / 0.10) * np.minimum(1.0, (dur - t) / 0.28)
    lap = bandpass(rng.standard_normal(n).astype(np.float32), 260.0, 1200.0) * np.sin(math.pi * t / dur) ** 1.2 * 0.24
    save_ogg("sfx_barge_horn", normalize(warm_reverb(pan_stereo(horn * henv + lap), wet=0.32, decay_s=0.65), 0.66))

    # 23. barge_unload: warm wooden crates + cozy chord
    buf = np.zeros((int(SR * 0.85), 2), dtype=np.float32)
    for i, f in enumerate([190.0, 235.0, 285.0]):
        add_at(buf, pan_stereo(wood_tap(f, 0.16, 130 + i), -0.16 + i * 0.16), i * 0.075, 0.54)
    for i, f in enumerate([392.00, 493.88, 587.33]):
        add_at(buf, pan_stereo(nylon_guitar(f, 0.60, 0.9945, seed=135 + i), -0.12 + i * 0.12), 0.22 + i * 0.05, 0.40)
    save_ogg("sfx_barge_unload", normalize(warm_reverb(buf, wet=0.26, decay_s=0.48), 0.72))

    # 24. fever_chime: warm rising acoustic harp & felt piano swell (ZERO sharp pings)
    buf = np.zeros((int(SR * 1.45), 2), dtype=np.float32)
    for i, f in enumerate([261.63, 329.63, 392.00, 493.88, 587.33, 659.25]):
        add_at(buf, pan_stereo(nylon_guitar(f, 1.0, 0.9955, seed=140 + i), -0.28 + i * 0.11), i * 0.058, 0.40)
    add_at(buf, pan_stereo(felt_rhodes(261.63, 1.2, 0.45), -0.1), 0.12, 0.32)
    add_at(buf, pan_stereo(felt_rhodes(392.00, 1.2, 0.40), 0.1), 0.18, 0.28)
    save_ogg("sfx_fever_chime", normalize(warm_reverb(buf, wet=0.34, decay_s=0.78), 0.78))


# ── Ultra-Cozy Lo-Fi Acoustic Café Music Loops (NO high bell melodies!) ──────

def build_music_donuts_1() -> None:
    """Warm Morning Bakery — 92 BPM, 4/4, F major (felt Rhodes + nylon guitar + upright bass)."""
    bpm = 92.0
    beat = 60.0 / bpm
    buf = np.zeros((int(SR * 32.0 * beat), 2), dtype=np.float32)
    chords = [[53, 57, 60, 64], [50, 53, 57, 60], [55, 58, 62, 65], [48, 55, 58, 62]] * 2
    roots = [41, 38, 43, 36] * 2
    for bar, ch in enumerate(chords):
        t0 = bar * 4.0 * beat
        for k, m in enumerate(ch):
            add_at(buf, pan_stereo(felt_rhodes(note_hz(m), 3.6 * beat, 0.42), -0.24 + k * 0.16), t0 + k * 0.04, 0.38, circular=True)
        add_at(buf, pan_stereo(upright_bass(note_hz(roots[bar]), 2.0 * beat), 0.0), t0, 0.34, circular=True)
        add_at(buf, pan_stereo(upright_bass(note_hz(roots[bar] + 7), 1.5 * beat), 0.0), t0 + 2.0 * beat, 0.24, circular=True)
        for s in range(8):
            add_at(buf, pan_stereo(brush_shaker(0.06, 200 + bar * 10 + s), 0.20 if s % 2 == 0 else -0.20), t0 + s * 0.5 * beat, 0.18 if s % 2 == 1 else 0.08, circular=True)
    # Warm gentle nylon-guitar melody in lower mid octave (MIDI 60..69, ZERO shrill beeps!)
    mel = [
        (0.0, 65), (1.0, 69), (2.0, 67), (3.0, 64),
        (4.0, 62), (5.5, 65), (6.5, 64), (7.5, 60),
        (8.0, 62), (9.0, 65), (10.0, 67), (11.5, 65),
        (12.0, 64), (13.5, 62), (14.5, 60),
        (16.0, 65), (17.0, 69), (18.0, 67), (19.0, 65),
        (20.0, 64), (21.5, 62), (22.5, 60),
        (24.0, 62), (25.0, 65), (26.0, 69), (27.0, 67),
        (28.0, 64), (29.5, 62), (30.5, 60),
    ]
    for i, (bp, midi) in enumerate(mel):
        add_at(buf, pan_stereo(nylon_guitar(note_hz(midi), 1.35, 0.995, seed=250 + i), math.sin(i * 0.7) * 0.25), bp * beat, 0.28, circular=True)
    save_ogg("music_donuts_1", normalize(warm_reverb(buf, wet=0.34, decay_s=0.95, circular=True), 0.58), bitrate="96k")


def build_music_donuts_2() -> None:
    """Sunny Berry Café — 100 BPM, 4/4, C major (warm acoustic ukulele/guitar + felt chords)."""
    bpm = 100.0
    beat = 60.0 / bpm
    buf = np.zeros((int(SR * 32.0 * beat), 2), dtype=np.float32)
    chords = [[48, 55, 59, 64], [45, 52, 55, 60], [53, 57, 60, 64], [55, 59, 62, 64]] * 2
    roots = [36, 33, 41, 43] * 2
    for bar, ch in enumerate(chords):
        t0 = bar * 4.0 * beat
        for k, m in enumerate(ch):
            add_at(buf, pan_stereo(felt_rhodes(note_hz(m), 3.4 * beat, 0.36), -0.2 + k * 0.13), t0, 0.30, circular=True)
        for off in [0.0, 1.5, 2.5]:
            for k, m in enumerate(ch[1:]):
                add_at(buf, pan_stereo(nylon_guitar(note_hz(m + 12), 0.65, 0.992, seed=300 + bar * 9 + k), -0.28 + k * 0.28), t0 + off * beat + k * 0.022, 0.18, circular=True)
        add_at(buf, pan_stereo(upright_bass(note_hz(roots[bar]), 1.8 * beat), 0.0), t0, 0.32, circular=True)
        for s in range(8):
            add_at(buf, pan_stereo(brush_shaker(0.055, 350 + bar * 10 + s), 0.24 if s % 2 == 0 else -0.24), t0 + s * 0.5 * beat, 0.16 if s % 2 == 1 else 0.08, circular=True)
    mel = [
        (0.0, 64), (1.0, 67), (2.0, 69), (3.0, 67),
        (4.0, 64), (5.5, 60), (6.5, 62),
        (8.0, 65), (9.0, 64), (10.0, 60), (11.0, 62),
        (12.0, 67), (13.5, 64), (15.0, 62),
        (16.0, 64), (17.0, 67), (18.0, 72), (19.0, 71),
        (20.0, 69), (21.5, 67), (22.5, 64),
        (24.0, 62), (25.0, 65), (26.0, 69), (27.0, 67),
        (28.0, 64), (29.5, 62), (30.5, 60),
    ]
    for i, (bp, midi) in enumerate(mel):
        add_at(buf, pan_stereo(nylon_guitar(note_hz(midi), 1.15, 0.9945, seed=390 + i), math.cos(i * 0.6) * 0.24), bp * beat, 0.26, circular=True)
    save_ogg("music_donuts_2", normalize(warm_reverb(buf, wet=0.32, decay_s=0.82, circular=True), 0.56), bitrate="96k")


def build_music_donuts_3() -> None:
    """Royal Cacao Estate Waltz — 96 BPM, 3/4, G major (warm acoustic harp + velvet piano)."""
    bpm = 96.0
    beat = 60.0 / bpm
    buf = np.zeros((int(SR * 24.0 * beat), 2), dtype=np.float32)
    chords = [[55, 59, 62, 66], [52, 55, 59, 62], [48, 52, 55, 59], [50, 54, 57, 62]] * 2
    roots = [43, 40, 36, 38] * 2
    for bar, ch in enumerate(chords):
        t0 = bar * 3.0 * beat
        add_at(buf, pan_stereo(upright_bass(note_hz(roots[bar]), 2.5 * beat), 0.0), t0, 0.34, circular=True)
        for k in range(3):
            add_at(buf, pan_stereo(nylon_guitar(note_hz(ch[k + 1]), 1.45, 0.995, seed=420 + bar * 5 + k), -0.22 + k * 0.22), t0 + k * beat, 0.24, circular=True)
        for m in ch[:3]:
            add_at(buf, pan_stereo(felt_rhodes(note_hz(m), 1.5 * beat, 0.32), 0.08), t0 + 1.0 * beat, 0.24, circular=True)
    mel = [
        (0.0, 67), (1.0, 66), (2.0, 62),
        (3.0, 64), (4.0, 62), (5.0, 59),
        (6.0, 60), (7.0, 64), (8.0, 67),
        (9.0, 66), (10.5, 62),
        (12.0, 71), (13.0, 69), (14.0, 67),
        (15.0, 64), (16.0, 67), (17.0, 62),
        (18.0, 60), (19.0, 62), (20.0, 64),
        (21.0, 66), (22.0, 62), (23.0, 59),
    ]
    for i, (bp, midi) in enumerate(mel):
        add_at(buf, pan_stereo(nylon_guitar(note_hz(midi), 1.55, 0.9955, seed=490 + i), math.sin(i * 0.8) * 0.24), bp * beat, 0.28, circular=True)
    save_ogg("music_donuts_3", normalize(warm_reverb(buf, wet=0.38, decay_s=1.05, circular=True), 0.58), bitrate="96k")


if __name__ == "__main__":
    build_sfx()
    build_music_donuts_1()
    build_music_donuts_2()
    build_music_donuts_3()
    print("ALL_WARM_ZERO_BEEP_AUDIO_BUILT=true")
