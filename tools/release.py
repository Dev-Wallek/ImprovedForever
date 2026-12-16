"""Release helpers, run by the GitHub workflow (.github/workflows/release.yml)
on every addon tag (Wheel-v0.6.1, Core-v0.7.0, Junk-v0.7.0-beta1...). Python
standard library only.

    python tools/release.py check Wheel-v0.6.1   the tag matches that addon's TOC version
    python tools/release.py notes Wheel-v0.6.1   its CHANGELOG section ('## Wheel 0.6.1')
    python tools/release.py changed              the addons touched since their last tag

Each addon is versioned and released on its own: the tag is <Name>-v<version>,
<Name> being its folder without the 'ImprovedForever_' prefix (Core for the
ImprovedForever folder: Core, Controller, Wheel, QuestTracker...).
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ADDON = "ImprovedForever"


def toc_field(name, folder=ADDON):
    toc = (ROOT / folder / f"{folder}.toc").read_text(encoding="utf-8")
    match = re.search(rf"^## {re.escape(name)}:\s*(.+?)\s*$", toc, re.M)
    return match and match.group(1)


def version(folder=ADDON):
    return toc_field("Version", folder)


def module_versions():
    """Each addon folder's TOC version: {folder: version}"""
    found = {}
    for toc in sorted(ROOT.glob(f"{ADDON}*/{ADDON}*.toc")):
        match = re.search(r"^## Version:\s*(\S+)", toc.read_text(encoding="utf-8"), re.M)
        found[toc.parent.name] = match and match.group(1)
    return found


def short(folder):
    """The addon's name in tags and the changelog: Core, Wheel, QuestTracker..."""
    return "Core" if folder == ADDON else folder[len(ADDON):].lstrip("_")


def parse_tag(tag):
    """(folder, version) of an addon tag like Wheel-v0.6.1"""
    match = re.fullmatch(r"([A-Za-z]+)-v(\d.*)", tag or "")
    if not match:
        sys.exit(f"'{tag}' isn't an addon tag (<Name>-v<version>, e.g. Wheel-v0.6.1)")
    name, ver = match.groups()
    for folder in module_versions():
        if short(folder).lower() == name.lower():
            return folder, ver
    sys.exit(f"No addon named {name}: " + ", ".join(short(f) for f in module_versions()))


def notes(folder, ver):
    """The CHANGELOG section '## <Name> <version>' of an addon, without its title."""
    text = (ROOT / "CHANGELOG.md").read_text(encoding="utf-8")
    title = f"{short(folder)} {ver}"
    match = re.search(rf"^## {re.escape(title)}(?=\s|$).*?$\n(.*?)(?=^## |\Z)", text, re.M | re.S)
    if not match:
        sys.exit(f"CHANGELOG.md has no '## {title}' section")
    return match.group(1).strip() + "\n"


def changed():
    """Print each addon with commits since its last tag (or never tagged)"""
    import subprocess

    def git(*args):
        return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True).stdout.strip()

    for folder, ver in module_versions().items():
        tag = f"{short(folder)}-v{ver}"
        if not git("tag", "-l", tag) and git("tag", "-l", f"v{ver}"):
            tag = f"v{ver}"                  # before the per-addon tags: one tag for all
        if git("tag", "-l", tag):
            files = git("diff", "--name-only", tag, "HEAD", "--", folder)
            state = f"{len(files.splitlines())} files changed since {tag}" if files else "unchanged"
        else:
            state = f"no tag {tag} yet"
        print(f"{short(folder):<13} {ver:<10} {state}")


def main():
    command = sys.argv[1] if len(sys.argv) > 1 else ""
    arg = sys.argv[2] if len(sys.argv) > 2 else ""
    if command == "check":
        folder, ver = parse_tag(arg)
        if version(folder) != ver:
            sys.exit(f"The tag {arg} doesn't match {folder}'s TOC version {version(folder)} (expected {short(folder)}-v{version(folder)})")
        notes(folder, ver)
        print(f"{folder} {ver}: ok")
    elif command == "notes":
        folder, ver = parse_tag(arg)
        sys.stdout.write(notes(folder, ver))
    elif command == "changed":
        changed()
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
