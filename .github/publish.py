"""Ship the Forever addon only. No dependencies beyond Python 3 and GitHub CLI."""
import hashlib
import http.client
import json
import os
from pathlib import Path
import re
import secrets
import subprocess
import sys
import zipfile

PROJECT = 1894013
BUILD = "1.60.1"
FILES = (
    "Compatibility.lua", "Controls.lua", "Core.lua", "Display.lua", "Editor.lua",
    "Import.lua", "Inventory.lua", "Main.lua", "RuneGrip.tga", "RuneGrip.toc", "Targeting.lua",
)


def version():
    toc = Path("RuneGrip.toc").read_text(encoding="utf-8-sig")
    match = re.search(r"^## Version: ([0-9]+\.[0-9]+\.[0-9]+)$", toc, re.M)
    if not match or "WoW Forever" not in toc:
        raise SystemExit("Expected the stable RuneGrip Forever TOC.")
    major, minor, patch = map(int, BUILD.split("."))
    interface = str(major * 10000 + minor * 100 + patch)
    if not re.search(r"^## Interface: .*\b" + interface + r"\b", toc, re.M):
        raise SystemExit("CurseForge build is missing from the TOC.")
    if {s.strip() for s in toc.splitlines() if s.strip() and not s.startswith("#")} != {
        s for s in FILES if s.endswith(".lua")
    }:
        raise SystemExit("Review the package file list after changing the TOC.")
    return match[1]


def verify(archive):
    with zipfile.ZipFile(archive) as z:
        if sorted(z.namelist()) != sorted("RuneGrip/" + f for f in FILES):
            raise SystemExit("Unexpected ZIP layout, duplicate or unlisted file.")
        for name in FILES:
            entry = z.getinfo("RuneGrip/" + name)
            source = Path(name)
            if source.is_symlink() or entry.file_size != source.stat().st_size or (
                entry.external_attr >> 28 == 10 or z.read(entry) != source.read_bytes()
            ):
                raise SystemExit("ZIP differs from the release commit: " + name)
    print(archive, "SHA-256", hashlib.sha256(archive.read_bytes()).hexdigest())


def package(archive):
    with zipfile.ZipFile(archive, "x", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for name in FILES:
            z.writestr(zipfile.ZipInfo("RuneGrip/" + name), Path(name).read_bytes(),
                       compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
    verify(archive)


def github(v, archive):
    tag = "v" + v
    if os.environ["GITHUB_EVENT_NAME"] == "release":
        if os.environ["GITHUB_REF"] != "refs/tags/" + tag:
            raise SystemExit("Release tag differs from the TOC.")
        return
    if Path("PUBLISH.txt").read_text().strip() != tag:
        raise SystemExit("PUBLISH.txt must contain the matching vX.Y.Z tag.")
    header, _, body = Path("CHANGELOG.md").read_text(encoding="utf-8").partition("\n")
    notes = body.split("\n# ", 1)[0].strip()
    if header.strip() != "# RuneGrip " + v or not notes:
        raise SystemExit("Start CHANGELOG.md with the current version and notes.")
    package(archive)
    subprocess.run(["gh", "release", "create", tag, str(archive), "--repo", os.environ["GITHUB_REPOSITORY"],
                    "--target", os.environ["GITHUB_SHA"], "--title", "RuneGrip " + v,
                    "--notes-file", "-"], input=notes, text=True, check=True)


def download(v, archive):
    tag = "v" + v
    repo = os.environ["GITHUB_REPOSITORY"]
    info = json.loads(subprocess.check_output([
        "gh", "release", "view", tag, "--repo", repo, "--json", "tagName,isDraft,isPrerelease,body"
    ]))
    if info["tagName"] != tag or info["isDraft"] or info["isPrerelease"] or not info["body"].strip():
        raise SystemExit("Expected a published stable release with notes.")
    subprocess.run(["gh", "release", "download", tag, "--repo", repo, "--pattern", archive.name], check=True)
    verify(archive)
    Path("notes.md").write_text(info["body"], encoding="utf-8")


def request(route, data=None, boundary=None):
    token = os.environ.get("CF_API_TOKEN")
    if not token:
        raise SystemExit("Set the CF_API_TOKEN Actions secret.")
    headers = {"X-Api-Token": token, "User-Agent": "Zorewin-RuneGrip-Releases"}
    if data:
        headers["Content-Type"] = "multipart/form-data; boundary=" + boundary
    conn = http.client.HTTPSConnection("wow.curseforge.com", timeout=60)
    try:
        conn.request("POST" if data else "GET", "/api/" + route, data, headers)
        response = conn.getresponse()
        if not 200 <= response.status < 300:
            raise SystemExit(f"CurseForge HTTP {response.status}. Check the file list before retrying.")
        return json.loads(response.read())
    finally:
        conn.close()


def upload(v, archive):
    verify(archive)
    ids = [row["id"] for row in request("game/versions") if row["name"] == BUILD]
    if len(ids) != 1 or not isinstance(ids[0], int):
        raise SystemExit("Could not uniquely resolve the WoW Forever version.")
    metadata = dict(changelog=Path("notes.md").read_text(encoding="utf-8"), changelogType="markdown",
                    displayName="RuneGrip " + v, releaseType="release", gameVersions=ids)
    boundary = secrets.token_hex(24)
    prefix = (f'--{boundary}\r\nContent-Disposition: form-data; name="metadata"\r\n'
              f'Content-Type: application/json\r\n\r\n{json.dumps(metadata)}\r\n'
              f'--{boundary}\r\nContent-Disposition: form-data; name="file"; filename="{archive.name}"\r\n'
              'Content-Type: application/zip\r\n\r\n')
    data = prefix.encode() + archive.read_bytes() + f"\r\n--{boundary}--\r\n".encode()
    file_id = int(request(f"projects/{PROJECT}/upload-file", data, boundary)["id"])
    print(f"Submitted CurseForge file {file_id} for project {PROJECT}.")


if __name__ == "__main__":
    v = version()
    archive = Path(f"RuneGrip-{v}.zip")
    if sys.argv[1] == "test":
        package(archive)
    else:
        {"github": github, "download": download, "upload": upload}[sys.argv[1]](v, archive)
