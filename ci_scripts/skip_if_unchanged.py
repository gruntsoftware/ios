#!/usr/bin/env python3
"""Stop a scheduled Xcode Cloud build when develop hasn't changed since the last build.

TestFlight Build runs every Monday at 02:00 Europe/London. When nothing was merged since the
previous build, it would upload an identical build to TestFlight. ci_post_clone.sh runs this
first; exit code 3 means "nothing new, stop the build".

How it decides:
  1. Only scheduled runs are checked (startReason SCHEDULE). Manual and push-started runs
     always build.
  2. It asks App Store Connect for this workflow's most recent SUCCEEDED run before this one
     and reads the commit it built.
  3. If that commit is this commit, or the only commits since it are [skip ci] commits (the
     daily "Sync build number ... [skip ci]" commit lands on develop after every build), it
     logs why and exits 3.

Anything unexpected (no API key, API error, unknown commit) logs a warning and exits 0, so
the build goes ahead: a missed skip costs one extra build, a wrong skip costs a day.

Environment (Xcode Cloud workflow environment variables, mark the key as secret):
  ASC_KEY_ID, ASC_ISSUER_ID   App Store Connect team API key, Developer role
  ASC_PRIVATE_KEY             the .p8 contents, as-is or base64-encoded
  FORCE_BUILD=1               build even if nothing changed
Set by Xcode Cloud: CI_BUILD_ID, CI_COMMIT, CI_BRANCH, CI_PRIMARY_REPOSITORY_PATH.

Uses only the standard library and the openssl CLI, so it runs on a bare Xcode Cloud image.
"""

import base64
import json
import os
import re
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request

API = "https://api.appstoreconnect.apple.com"
SKIP_EXIT = 3
SKIP_SUBJECT = re.compile(r"\[(skip ci|ci skip)\]", re.I)


def log(msg):
    print(msg, flush=True)


