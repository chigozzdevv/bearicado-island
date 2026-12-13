"""Record an Android game SurfaceView and measure its presented frames."""

import argparse
from bisect import bisect_left
from contextlib import contextmanager
import csv
import json
import math
import os
from pathlib import Path
import re
import shlex
import subprocess
import time


def arguments():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--device", required=True, help="adb serial for the test device")
    parser.add_argument("--output", required=True, type=Path, help="new evidence directory")
    parser.add_argument("--seconds", type=int, default=60, choices=range(2, 179), metavar="2..178")
    parser.add_argument("--adb", default=os.environ.get("ADB", "adb"))
    recording_options = parser.add_mutually_exclusive_group()
    recording_options.add_argument("--scrcpy", help="path to scrcpy for video with the Android device's output audio")
    recording_options.add_argument("--timing-only", action="store_true",
                                   help="measure the same surface without a screen recorder")
    return parser.parse_args()


def latency_sample(shell, layer):
    rows = shell("dumpsys SurfaceFlinger --latency " + shlex.quote(layer)).splitlines()
    if not rows or not rows[0].strip().isdigit():
        raise RuntimeError("Android did not return display latency statistics")
    frames = []
    for line in rows[1:]:
        columns = line.split()
        if len(columns) == 3:
            desired, actual, ready = map(int, columns)
            if 0 < actual < 2**63 - 1:
                frames.append((actual, desired, ready))
    return int(rows[0]), sorted(frames)


def active_layer(shell):
    layers = shell("dumpsys SurfaceFlinger --list")
    matches = []
    for row in layers.splitlines():
        name = row.removeprefix("RequestedLayerState{").split(" parentId=")[0].rstrip("}")
        if "SurfaceView[com.bearricade.app/" in name and "(BLAST)" in name:
            matches.append(name)
    # Android can keep a layer from an older instance of the activity.
    newest = sorted(matches, key=lambda name: int(re.search(r"#(\d+)", name).group(1)), reverse=True)
    for name in newest:
        if latency_sample(shell, name)[1]:
            return name
    raise RuntimeError("No presenting Bearicado SurfaceView. Open the fight on the device first.")


def percentile(values, fraction):
    return round(sorted(values)[math.ceil(len(values) * fraction) - 1], 3)


def benchmark_counts(adb, output, start, end, timestamps):
    # logcat's monotonic timestamp uses the same device clock as SurfaceFlinger.
    result = subprocess.run(adb + ["logcat", "-d", "-v", "monotonic", "-s", "godot:I"],
                            capture_output=True, text=True, timeout=12, check=True)
    pattern = re.compile(r"^\s*([\d.]+)\s+.*?BEARICADO_FRAME\s+\d+\s+(\d+)\s+(\d+)\s+(\S+)")
    samples = []
    for line in result.stdout.splitlines():
        match = pattern.search(line)
        if match:
            when = round(float(match[1]) * 1e9)
            if start <= when <= end:
                samples.append((when, int(match[2]), int(match[3]), match[4]))
    if not samples:
        return {}
    with (output / "bear_counts.csv").open("w", newline="") as stream:
        writer = csv.writer(stream)
        writer.writerow(["elapsed_seconds", "alive", "in_camera_frustum", "phase"])
        for when, alive, visible, phase in samples:
            writer.writerow([f"{(when - start) / 1e9:.3f}", alive, visible, phase])
    windows = []
    for first, last in zip(samples, samples[1:]):
        duration = (last[0] - first[0]) / 1e9
        if first[2] == 8 and last[2] == 8 and 0.5 <= duration <= 2:
            count = bisect_left(timestamps, last[0]) - bisect_left(timestamps, first[0])
            windows.append((duration, count / duration))
    return {
        "peak_bears_in_camera_frustum": max(sample[2] for sample in samples),
        "adjacent_eight_bear_sample_pairs": len(windows),
        "seconds_bracketed_by_eight_bear_samples": round(sum(item[0] for item in windows), 3),
        "lowest_fps_between_eight_bear_samples": round(min(item[1] for item in windows), 2) if windows else None,
    }


