"""Check the ARMv7 public preview against the freshly built World assets."""

import hashlib
import json
from pathlib import Path
import sys
from zipfile import ZipFile


def check(path: Path) -> None:
    root = Path(__file__).resolve().parents[2]
    manifest = (root / "build/world/assets/world/manifest.json").read_bytes()
    files = json.loads(manifest)["files"]
    with ZipFile(path) as apk:
        names = apk.namelist()
        if apk.read("assets/world/manifest.json") != manifest:
            raise ValueError("APK contains a stale World build")
        for name, digest in files.items():
            key = "assets/world/" + name
            if names.count(key) != 1 or hashlib.sha256(apk.read(key)).hexdigest() != digest:
                raise ValueError(f"Invalid World asset {name}")
        abis = {x.split("/")[1] for x in names if x.startswith("lib/")}
        if abis != {"armeabi-v7a"}:
            raise ValueError(f"Expected ARMv7 preview, got {abis}")
        for name in [
            "lib/armeabi-v7a/libapp.so",
            "lib/armeabi-v7a/libflutter.so",
            "assets/vosk-model-small-ja-0.22/am/final.mdl",
        ]:
            if apk.getinfo(name).file_size == 0:
                raise ValueError(f"Empty asset {name}")
        if any(n.endswith((".pcm", "bunly_dialog_cinema.mp3")) for n in names):
            raise ValueError("Local voice sample in public preview")
    print(f"PASS {len(files)} World files + manifest, ARMv7, Japanese voice pack")


if __name__ == "__main__":
    check(Path(sys.argv[1]))
