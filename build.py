"""Package the playable Lua source for Fluffy Mod Manager."""
from pathlib import Path
import sys
import zipfile

ROOT = Path(__file__).resolve().parent
VERSION = "1.0"
SOURCE = ROOT / "src" / f"lore_accurate_wesker_v{VERSION}.lua"
TEMPLATE = ROOT / "docs" / "modinfo.ini"
DESCRIPTIONS = {
    "Standard": "Automatically extends Wesker's melee range in Mercenaries. Adjustable from 10 to 100 m. Long dashes can miss.",
    "Debug": "Developer edition with manual range controls, experimental melee settings and attack traces. Starts disabled.",
}


def standard_source(source):
    """Keep the original directly runnable as Debug, and only ship shared code in Standard."""
    lines = []
    debug = False
    for line in source.splitlines(keepends=True):
        if line.strip() == "-- BEGIN DEBUG":
            if debug:
                raise ValueError("Nested debug block")
            debug = True
        elif line.strip() == "-- END DEBUG":
            if not debug:
                raise ValueError("Unmatched end of debug block")
            debug = False
        elif not debug:
            lines.append(line)
    if debug or len(lines) == len(source.splitlines()):
        raise ValueError("Unclosed or missing debug block")
    return "".join(lines).encode()


def modinfo(name, version, description):
    values = {
        "name": name,
        "version": version,
        "author": "User19576",
        "description": description + " Requires REFramework. Enable only one edition.",
        "screenshot": "",
    }
    keys = [line.partition("=")[0] for line in TEMPLATE.read_text(encoding="utf-8-sig").splitlines()]
    if keys != list(values):
        raise ValueError("Unexpected modinfo.ini template fields")
    return "".join(f"{key}={values[key]}\r\n" for key in keys).encode()


def build(output):
    original = SOURCE.read_bytes()
    license_text = (ROOT / "LICENSE").read_bytes()
    source = original.decode()
    if f'local version = "{VERSION}"' not in source.splitlines():
        raise ValueError(f"{SOURCE.name} must declare version {VERSION}")
    output.mkdir(parents=True, exist_ok=True)
    for edition, description in DESCRIPTIONS.items():
        name = f"Lore Accurate Wesker - {edition}"
        path = output / f"{name} v{VERSION}.zip"
        files = {
            "LICENSE": license_text,
            "modinfo.ini": modinfo(name, VERSION, description),
            f"reframework/autorun/{SOURCE.name}": original if edition == "Debug" else standard_source(source),
        }
        with zipfile.ZipFile(path, "w") as archive:
            for filename, payload in files.items():
                archive.writestr(zipfile.ZipInfo(filename), payload, compress_type=zipfile.ZIP_DEFLATED)
        print(path)


if __name__ == "__main__":
    build(Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "packages" / f"v{VERSION}")
