# Forge

A Garmin Connect IQ watch app (built for the Instinct 3 AMOLED) for bonus strength work alongside a main training plan.

- **Sections:** Lower body, Upper body, Abs / core, Grip, Plyo box, KB Challenge.
- **Moves:** fixed sets with a rest timer, per-side moves (right then left), holds, a weekly grip test.
- **Weights:** hold UP to pick the weight; it never changes on its own.
- **KB challenges:** rounds for time, circuits with rest countdowns, or an auto-timed EMOM.
- **Clips:** a short animated clip of each move on the set screen.
- **Logging:** sets are logged to the FIT file as developer fields (set_kind, exercise, set_reps, set_weight, hold_s).

## Clips

The move clips are cut from videos you have saved yourself; no video frames are in this repo.
`tools/clips_example.py` lists the frame times and crops with no sources. Copy it to `tools/clips_local.py`
(git-ignored), fill in your own video IDs, then run:

    python tools/make_media.py --dir "C:/Users/you/Videos/Reels"

`tools/pose_frames.py` (MediaPipe pose) helps pick frame times and crop boxes.
Without clips the app still builds; moves show a plain number screen.

## Build

    python tools/build_install.py            # cut clips, build bin/Bonus.prg, copy it to a USB-connected watch
    python tools/build_install.py --no-copy  # build only

Needs the Connect IQ SDK, a JDK and your own `developer_key.der` (git-ignored).
