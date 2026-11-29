"""Read the signed-in Antigravity CLI's own quota report, without handling OAuth."""

import json
import os
import re
import subprocess
import tempfile
from dataclasses import dataclass
from datetime import datetime
from pathlib import Path


class UsageUnavailable(RuntimeError):
    pass


@dataclass(frozen=True)
class Window:
    period: str
    remaining: float
    resets_at: datetime | None


@dataclass(frozen=True)
class ModelQuota:
    label: str
    windows: tuple[Window, ...]
    members: tuple[str, ...] = ()


def shared_quota_tooltip(quotas):
    members = {s.casefold() for q in quotas if q.label == "Gemini" for s in q.members}
    separate = {q.label.casefold() for q in quotas if q.label != "Gemini"}
    names = [s for s in ("Neon", "Carbon", "Argon", "Hydrogen")
             if f"gemini 4 {s.casefold()}" in members and s.casefold() not in separate]
    return "Shared quota: " + " · ".join(names) if names else None


def _reset(value):
    if isinstance(value, str):
        try:
            dt = datetime.fromisoformat(value.replace("Z", "+00:00"))
            return dt if dt.tzinfo is not None else None
        except ValueError:
            pass
    return None


def parse_report(data):
    unavailable = "Gemini did not return a usable quota report."
    if not isinstance(data, dict) or data.get("status") != "SUCCESS":
        raise UsageUnavailable(unavailable)
    command = data.get("command")
    if not isinstance(command, dict) or command.get("name") != "usage":
        raise UsageUnavailable(unavailable)
    payload = command.get("data")
    groups = payload.get("groups") if isinstance(payload, dict) else None
    if not isinstance(groups, list):
        raise UsageUnavailable(unavailable)

    windows = {"Gemini": {}}
    members = {}
    for group in groups:
        if not isinstance(group, dict) or not isinstance(group.get("buckets"), list):
            continue
        name = group.get("displayName") or group.get("display_name")
        named = name.removeprefix("Gemini 4 ") if isinstance(name, str) and name.startswith("Gemini 4 ") else None
        for bucket in group["buckets"]:
            if not isinstance(bucket, dict):
                continue
            key = bucket.get("id", bucket.get("bucketId"))
            if not isinstance(key, str) or key.startswith("3p-"):
                continue
            main = key in ("gemini-5h", "gemini-weekly")
            match = re.fullmatch(r"gemini-([a-z0-9]+(?:-[a-z0-9]+)*?)(?:-wtu)?-(?:5h|weekly)", key)
            label = "Gemini" if main else (named or (match[1].title() if match else None))
            if label is None:
                continue
            if bucket.get("disabled") is True:
                continue
            if main:
                desc = group.get("description")
                prefix = "Models within this group:"
                if isinstance(desc, str) and desc.startswith(prefix):
                    for member in map(str.strip, desc[len(prefix):].split(",")):
                        if member:
                            members.setdefault(member.casefold(), member)
                if named:
                    members.setdefault(name.casefold(), name)
            period = {"5h": "5h", "weekly": "1w", "1w": "1w"}.get(str(bucket.get("window")))
            fraction = bucket.get("remaining_fraction", bucket.get("remainingFraction"))
            if (not period or (key.endswith("-5h") and period != "5h")
                    or (key.endswith("-weekly") and period != "1w")
                    or type(fraction) not in (int, float) or not 0 <= fraction <= 1):
                continue
            reset = _reset(bucket.get("reset_time", bucket.get("resetTime")))
            windows.setdefault(label, {}).setdefault(period, Window(period, fraction * 100, reset))
    if not windows["Gemini"]:
        raise UsageUnavailable(unavailable)
    result = []
    for label, periods in windows.items():
        result.append(ModelQuota(label, tuple(periods[p] for p in ("5h", "1w") if p in periods),
                                 tuple(members.values()) if label == "Gemini" else ()))
    return tuple(result)


def _executable():
    default = Path(os.environ.get("LOCALAPPDATA", "")) / "agy" / "bin" / "agy.exe"
    candidates = [default, *(Path(entry) / "agy.exe" for entry in os.get_exec_path())]
    executable = next((p for p in candidates if p.is_absolute() and p.is_file()), None)
    if executable is None:
        raise UsageUnavailable("Install Antigravity CLI to see Gemini usage.")
    return executable


def open_cli():
    subprocess.Popen([str(_executable())], cwd=Path.home(), creationflags=subprocess.CREATE_NEW_CONSOLE)


def fetch_usage():
    executable = _executable()
    try:
        with tempfile.TemporaryDirectory() as cwd:
            opts = dict(cwd=cwd, stdin=subprocess.DEVNULL,
                        creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
            # An unauthenticated --print can start browser login even with no stdin.
            check = subprocess.run([executable, "models"], stdout=subprocess.DEVNULL,
                                   stderr=subprocess.DEVNULL, timeout=10, **opts)
            if check.returncode:
                raise UsageUnavailable("Open agy and check your sign-in before refreshing Gemini.")
            proc = subprocess.run(
                [executable, "--print", "/usage", "--output-format", "json", "--print-timeout", "20s"],
                capture_output=True, timeout=25, **opts)
        if proc.returncode:
            raise UsageUnavailable("Check your sign-in and quota with agy /usage.")
        return parse_report(json.loads(proc.stdout))
    except subprocess.TimeoutExpired:
        raise UsageUnavailable("Gemini usage check timed out.") from None
    except (OSError, ValueError, UnicodeError):
        raise UsageUnavailable("Antigravity CLI could not provide its quota report.") from None
