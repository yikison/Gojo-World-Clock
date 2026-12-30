"""Build a standalone Apple Silicon disk image from source and pinned assets."""
import argparse
import hashlib
from pathlib import Path
import shutil
import subprocess
import tempfile


def run(*args):
    subprocess.run(args, check=True)


def assets(image, mount, res):
    if not image:
        image = mount.parent / "assets.dmg"
        run("curl", "-fL", "--retry", "2", "-o", image,
            "https://github.com/yikison/Gojo-World-Clock/releases/download/v4.0.0/Gojo-World-Clock-4.0.0-arm64.dmg")
    if hashlib.sha256(image.read_bytes()).hexdigest() != "4a3bbda50aaad7282fbabe4a8d43bfb8a87d326d99b8215c15cf5322b6cae2ae":
        raise SystemExit("Unexpected 4.0.0 resource image SHA-256")
    mount.mkdir()
    run("hdiutil", "attach", "-readonly", "-nobrowse", "-mountpoint", mount, image)
    try:
        shutil.copytree(mount / "Gojo World Clock.app/Contents/Resources", res)
    finally:
        run("hdiutil", "detach", mount)
    passes = res / "Cinema/CityPasses.txt"
    metal = "\n".join(p.read_text() for p in sorted(Path("Sources/Cinema").glob("*.metal")))
    if not metal or not (res / "Cinema/Fleet.png").exists():
        raise SystemExit("Incomplete Metal sources or assets")
    passes.write_text(metal)
    log = res / "更新日志.txt"
    title, entries = log.read_text().split("\n", 1)
    log.write_text(title + "\n\n" + Path("CHANGELOG.md").read_text().removeprefix("## ") + entries)


def build(tmp, args):
    stage = tmp / "stage"
    app = stage / "Gojo World Clock.app"
    contents = app / "Contents"
    binary = contents / "MacOS/BrazilClock"
    binary.parent.mkdir(parents=True)
    shutil.copyfile("Info.plist", contents / "Info.plist")
    assets(args.assets, tmp / "mount", contents / "Resources")
    entry = Path("Sources/BrazilClock.swift")
    main = tmp / "main.swift"
    shutil.copyfile(entry, main)
    sources = sorted(set(Path("Sources").glob("*.swift")) - {entry})
    run("xcrun", "swiftc", "-O", "-j", "2", "-target", "arm64-apple-macosx15.0",
        main, *sources, "AppUpdater.swift", "-o", binary, "-framework", "Cocoa",
        "-module-cache-path", args.out / "module-cache")
    run("codesign", "--force", "--sign", "-", app)
    run("codesign", "--verify", "--deep", "--strict", app)
    (stage / "Applications").symlink_to("/Applications")
    run("hdiutil", "create", "-fs", "HFS+", "-format", "UDZO", "-volname", "Gojo World Clock",
        "-srcfolder", stage, args.out / "Gojo-World-Clock-4.1.0-arm64.dmg")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--assets", type=Path, help="Local Gojo World Clock 4.0.0 arm64 DMG")
    parser.add_argument("--out", type=Path, default=Path("build"))
    options = parser.parse_args()
    options.out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=options.out) as work:
        build(Path(work), options)
