"""Generate original launcher artwork and a short, non-looping timer chime."""
import json
import math
from pathlib import Path
import struct
import shutil
import sys
import wave

ROOT = Path(__file__).resolve().parents[1]


def logo(size):
    from PIL import Image, ImageDraw
    scale = 4
    image = Image.new("RGB", (size * scale, size * scale), "#167D68")
    draw = ImageDraw.Draw(image)
    s = size * scale
    # A minimal hourglass mark, matching the app's Lucide hourglass identity.
    points = [(0.35, 0.27), (0.65, 0.27), (0.65, 0.37), (0.53, 0.50),
              (0.65, 0.63), (0.65, 0.73), (0.35, 0.73), (0.35, 0.63),
              (0.47, 0.50), (0.35, 0.37), (0.35, 0.27)]
    draw.line([(int(x * s), int(y * s)) for x, y in points],
              fill="#FFFFFF", width=max(3, int(s * 0.032)), joint="curve")
    draw.line((s * 0.32, s * 0.27, s * 0.68, s * 0.27),
              fill="white", width=int(s * 0.032))
    draw.line((s * 0.32, s * 0.73, s * 0.68, s * 0.73),
              fill="white", width=int(s * 0.032))
    return image.resize((size, size), Image.Resampling.LANCZOS)


if "--audio-only" not in sys.argv:
    for density, size in [("mdpi", 48), ("hdpi", 72), ("xhdpi", 96),
                          ("xxhdpi", 144), ("xxxhdpi", 192)]:
        logo(size).save(ROOT / f"android/app/src/main/res/mipmap-{density}/ic_launcher.png")

    ios_root = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    contents = json.loads((ios_root / "Contents.json").read_text())
    for icon in contents["images"]:
        if "filename" not in icon:
            continue
        size = round(float(icon["size"].split("x")[0]) * float(icon["scale"].rstrip("x")))
        logo(size).save(ios_root / icon["filename"])

    for size in (192, 512):
        logo(size).save(ROOT / f"web/icons/Icon-{size}.png")
        logo(size).save(ROOT / f"web/icons/Icon-maskable-{size}.png")
    logo(32).save(ROOT / "web/favicon.png")
    (ROOT / "assets").mkdir(exist_ok=True)
    logo(512).save(ROOT / "assets/app-icon.png")

audio = ROOT / "assets/audio"
audio.mkdir(parents=True, exist_ok=True)
sample_rate = 22050
with wave.open(str(audio / "chime.wav"), "w") as stream:
    stream.setnchannels(1)
    stream.setsampwidth(2)
    stream.setframerate(sample_rate)
    samples = []
    for i in range(int(sample_rate * 1.6)):
        t = i / sample_rate
        value = 0.0
        for onset, freq in [(0.0, 659.25), (0.24, 830.61), (0.48, 987.77)]:
            dt = t - onset
            if dt >= 0:
                envelope = min(dt / 0.012, 1) * math.exp(-dt * 5)
                value += 0.22 * math.sin(2 * math.pi * freq * dt) * envelope
        samples.append(struct.pack("<h", int(max(-1, min(1, value)) * 32767)))
    stream.writeframes(b"".join(samples))


def write_tone(name, duration, notes, decay, amplitude=.28):
    with wave.open(str(audio / f"{name}.wav"), "w") as stream:
        stream.setnchannels(1)
        stream.setsampwidth(2)
        stream.setframerate(sample_rate)
        samples = []
        for i in range(int(sample_rate * duration)):
            t = i / sample_rate
            value = 0.0
            for onset, freq in notes:
                dt = t - onset
                if dt >= 0:
                    envelope = min(dt / 0.004, 1) * math.exp(-dt * decay)
                    value += amplitude * math.sin(2 * math.pi * freq * dt) * envelope
            samples.append(struct.pack("<h", int(max(-1, min(1, value)) * 32767)))
        stream.writeframes(b"".join(samples))


write_tone("bell", 2.2, [(0, 523.25), (.5, 783.99), (1, 659.25)], 4)
write_tone("digital", 1.2, [(0, 880), (.18, 880), (.5, 1174.66)], 18)
write_tone("tick", .18, [(0, 1150), (.012, 1720)], 25, amplitude=.44)
android_audio = ROOT / "android/app/src/main/res/raw"
android_audio.mkdir(parents=True, exist_ok=True)
ios_audio = ROOT / "ios/Runner/Sounds"
ios_audio.mkdir(parents=True, exist_ok=True)
for name in ["chime", "bell", "digital"]:
    shutil.copyfile(audio / f"{name}.wav", android_audio / f"{name}.wav")
    shutil.copyfile(audio / f"{name}.wav", ios_audio / f"{name}.wav")
