"""Local game build inventory. Reads the working tree without consulting index hashes."""
from datetime import datetime, timezone
from functools import lru_cache
import hashlib
import json
from pathlib import Path
import subprocess
from threading import Lock

ROOT = Path(__file__).resolve().parents[1]
STATE = ROOT / ".local" / "studio-builds.json"
LOCK = Lock()
CONFIG = {"data/studio.json", "data/tuning.json", "data/tuning_ext.json"}
TEXT = (".gd", ".godot", ".tscn", ".tres", ".cfg", ".gdshader", ".svg", ".json", ".txt")
GROUPS = ("UI", "Voice", "SFX", "Weapons", "Augments", "Enemies", "World", "Gameplay", "Art")


def _git(*args, data=None):
    return subprocess.run(["git", "-c", "safe.directory=" + ROOT.as_posix(), *args], cwd=ROOT, input=data, stdout=subprocess.PIPE,
                          check=True, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0)).stdout


def _runtime(path):
    return not (path.startswith(("audio/studio/", "addons/", "tests/", ".godot/", ".")) or
                path.endswith((".import", ".uid", ".tmp", ".md", ".bak")) or
                path == "export_presets.cfg")


def _group(path):
    if path in ("autoload/pad.gd","ui/menu/controller_page.gd"):
        return "UI"
    if path.startswith(("audio/voice/", "systems/aura_quips", "systems/hype_announcer",
                        "ui/opening_briefing", "data/announcer")):
        return "Voice"
    if path.startswith(("audio/", "sfx/")):
        return "SFX"
    if path.startswith(("upgrades/", "data/upgrades", "ui/augment", "world/augment")):
        return "Augments"
    if path.startswith(("ui/", "autoload/settings")):
        return "UI"
    if path.startswith(("weapons/", "systems/melee", "enemies/enemy_fire")):
        return "Weapons"
    if path.startswith("enemies/"):
        return "Enemies"
    if path.startswith(("world/", "data/stunts")):
        return "World"
    if path.startswith("art/"):
        return "Art"
    return "Gameplay"


def _config_group(key):
    if key in ("controller", "hud", "medals", "spinner", "ui"):
        return "UI"
    if key in ("voice", "announcer"):
        return "Voice"
    if key in ("mix", "sounds", "explosions"):
        return "SFX"
    if key in ("m60", "melee", "enemy_fire", "grenade_launcher", "ak", "pistol"):
        return "Weapons"
    if key in ("captain", "boss", "ragdoll", "henchman"):
        return "Enemies"
    if key in ("world", "sections", "props", "spawn_doors", "traps", "breach_door", "science_props"):
        return "World"
    return "Gameplay"


def _digest(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def _record(groups, path, data):
    if path in CONFIG:
        try:
            config = json.loads(data)
        except ValueError:
            config = None
        if isinstance(config, dict):
            for key, value in config.items():
                group = _config_group(key)
                if path == "data/studio.json" and isinstance(value, dict):
                    for field, setting in value.items():
                        target = _group(field.removeprefix("res://")) if key == "sounds" else group
                        groups[target][f"{path} / {key}.{field}"] = _digest(setting)
                else:
                    groups[group][f"{path} / {key}"] = _digest(value)
            return
    if path.endswith(TEXT):
        data = data.replace(b"\r\n", b"\n")
    groups[_group(path)][path] = hashlib.sha256(data).hexdigest()


@lru_cache(maxsize=2)
def _baseline(ref):
    files = {}
    for row in _git("ls-tree", "-rz", ref, "--", "godot/").split(b"\0"):
        if not row:
            continue
        meta, raw = row.split(b"\t", 1)
        path = raw.decode().removeprefix("godot/")
        if _runtime(path):
            files[path] = meta.split()[2]
    # Batch-read the baseline to normalize CRLF and split tuning by subsystem.
    blobs = _git("cat-file", "--batch", data=b"\n".join(files.values()) + b"\n")
    offset = 0
    groups = {g: {} for g in GROUPS}
    for path in files:
        end = blobs.index(b"\n", offset)
        size = int(blobs[offset:end].split()[-1])
        _record(groups, path, blobs[end+1:end+1+size])
        offset = end + size + 2
    history = []
    for line in _git("log", "-12", "--format=%h%x09%cs%x09%s", ref, "--", "godot/").decode().splitlines():
        sha, date, subject = line.split("\t", 2)
        history.append(dict(build=sha, date=date, changes=[subject]))
    return set(files), groups, history


def _working(paths):
    paths = paths.union(p.decode().removeprefix("godot/") for p in
                        _git("ls-files", "-z", "--cached", "--others", "--exclude-standard",
                             "--", "godot/").split(b"\0") if p)
    groups = {g: {} for g in GROUPS}
    for path in sorted(paths):
        file = ROOT / "godot" / path
        if _runtime(path) and file.is_file() and not file.is_symlink():
            _record(groups, path, file.read_bytes())
    return groups


def _changes(before, after):
    for key in sorted(before.keys() | after.keys()):
        if before.get(key) != after.get(key):
            action = "Added" if key not in before else "Removed" if key not in after else "Changed"
            yield f"{action} {key}"


def inspect_build():
    """Record a new observation only when runtime content changes."""
    with LOCK:
        head = _git("rev-parse", "HEAD").decode().strip()
        origin = _git("rev-parse", "origin/main").decode().strip()
        paths, base, commits = _baseline(origin)
        current = _working(paths)
        build = _digest(current)[:12]
        try:
            state = json.loads(STATE.read_text(encoding="utf8"))
        except (FileNotFoundError, ValueError):
            state = {}
        now = datetime.now(timezone.utc).isoformat(timespec="seconds")
        dates = state.get("dates", {})
        previous = state.get("files", base)
        local = state.get("history", [])
        components, delta = [], []
        for name, files in current.items():
            changes = list(_changes(base[name], files))
            updates = list(_changes(previous.get(name, {}), files))
            if updates or name not in dates:
                dates[name] = now if changes else commits[0]["date"]
            delta.extend(f"{name} · {entry}" for entry in updates)
            summary = f"{len(changes)} differences from origin/main" if changes else "Matches origin/main"
            if len(changes) == 1:
                summary = "1 difference from origin/main"
            components.append(dict(name=name, version=_digest(files)[:10], summary=summary,
                                   changes=changes, date=dates[name]))
        if delta:
            local = [dict(build=build, date=now, changes=delta), *local[:39]]
        revisions = state.get("revisions", {})
        for component in components:
            name = component["name"]
            versions = revisions.setdefault(name, [_digest(base[name])[:10]])
            if component["version"] not in versions:
                versions.append(component["version"])
            component["revision"] = "1." + str(versions.index(component["version"]))
            for entry in local:
                changes = [line.split(" \u00b7 ", 1)[1] for line in entry["changes"]
                           if line.startswith(name + " \u00b7 ")]
                if changes:
                    component["last"] = changes[0] + (f" (+{len(changes)-1})" if len(changes)>1 else "")
                    break
            else:
                component["last"] = "Reference build"
        if current != state.get("files") or "revisions" not in state:
            STATE.parent.mkdir(exist_ok=True)
            temp = STATE.with_suffix(".tmp")
            temp.write_text(json.dumps(dict(files=current, history=local, dates=dates, revisions=revisions)), encoding="utf8")
            temp.replace(STATE)
        return dict(root=str(ROOT), head=head[:7], origin=origin[:7], build=build,
                    components=components, history=local + commits)
