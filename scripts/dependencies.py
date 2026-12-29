"""Fetch pinned sources and XCFrameworks for the local Swift packages."""
import concurrent.futures
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
vendor = root / "Vendor"
vendor.mkdir(exist_ok=True)
pins = json.loads((root / "Upstream-Package.resolved").read_text())["pins"]
checksums = json.loads((root / "scripts/checksums.json").read_text())
binary = {
    "sparkle": ("Sparkle", "https://github.com/sparkle-project/Sparkle/releases/download/2.8.0/Sparkle-for-Swift-Package-Manager.zip"),
    "lottie-spm": ("Lottie", "https://github.com/airbnb/lottie-ios/releases/download/4.5.2/Lottie.xcframework.zip"),
}

def install(pin):
    name = pin["identity"]
    if name not in checksums:
        return
    dest = vendor / name
    if (dest / "Package.swift").is_file():
        return
    if name in binary:
        product, url = binary[name]
    else:
        repo = pin["location"].split("github.com/")[-1].removesuffix(".git")
        url = f"https://codeload.github.com/{repo}/tar.gz/{pin['state']['revision']}"
    with tempfile.TemporaryDirectory(dir=vendor) as temp:
        folder = Path(temp) / "package"
        folder.mkdir()
        archive = Path(temp) / ("asset.zip" if name in binary else "source.tgz")
        print(f"Fetching {name} {pin['state']['version']}", flush=True)
        subprocess.run(["curl", "-fsSL", "--proto", "=https", "--retry", "3",
                        "--max-time", "360", url, "-o", archive], check=True)
        if hashlib.sha256(archive.read_bytes()).hexdigest() != checksums[name]:
            raise ValueError(f"{name}: checksum mismatch")
        if name in binary:
            subprocess.run(["ditto", "-xk", archive, folder], check=True)
            (folder / "Package.swift").write_text(f'''// swift-tools-version:5.9
import PackageDescription
let package = Package(name: "{product}", platforms: [.macOS(.v12)], products: [.library(name: "{product}", targets: ["{product}"])], targets: [.binaryTarget(name: "{product}", path: "{product}.xcframework")])
''')
        else:
            subprocess.run(["tar", "-xzf", archive, "--strip-components=1", "-C", folder], check=True)
            if name == "defaults":
                # Use the main library only. The app does not import DefaultsMacros.
                (folder / "Package.swift").write_text('''// swift-tools-version:5.11
import PackageDescription
let package = Package(name:"Defaults",platforms:[.macOS(.v11)],products:[.library(name:"Defaults",targets:["Defaults"])],targets:[.target(name:"Defaults",resources:[.copy("PrivacyInfo.xcprivacy")])])
''')
        folder.rename(dest)

if __name__ == "__main__":
    with concurrent.futures.ThreadPoolExecutor(max_workers=5) as pool:
        list(pool.map(install, pins))
