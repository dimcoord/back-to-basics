"""Generate beat chart (per-dot timestamps) dari file WAV.

Output: JSON berupa daftar waktu (detik) onset kuat, dipakai Godot untuk
mengedipkan kotak beat sesuai musik.

Pemakaian:
    python tools/generate_beatmap.py <input.wav> [--out out.json]
                                     [--min-gap 0.15] [--threshold 0.35]
"""
import sys, json, os, argparse
import numpy as np
import wave


def read_mono(path):
    w = wave.open(path, 'rb')
    sr = w.getframerate()
    n = w.getnframes()
    ch = w.getnchannels()
    sw = w.getsampwidth()
    raw = w.readframes(n)
    w.close()

    if sw == 2:
        data = np.frombuffer(raw, dtype='<i2').astype(np.float64) / 32768.0
    elif sw == 3:
        b = np.frombuffer(raw, dtype=np.uint8).reshape(-1, 3)
        val = (b[:, 0].astype(np.int32) |
               (b[:, 1].astype(np.int32) << 8) |
               (b[:, 2].astype(np.int32) << 16))
        val = np.where(val & 0x800000, val - 0x1000000, val)
        data = val.astype(np.float64) / 8388608.0
    elif sw == 4:
        data = np.frombuffer(raw, dtype='<i4').astype(np.float64) / 2147483648.0
    else:
        raise ValueError(f"unsupported sampwidth {sw}")

    if ch > 1:
        data = data.reshape(-1, ch).mean(axis=1)
    return data, sr


def onset_envelope(samples, sr, hop=512, win=1024):
    # Spectral flux onset strength.
    n = len(samples)
    n_frames = 1 + (n - win) // hop
    window = np.hanning(win)
    prev = None
    env = np.zeros(n_frames)
    for t in range(n_frames):
        start = t * hop
        seg = samples[start:start + win]
        if len(seg) < win:
            break
        spec = np.abs(np.fft.rfft(seg * window))
        if prev is not None:
            diff = spec - prev
            env[t] = np.sum(np.maximum(diff, 0.0))
        prev = spec
    return env, hop, sr


def pick_peaks(env, hop, sr, threshold_ratio=0.35, min_gap=0.15):
    fps = sr / hop
    if env.max() <= 0:
        return []
    env = env / env.max()

    # Adaptive threshold: median + k*spread, plus floor dari ratio.
    med = np.median(env)
    mad = np.median(np.abs(env - med))
    thresh = max(threshold_ratio, med + 2.0 * mad)

    peaks = []
    last_t = -1e9
    min_gap_frames = int(min_gap * fps)
    for i in range(1, len(env) - 1):
        if env[i] < thresh:
            continue
        if env[i] >= env[i - 1] and env[i] >= env[i + 1]:
            if i - last_t >= min_gap_frames:
                peaks.append(i / fps)
                last_t = i
    return peaks


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("input")
    ap.add_argument("--out", default=None)
    ap.add_argument("--min-gap", type=float, default=0.15)
    ap.add_argument("--threshold", type=float, default=0.35)
    ap.add_argument("--hop", type=int, default=512)
    args = ap.parse_args()

    samples, sr = read_mono(args.input)
    env, hop, sr = onset_envelope(samples, sr, hop=args.hop)
    peaks = pick_peaks(env, hop, sr, args.threshold, args.min_gap)

    out = args.out or (os.path.splitext(args.input)[0] + ".beatmap.json")
    payload = {
        "source": os.path.basename(args.input),
        "duration": round(len(samples) / sr, 3),
        "count": len(peaks),
        "times": [round(p, 3) for p in peaks],
    }
    with open(out, "w", encoding="utf-8") as f:
        json.dump(payload, f, indent=2)
    print(f"{args.input}: {len(peaks)} onsets -> {out}")


if __name__ == "__main__":
    main()