def b64url(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def der_to_raw(sig):
    """openssl writes an ECDSA signature as DER; JWT ES256 wants r||s, 32 bytes each."""
    if sig[0] != 0x30:
        raise ValueError("unexpected signature format")
    i = 3 if sig[1] & 0x80 else 2
    parts = []
    for _ in range(2):
        if sig[i] != 0x02:
            raise ValueError("unexpected signature format")
        n = sig[i + 1]
        parts.append(sig[i + 2:i + 2 + n].lstrip(b"\x00").rjust(32, b"\x00"))
        i += 2 + n
    return b"".join(parts)


def private_key():
    key = os.environ["ASC_PRIVATE_KEY"].strip()
    if "BEGIN" not in key:
        key = base64.b64decode(key).decode()
    return key.replace("\\n", "\n") + "\n"


def token():
    now = int(time.time())
    header = {"alg": "ES256", "kid": os.environ["ASC_KEY_ID"], "typ": "JWT"}
    claims = {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 600,
              "aud": "appstoreconnect-v1"}
    signing_input = f"{b64url(json.dumps(header).encode())}.{b64url(json.dumps(claims).encode())}"
    with tempfile.NamedTemporaryFile("w", suffix=".p8", delete=False) as f:
        f.write(private_key())
        key_path = f.name
    try:
        sig = subprocess.run(["openssl", "dgst", "-sha256", "-sign", key_path],
                             input=signing_input.encode(), capture_output=True, check=True).stdout
    finally:
        os.unlink(key_path)
    return f"{signing_input}.{b64url(der_to_raw(sig))}"


def get(path, bearer):
    req = urllib.request.Request(f"{API}{path}", headers={"Authorization": f"Bearer {bearer}"})
    with urllib.request.urlopen(req, timeout=30) as resp:
        return json.load(resp)


def git(repo, *args):
    return subprocess.run(["git", "-C", repo, *args], capture_output=True, text=True)


def has_commit(repo, sha):
    return git(repo, "cat-file", "-e", f"{sha}^{{commit}}").returncode == 0


def commits_since(repo, branch, base, head):
    """Subjects of base..head, deepening Xcode Cloud's shallow clone as needed; None if unknown."""
    for _ in range(6):
        if has_commit(repo, base) and git(repo, "merge-base", "--is-ancestor", base, head).returncode == 0:
            out = git(repo, "log", "--format=%h %s", f"{base}..{head}")
            return out.stdout.splitlines() if out.returncode == 0 else None
        if git(repo, "rev-parse", "--is-shallow-repository").stdout.strip() != "true":
            return None  # full history and base isn't an ancestor: develop was rewritten
        git(repo, "fetch", "-q", "--deepen", "50", "origin", branch)
    return None


def main():
    if os.environ.get("FORCE_BUILD") == "1":
        log("ℹ️ FORCE_BUILD=1 -- skipping the unchanged-commit check")
        return 0
    build_id = os.environ.get("CI_BUILD_ID")
    head = os.environ.get("CI_COMMIT")
    repo = os.environ.get("CI_PRIMARY_REPOSITORY_PATH", ".")
    branch = os.environ.get("CI_BRANCH", "develop")
    if not build_id or not head:
        log("ℹ️ Not an Xcode Cloud branch build -- skipping the unchanged-commit check")
        return 0
    if not all(os.environ.get(k) for k in ("ASC_KEY_ID", "ASC_ISSUER_ID", "ASC_PRIVATE_KEY")):
        log("⚠️ ASC_KEY_ID / ASC_ISSUER_ID / ASC_PRIVATE_KEY not set -- can't check the last build, building anyway")
        return 0

    bearer = token()
    run = get(f"/v1/ciBuildRuns/{build_id}?fields[ciBuildRuns]=number,startReason,workflow"
              "&include=workflow", bearer)["data"]
    reason = run["attributes"].get("startReason")
    if reason != "SCHEDULE":
        log(f"ℹ️ Build started by {reason}, not the schedule -- building")
        return 0
    number = run["attributes"]["number"]
    workflow_id = run["relationships"]["workflow"]["data"]["id"]

    runs = get(f"/v1/ciWorkflows/{workflow_id}/buildRuns?sort=-number&limit=30"
               "&fields[ciBuildRuns]=number,sourceCommit,completionStatus", bearer)["data"]
    previous = sorted(
        (r for r in runs
         if r["attributes"]["number"] < number
         and r["attributes"].get("completionStatus") == "SUCCEEDED"
         and (r["attributes"].get("sourceCommit") or {}).get("commitSha")),
        key=lambda r: r["attributes"]["number"], reverse=True)
    if not previous:
        log("ℹ️ No earlier successful build of this workflow -- building")
        return 0
    last = previous[0]["attributes"]
    last_sha = last["sourceCommit"]["commitSha"]
    short = last_sha[:7]

    if last_sha == head:
        log(f"🛑 {branch} is still at {head[:7]}, the commit build {last['number']} already built.")
        log("🛑 Nothing new to send to TestFlight -- stopping this scheduled build.")
        return SKIP_EXIT

    new = commits_since(repo, branch, last_sha, head)
    if new is None:
        log(f"⚠️ Can't compare with build {last['number']} ({short}) -- building")
        return 0
    real = [c for c in new if not SKIP_SUBJECT.search(c)]
    if not real:
        log(f"🛑 No changes on {branch} since build {last['number']} ({short}) "
            f"other than {len(new)} [skip ci] commit(s):")
        for c in new:
            log(f"     {c}")
        log("🛑 Nothing new to send to TestFlight -- stopping this scheduled build.")
        return SKIP_EXIT

    log(f"✅ {len(real)} new commit(s) on {branch} since build {last['number']} ({short}) -- building")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except urllib.error.HTTPError as e:
        log(f"⚠️ App Store Connect returned {e.code}: {e.read().decode()[:300]} -- building anyway")
    except Exception as e:  # never block a build because the check itself broke
        log(f"⚠️ Unchanged-commit check failed ({type(e).__name__}: {e}) -- building anyway")
    sys.exit(0)
