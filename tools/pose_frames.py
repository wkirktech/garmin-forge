"""Find the person in a reel's frames (MediaPipe pose) to pick clip frames and crops.

  python tools/pose_frames.py VIDEO --scan A B [--fps 4] [--sheet out.jpg]
      per-frame body box + hip height (low = squat/lunge bottom), and a timestamped strip with boxes drawn
  python tools/pose_frames.py VIDEO --crop T1 T2 ... [--wide] [--pad 0.05] [--follow]
      a 3:4 (or --wide 4:3) crop box fitting the body in all those frames; --follow gives one same-size
      crop spot per frame instead (for a moving camera), as (t, x, y) entries + the box size
The pose model comes from garmin-lift-coach/tools/models (pose_landmarker_lite.task).
"""
import argparse, os, subprocess
import numpy as np
from PIL import Image, ImageDraw

MODEL = os.path.join(os.path.expanduser("~"), "garmin-lift-coach", "tools", "models", "pose_landmarker_lite.task")
_pose = None


def dims(path):
    out = subprocess.check_output(["ffprobe", "-v", "error", "-select_streams", "v", "-show_entries",
                                   "stream=width,height", "-of", "csv=p=0", path]).decode()
    return tuple(map(int, out.strip().split(",")[:2]))


def grab(path, t, w, h):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", f"{t:.2f}", "-i", path, "-frames:v", "1",
                          "-vf", f"scale={w}:{h}", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True).stdout
    return np.frombuffer(raw, np.uint8).reshape(h, w, 3).copy() if len(raw) == w * h * 3 else None


def body(path, t, w, h):
    """(x0, y0, x1, y1, hip_y) fractions, or None. y0 has room for the top of the head."""
    global _pose
    import mediapipe as mp
    from mediapipe.tasks.python import BaseOptions, vision
    if _pose is None:
        _pose = vision.PoseLandmarker.create_from_options(vision.PoseLandmarkerOptions(
            base_options=BaseOptions(model_asset_path=MODEL), min_pose_detection_confidence=0.3))
    img = grab(path, t, w, h)
    if img is None:
        return None, None
    res = _pose.detect(mp.Image(image_format=mp.ImageFormat.SRGB, data=img))
    if not res.pose_landmarks:
        return None, img
    lms = [l for l in res.pose_landmarks[0] if (l.visibility or 0) > 0.3]
    if len(lms) < 8:
        return None, img
    xs, ys = [l.x for l in lms], [l.y for l in lms]
    p = res.pose_landmarks[0]
    hip = (p[23].y + p[24].y) / 2
    return (max(0, min(xs)), max(0, min(ys) - 0.05), min(1, max(xs)), min(1, max(ys)), hip), img


def fit(box, vw, vh, wide, pad):
    """Smallest 3:4 (4:3 wide) box around box + pad, clamped inside the frame."""
    x0, y0, x1, y1 = box[0] - pad, box[1] - pad, box[2] + pad, box[3] + pad
    ar = (4 / 3) if wide else (3 / 4)            # pixel w/h of the clip
    w, h = (x1 - x0) * vw, (y1 - y0) * vh
    if w / h < ar:
        w = h * ar
    else:
        h = w / ar
    if w > vw:
        w, h = vw, vw / ar
    if h > vh:
        h, w = vh, vh * ar
    cx, cy = (x0 + x1) / 2 * vw, (y0 + y1) / 2 * vh
    x = min(max(cx - w / 2, 0), vw - w)
    y = min(max(cy - h / 2, 0), vh - h)
    return round(x / vw, 3), round(y / vh, 3), round(w / vw, 3), round(h / vh, 3)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("video")
    ap.add_argument("--scan", nargs=2, type=float)
    ap.add_argument("--fps", type=float, default=4)
    ap.add_argument("--sheet")
    ap.add_argument("--crop", nargs="+", type=float)
    ap.add_argument("--wide", action="store_true")
    ap.add_argument("--follow", action="store_true")
    ap.add_argument("--pad", type=float, default=0.04)
    ap.add_argument("--size", type=float, help="--follow: crop height (fraction); smaller zooms in, the head may go")
    ap.add_argument("--anchor", choices=["center", "bottom"], default="center",
                    help="--follow: bottom keeps the feet in and lets the head go first")
    a = ap.parse_args()
    vw, vh = dims(a.video)
    aw, ah = (480, int(480 * vh / vw))
    if a.scan:
        ts = np.arange(a.scan[0], a.scan[1] + 1e-6, 1 / a.fps)
        tiles = []
        for t in ts:
            b, img = body(a.video, t, aw, ah)
            print(f"{t:6.2f}  " + (f"box {b[0]:.2f}-{b[2]:.2f} x {b[1]:.2f}-{b[3]:.2f}  hip {b[4]:.2f}" if b else "no body"))
            if a.sheet and img is not None:
                im = Image.fromarray(img).resize((120, int(120 * ah / aw)))
                d = ImageDraw.Draw(im)
                if b:
                    d.rectangle([b[0] * im.width, b[1] * im.height, b[2] * im.width, b[3] * im.height], outline=(255, 0, 0))
                d.text((2, 2), f"{t:.2f}", fill=(255, 255, 0))
                tiles.append(im)
        if a.sheet and tiles:
            cols = 12
            rows = (len(tiles) + cols - 1) // cols
            sheet = Image.new("RGB", (cols * tiles[0].width, rows * tiles[0].height))
            for i, im in enumerate(tiles):
                sheet.paste(im, ((i % cols) * im.width, (i // cols) * im.height))
            sheet.save(a.sheet)
    if a.crop:
        boxes = [(t, body(a.video, t, aw, ah)[0]) for t in a.crop]
        got = [(t, b) for t, b in boxes if b]
        for t, b in boxes:
            if not b:
                print(f"{t}: no body found")
        if not got:
            return
        if not a.follow:
            u = (min(b[0] for _, b in got), min(b[1] for _, b in got), max(b[2] for _, b in got), max(b[3] for _, b in got))
            print("crop", fit(u, vw, vh, a.wide, a.pad))
            return
        # one size for all frames: the size fitting the biggest frame box, then each frame centered on its body
        sizes = [fit(b, vw, vh, a.wide, a.pad) for _, b in got]
        bw, bh = max(s[2] for s in sizes), max(s[3] for s in sizes)
        if a.size:
            bh = a.size
            bw = round(bh * vh / vw * ((4 / 3) if a.wide else (3 / 4)), 3)
        spots = []
        for t, b in got:
            cx, cy = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2
            x = min(max(cx - bw / 2, 0), 1 - bw)
            y = (b[3] + a.pad - bh) if a.anchor == "bottom" else cy - bh / 2
            y = min(max(y, 0), 1 - bh)
            spots.append(f"({t}, {x:.3f}, {y:.3f})")
        print("follow [" + ", ".join(spots) + f"], (0, 0, {bw}, {bh})")


if __name__ == "__main__":
    main()
