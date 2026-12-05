"""Generates the urgent-alert chime from sine waves (our own work, no licence needed).
Three rising notes (G5, C6, E6), each a soft bell: fundamental + a few partials, fast attack, exponential decay."""
import math, struct, wave, sys
SR = 44100
def note(freq, start, dur, amp):
    out = []
    partials = [(1.0, 1.0), (2.0, 0.35), (3.0, 0.12), (4.2, 0.05)]
    n = int(dur * SR)
    for i in range(n):
        t = i / SR
        env = min(1.0, t / 0.006) * math.exp(-t * 4.2)
        v = sum(a * math.sin(2 * math.pi * freq * m * t) * math.exp(-t * (m - 1) * 2.5) for m, a in partials)
        out.append((start + i, amp * env * v))
    return out
def render(events, total):
    buf = [0.0] * int(total * SR)
    for f, s, d, a in events:
        for idx, v in note(f, int(s * SR), d, a):
            if idx < len(buf): buf[idx] += v
    peak = max(abs(x) for x in buf) or 1
    # fade the last 30 ms
    fade = int(0.03 * SR)
    for k in range(fade): buf[-1 - k] *= k / fade
    return [x / peak * 0.8 for x in buf]
def save(path, samples):
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, x)) * 32767)) for x in samples))
chime = [(783.99, 0.00, 1.2, 0.9), (1046.50, 0.14, 1.2, 0.8), (1318.51, 0.28, 1.3, 0.75)]
save(sys.argv[1], render(chime, 1.6))
# The long variant (older app builds' second channel): the same chime twice.
save(sys.argv[2], render(chime + [(f, s + 1.8, d, a) for f, s, d, a in chime], 3.4))