@contextmanager
def recording(args, adb, shell):
    if args.timing_only:
        yield round(float(shell("cat /proc/uptime").split()[0]) * 1e9)
        return
    if args.scrcpy:
        path = args.output / "capture.mkv"
        command = [args.scrcpy, "--serial=" + args.device, "--no-playback", "--no-control",
                   "--time-limit=" + str(args.seconds + 2),
                   "--max-fps=30", "--video-bit-rate=5M", "--require-audio", "--record=" + str(path)]
        with (args.output / "recorder.log").open("w") as log:
            with subprocess.Popen(command, env={**os.environ, "ADB": args.adb}, stdout=log, stderr=log) as recorder:
                try:
                    deadline = time.monotonic() + 15
                    while not path.exists():
                        if recorder.poll() is not None or time.monotonic() >= deadline:
                            raise RuntimeError("Audio and video recorder failed to start. Inspect recorder.log.")
                        time.sleep(0.05)
                    yield round(float(shell("cat /proc/uptime").split()[0]) * 1e9)
                finally:
                    try:
                        recorder.wait(timeout=5)
                    except subprocess.TimeoutExpired:
                        recorder.kill()
                        recorder.wait()
                        raise RuntimeError("Android audio and video recorder did not finish. Inspect recorder.log.")
        return

    movie = "/sdcard/Download/bearicado-" + str(time.time_ns()) + ".mp4"
    command = f"cat /proc/uptime; exec screenrecord --bit-rate 5000000 --time-limit {args.seconds + 1} {movie}"
    with (args.output / "recorder.log").open("w") as log:
        with subprocess.Popen(adb + ["shell", command], stdout=subprocess.PIPE, stderr=log, text=True) as recorder:
            stamp = recorder.stdout.readline().split()
            if not stamp:
                raise RuntimeError("The Android recorder did not start.")
            yield round(float(stamp[0]) * 1e9)
            if recorder.wait(timeout=20):
                raise RuntimeError("Android screenrecord failed. Inspect recorder.log.")
    subprocess.run(adb + ["pull", movie, str(args.output / "capture.mp4")], check=True)
    shell("rm " + shlex.quote(movie))


def main():
    args = arguments()
    args.output.mkdir(parents=True, exist_ok=False)
    adb = [args.adb, "-s", args.device]

    def shell(command):
        return subprocess.check_output(adb + ["shell", command], text=True, timeout=12).strip()

    layer = active_layer(shell)
    refresh_ns, baseline = latency_sample(shell, layer)
    last_present = baseline[-1][0]
    start_host = time.monotonic()
    frames = {}
    gaps = []
    with recording(args, adb, shell) as start_device:
        end_device = start_device + args.seconds * 10**9
        deadline = time.monotonic() + args.seconds
        while True:
            _, current = latency_sample(shell, layer)
            if current:
                if len(current) >= 125 and current[0][0] > last_present:
                    gaps.append(round(time.monotonic() - start_host, 3))
                last_present = max(last_present, current[-1][0])
                for actual, desired, ready in current:
                    if start_device <= actual < end_device:
                        frames[actual] = (desired, ready)
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                break
            time.sleep(min(0.45, remaining))
    timestamps = sorted(frames)
    if len(timestamps) < 2:
        raise RuntimeError("No measurable game frames. The Android capture is available for inspection.")
    seconds = [0] * args.seconds
    lengths = []
    with (args.output / "frames.csv").open("w", newline="") as stream:
        writer = csv.writer(stream)
        writer.writerow(["elapsed_seconds", "present_ns", "desired_present_ns", "ready_ns", "interval_ms"])
        for index, actual in enumerate(timestamps):
            elapsed = (actual - start_device) / 1e9
            seconds[int(elapsed)] += 1
            delta = (actual - timestamps[index - 1]) / 1e6 if index else None
            writer.writerow([f"{elapsed:.6f}", actual, *frames[actual], "" if delta is None else f"{delta:.6f}"])
            if delta is not None:
                lengths.append(delta)
    with (args.output / "seconds.csv").open("w", newline="") as stream:
        writer = csv.writer(stream)
        writer.writerow(["start_second", "presented_frames"])
        writer.writerows(enumerate(seconds))
    summary = {
        "source": "Android SurfaceFlinger actual presentation timestamps for the game's SurfaceView",
        "recording": "none" if args.timing_only else ("scrcpy" if args.scrcpy else "Android screenrecord"),
        "device": args.device,
        "model": shell("getprop ro.product.model"),
        "hardware": shell("getprop ro.hardware"),
        "android_api": shell("getprop ro.build.version.sdk"),
        "display": shell("wm size"),
        "layer": layer,
        "device_start_uptime_ns": start_device,
        "recorded_window_seconds": args.seconds,
        "display_refresh_hz": round(1e9 / refresh_ns, 2),
        "presented_frames": len(frames),
        "mean_presented_fps": round(len(frames) / args.seconds, 2),
        "lowest_one_second_fps": min(seconds),
        "seconds_under_30_fps": sum(fps < 30 for fps in seconds),
        "p50_ms": percentile(lengths, 0.50),
        "p95_ms": percentile(lengths, 0.95),
        "p99_ms": percentile(lengths, 0.99),
        "longest_interval_ms": round(max(lengths), 3),
        "initial_wait_ms": round((timestamps[0] - start_device) / 1e6, 3),
        "time_after_last_frame_ms": round((end_device - timestamps[-1]) / 1e6, 3),
        "intervals_over_33_333_ms": sum(delta > 1000 / 30 for delta in lengths),
        "ring_buffer_overruns_at_seconds": gaps,
    }
    summary.update(benchmark_counts(adb, args.output, start_device, end_device, timestamps))
    (args.output / "summary.json").write_text(json.dumps(summary, indent=2) + "\n")
    print(json.dumps(summary, indent=2))


if __name__ == "__main__":
    main()
