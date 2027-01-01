"""Build a standalone Apple Silicon disk image from source and pinned assets."""
import argparse
import hashlib
from pathlib import Path
import shutil
import subprocess
import tempfile


def run(*args):
    subprocess.run(args, check=True)


def resources(src, res):
    h = hashlib.sha256()
    for f in sorted(src.rglob("*")):
        if f.is_symlink():
            raise ValueError("Unexpected symlink")
        if f.is_file() and f.name not in ["更新日志.txt", "CityPasses.txt"]:
            rel = f.relative_to(src)
            h.update(rel.as_posix().encode() + b"\0" + hashlib.sha256(f.read_bytes()).digest())
            (res / rel).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(f, res / rel)
    if h.hexdigest() != "4f5c395ae365a18f27abe8177d205f29f5c3d1970f1373515c2e5cb0f07c526f":
        raise ValueError("Unexpected resource digest")


def assets(image, mount, res):
    if image and image.is_dir():
        resources(image, res)
    else:
        if not image:
            image = mount.parent / "assets.dmg"
            run("curl", "-fL", "--retry", "2", "-o", image,
                "https://github.com/yikison/Gojo-World-Clock/releases/download/v4.2.5/Gojo-World-Clock-4.2.5-arm64.dmg")
        mount.mkdir()
        run("hdiutil", "attach", "-readonly", "-nobrowse", "-mountpoint", mount, image)
        try:
            resources(mount / "Gojo World Clock.app/Contents/Resources", res)
        finally:
            run("hdiutil", "detach", mount)
    passes = res / "Cinema/CityPasses.txt"
    metal = "\n".join(p.read_text() for p in sorted(Path("Sources/Cinema").glob("*.metal")))
    if not metal or not (res / "Cinema/Fleet.png").exists():
        raise SystemExit("Incomplete Metal sources or assets")
    passes.write_text(metal)
    shutil.copyfile("WorldUI.json", res / "WorldUI.json")
    iconset = mount.parent / "World.iconset"
    run("swift", "WorldIcon.swift", iconset)
    run("iconutil", "-c", "icns", iconset, "-o", res / "AppIcon.icns")
    log = res / "更新日志.txt"
    log.write_text("Gojo World Clock · 更新日志\n\n" + Path("CHANGELOG.md").read_text().replace("## ", ""))


def build(tmp, args):
    stage = tmp / "stage"
    app = stage / "Gojo World Clock.app"
    contents = app / "Contents"
    binary = contents / "MacOS/BrazilClock"
    binary.parent.mkdir(parents=True)
    shutil.copyfile("Info.plist", contents / "Info.plist")
    assets(args.assets, tmp / "mount", contents / "Resources")
    archive = args.out / "sparkle.zip"
    digest = "0510ce38ba0f7404ea1898c90eb6126990f995fca74e6d0e6145651e5896fa68"
    if not archive.exists():
        run("curl", "-fsSL", "https://github.com/sparkle-project/Sparkle/releases/download/2.11.2/Sparkle-for-Swift-Package-Manager.zip", "-o", archive)
    if hashlib.sha256(archive.read_bytes()).hexdigest() != digest:
        raise ValueError("Unexpected Sparkle archive")
    sp = tmp / "sparkle"
    run("ditto", "-x", "-k", archive, sp)
    frameworks = contents / "Frameworks"
    frameworks.mkdir()
    run("ditto", sp / "Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework", frameworks / "Sparkle.framework")
    shutil.copyfile(sp / "LICENSE", contents / "Resources/Sparkle-LICENSE.txt")
    entry = Path("Sources/BrazilClock.swift")
    main = tmp / "main.swift"
    shutil.copyfile(entry, main)
    sources = sorted(set(Path("Sources").glob("*.swift")) - {entry})
    run("xcrun", "swiftc", "-O", "-j", "2", "-target", "arm64-apple-macosx15.0",
        main, *sources, "AppUpdater.swift", "-o", binary, "-framework", "Cocoa",
        "-F", frameworks, "-framework", "Sparkle", "-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks",
        "-module-cache-path", args.out / "module-cache")
    run("codesign", "--force", "--sign", "-", app)
    run("codesign", "--verify", "--deep", "--strict", app)
    (stage / "Applications").symlink_to("/Applications")
    run("hdiutil", "create", "-fs", "HFS+", "-format", "UDZO", "-volname", "Gojo World Clock",
        "-srcfolder", stage, args.out / "Gojo-World-Clock-4.2.21-arm64.dmg")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--assets", type=Path, help="Local Gojo World Clock 4.2.5 arm64 DMG")
    parser.add_argument("--out", type=Path, default=Path("build"))
    options = parser.parse_args()
    options.out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=options.out) as work:
        build(Path(work), options)
