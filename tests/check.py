"""Verify the exact Fluffy artifacts and execute their Lua callbacks offline."""
from pathlib import Path
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = "reframework/autorun/lore_accurate_wesker_v1.0.lua"


def verify(folder):
    for edition in ("Standard", "Debug"):
        name = f"Lore Accurate Wesker - {edition}"
        archive = folder / f"{name} v1.0.zip"
        with zipfile.ZipFile(archive) as package:
            assert package.testzip() is None
            assert sorted(package.namelist()) == ["LICENSE", "modinfo.ini", SCRIPT]
            assert package.read("LICENSE") == (ROOT / "LICENSE").read_bytes()
            fields = package.read("modinfo.ini").decode().splitlines()
            assert [line.partition("=")[0] for line in fields] == [
                "name", "version", "author", "description", "screenshot"
            ]
            info = dict(line.split("=", 1) for line in fields)
            assert info["name"] == name and info["version"] == "1.0"
            assert info["author"] == "User19576" and info["screenshot"] == ""
            assert "REFramework" in info["description"]
            payload = package.read(SCRIPT)
            if edition == "Standard":
                for token in (b"registerRequestSet", b"EndPhysics", b"onHitAttack", b"set_Sphere"):
                    assert token not in payload, token
            else:
                assert payload == (ROOT / "src" / Path(SCRIPT).name).read_bytes()
            with tempfile.TemporaryDirectory() as location:
                script = package.extract(SCRIPT, location)
                subprocess.run(["luac", "-p", script], check=True)
                subprocess.run(["lua", "tests/test_editions.lua", script, edition.lower()], cwd=ROOT, check=True)
                if edition == "Debug":
                    subprocess.run(["lua", "tests/test_melee_reach.lua", script], cwd=ROOT, check=True)


if __name__ == "__main__":
    if len(sys.argv) > 1:
        verify(Path(sys.argv[1]))
    else:
        with tempfile.TemporaryDirectory() as directory:
            subprocess.run([sys.executable, "build.py", directory], cwd=ROOT, check=True)
            verify(Path(directory))
    print("Both Fluffy packages passed metadata, content, syntax and callback checks.")
