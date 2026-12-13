"""Verify a signed APK and compare its complete game payload to the current Godot export."""

import argparse
import hashlib
import os
import re
import subprocess
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / "android/app/build"


def verify(apk, sdk):
    tools = sdk / "build-tools/36.0.0"
    game = ROOT / "game/project.godot"
    match = re.search(r'^config/version="(\d+\.\d+\.\d+)"$', game.read_text(), re.M)
    if not match:
        raise SystemExit("Expected a numeric game version in project.godot")
    version = match[1]
    major, minor, patch = map(int, version.split("."))
    code = major * 1_000_000 + minor * 1_000 + patch
    info = subprocess.check_output([tools / "aapt", "dump", "badging", apk], text=True)
    for check in (
        "package: name='com.bearricade.app'",
        f"versionName='{version}'",
        f"versionCode='{code}'",
        "launchable-activity: name='com.bearricade.app.MainActivity'",
        "native-code: 'arm64-v8a'",
    ):
        if check not in info:
            raise SystemExit(f"Missing APK metadata {check}")
    print(info.splitlines()[0], flush=True)
    subprocess.run([tools / "zipalign", "-c", "-P", "16", "4", apk], check=True)
    subprocess.run([tools / "apksigner", "verify", "--verbose", apk], check=True)
    with ZipFile(BUILD / "godot/game.zip") as source, ZipFile(apk) as packaged:
        files = [name for name in source.namelist() if not name.endswith("/")]
        assets = [name[7:] for name in packaged.namelist() if name.startswith("assets/") and not name.endswith("/")]
        geometry = BUILD / "godot/geometry.res"
        if "geometry.res" not in assets or packaged.read("assets/geometry.res") != geometry.read_bytes():
            raise SystemExit("APK geometry differs from the build")
        assets.remove("geometry.res")
        # Android Gradle adds these runtime optimization profiles to release APKs.
        profiles = {"dexopt/baseline.prof": b"pro\x00", "dexopt/baseline.profm": b"prm\x00"}
        for name, magic in profiles.items():
            if name in assets and name not in files:
                if not packaged.read("assets/" + name).startswith(magic):
                    raise SystemExit(f"Invalid Android baseline profile {name}")
                assets.remove(name)
        if sorted(files) != sorted(assets):
            raise SystemExit(f"APK asset list differs from export {sorted(set(files) ^ set(assets))}")
        for name in ["project.binary", "outpost/island.gdc", "world/territories.json", "world/winter_routes.json", "world/deeds.json", "platform/registry.gdc"]:
            if name not in files:
                raise SystemExit(f"Missing game asset {name}")
        for name in files:
            if name.startswith("tests/"):
                raise SystemExit(f"Test resource in play build {name}")
            if source.read(name) != packaged.read("assets/" + name):
                raise SystemExit(f"Content mismatch {name}")
        print(f"Verified {len(files)} game assets in the signed APK")
    with apk.open("rb") as handle:
        print("SHA256", hashlib.file_digest(handle, "sha256").hexdigest())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apk", type=Path, default=BUILD / "outputs/apk/debug/app-debug.apk")
    parser.add_argument("--sdk", type=Path, default=os.environ.get("ANDROID_HOME"))
    args = parser.parse_args()
    if not args.sdk:
        parser.error("Set ANDROID_HOME or pass --sdk")
    verify(args.apk, args.sdk)
