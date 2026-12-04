#!/usr/bin/env python3
"""Add up the Xcode Cloud compute time used this billing cycle and act when it nears the plan limit.

The plan gives 25 compute hours a month. This sums the duration of every Xcode Cloud build action
(build, test, analyze, archive: each runs on its own machine, which is what Apple bills) for build
runs created in the current billing cycle: from 00:00 UTC on the most recent 19th (the day the
plan's hours reset; --cycle-day) up to now. An action still running counts up to now. Post-actions (TestFlight distribution, notarization, notifications) use
no build machine and are skipped: a TestFlight External Testing action stays open for days while
the build waits for beta review. The API reports those as TEST actions too, so they're told apart
by name.

It acts at 95% of the plan (23.75 hours) less a safety buffer (40 minutes by default), so at
23 h 05 m. The buffer covers what the API can't see: checked against Xcode Cloud's own usage page,
this count ran about 0.5% low, and runs from deleted workflows drop out of the API entirely
(38 minutes went missing that way in November 2026). When usage reaches that point and any of the app's Xcode Cloud workflows is still enabled, it:
  1. disables every enabled workflow, so no new builds start, and
  2. triggers a CircleCI pipeline for the repo, to carry on the CI work there.
Once every workflow is disabled, later runs only report: CircleCI is triggered once per handoff, not
on every run. If a workflow can't be disabled it stays enabled, so the next run tries again.
Builds already running are not cancelled: the App Store Connect API can't cancel a build run.

Needs:
  ASC_KEY_ID, ASC_ISSUER_ID, and ASC_PRIVATE_KEY (the .p8 contents) or ASC_PRIVATE_KEY_PATH.
    Reading usage works with the Developer role. Disabling workflows needs a key whose role may
    edit Xcode Cloud workflows (App Manager or Admin).
  CIRCLECI_TOKEN  a CircleCI personal API token, only when the threshold is reached.

Usage:
  python xcode_cloud_usage_guard.py --app-id 6444157498 [--limit-hours 25] [--threshold 0.95]
      [--buffer-minutes 40] [--cycle-day 19]
      [--circleci-project gh/gruntsoftware/ios] [--circleci-branch develop] [--dry-run]

--dry-run reports usage and what it would do, and changes nothing.
Writes hours/limit/over to $GITHUB_OUTPUT and a table to $GITHUB_STEP_SUMMARY when they're set.
"""

import argparse
import calendar
import json
import os
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone

import jwt  # PyJWT with the crypto extra

API = "https://api.appstoreconnect.apple.com"
CIRCLECI_API = "https://circleci.com/api/v2"
POST_ACTION_PREFIXES = ("TestFlight", "Notarize", "Notify")


def asc_token():
    key = os.environ.get("ASC_PRIVATE_KEY")
    if not key:
        with open(os.path.expanduser(os.environ["ASC_PRIVATE_KEY_PATH"])) as f:
            key = f.read()
    now = int(time.time())
    return jwt.encode(
        {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1200, "aud": "appstoreconnect-v1"},
        key,
        algorithm="ES256",
        headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"},
    )


def request(url, headers, method="GET", body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method,
                                 headers={**headers, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            raw = resp.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        raise RuntimeError(f"{method} {url} returned {e.code}: {e.read().decode()[:500]}") from None


class ASC:
    def __init__(self):
        self.token = asc_token()

    def call(self, path_or_url, method="GET", body=None):
        url = path_or_url if path_or_url.startswith("http") else API + path_or_url
        return request(url, {"Authorization": f"Bearer {self.token}"}, method, body)

    def pages(self, path):
        url = path
        while url:
            page = self.call(url)
            yield from page["data"]
            url = page.get("links", {}).get("next")


def parse_date(s):
    return datetime.fromisoformat(s.replace("Z", "+00:00")) if s else None


def cycle_start(now, day):
    """00:00 UTC on the most recent `day` of the month (clamped to short months), up to today."""
    def on(year, month):
        return datetime(year, month, min(day, calendar.monthrange(year, month)[1]), tzinfo=timezone.utc)
    start = on(now.year, now.month)
    if start > now:
        start = on(now.year - 1, 12) if now.month == 1 else on(now.year, now.month - 1)
    return start


def duration_hours(started, finished, now):
    start = parse_date(started)
    if not start:
        return 0.0
    end = parse_date(finished) or now
    return max((end - start).total_seconds(), 0) / 3600


def usage(asc, product_id, since, now):
    """Compute hours used by build runs created since `since`, and the number of those runs."""
    hours, runs = 0.0, 0
    for run in asc.pages(f"/v1/ciProducts/{product_id}/buildRuns?sort=-number&limit=200"):
        a = run["attributes"]
        created = parse_date(a.get("createdDate"))
        if created and created < since:
            break  # newest first, so everything after this is older still
        runs += 1
        actions = [x["attributes"] for x in asc.pages(f"/v1/ciBuildRuns/{run['id']}/actions?limit=200")]
        compute = [x for x in actions if not x.get("name", "").startswith(POST_ACTION_PREFIXES)]
        timed = [x for x in compute if x.get("startedDate")]
        if timed:
            hours += sum(duration_hours(x["startedDate"], x.get("finishedDate"), now) for x in timed)
        elif not actions:
            hours += duration_hours(a.get("startedDate"), a.get("finishedDate"), now)
    return hours, runs


def disable_workflows(asc, product_id, dry_run):
    """Disable every enabled workflow. Returns the names disabled (or, in a dry run, that would be)
    and any errors."""
    disabled, errors = [], []
    for wf in asc.pages(f"/v1/ciProducts/{product_id}/workflows?limit=200"):
        name = wf["attributes"]["name"]
        if not wf["attributes"].get("isEnabled"):
            continue
        if dry_run:
            disabled.append(name)
            continue
        try:
            asc.call(f"/v1/ciWorkflows/{wf['id']}", "PATCH",
                     {"data": {"type": "ciWorkflows", "id": wf["id"], "attributes": {"isEnabled": False}}})
            disabled.append(name)
        except RuntimeError as e:
            errors.append(f"{name}: {e}")
    return disabled, errors


def trigger_circleci(project, branch, dry_run):
    """Start a pipeline on CircleCI. Returns the pipeline number, or None in a dry run."""
    if dry_run:
        return None
    token = os.environ.get("CIRCLECI_TOKEN")
    if not token:
        raise RuntimeError("CIRCLECI_TOKEN is not set")
    resp = request(f"{CIRCLECI_API}/project/{project}/pipeline", {"Circle-Token": token},
                   "POST", {"branch": branch})
    return resp.get("number")


def hm(hours):
    return f"{int(hours)} h {round(hours % 1 * 60):02d} m"


def write(path_var, text):
    path = os.environ.get(path_var)
    if path:
        with open(path, "a") as f:
            f.write(text)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--app-id", required=True)
    ap.add_argument("--limit-hours", type=float, default=25.0)
    ap.add_argument("--threshold", type=float, default=0.95)
    ap.add_argument("--buffer-minutes", type=float, default=40.0)
    ap.add_argument("--cycle-day", type=int, default=19)
    ap.add_argument("--circleci-project", default="gh/gruntsoftware/ios")
    ap.add_argument("--circleci-branch", default="develop")
    ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args()

    now = datetime.now(timezone.utc)
    since = cycle_start(now, a.cycle_day)
    asc = ASC()
    product_id = asc.call(f"/v1/apps/{a.app_id}/ciProduct")["data"]["id"]
    hours, runs = usage(asc, product_id, since, now)
    trigger_at = a.limit_hours * a.threshold - a.buffer_minutes / 60
    over = hours >= trigger_at

    print(f"Xcode Cloud usage {since:%Y-%m-%d %H:%M} to {now:%Y-%m-%d %H:%M} UTC: "
          f"{hours:.2f} h over {runs} build runs "
          f"({hours / a.limit_hours:.1%} of {a.limit_hours:g} h; acts at {hm(trigger_at)}: {a.threshold:.0%} less {a.buffer_minutes:g} min buffer)")
    write("GITHUB_OUTPUT", f"hours={hours:.2f}\nlimit={a.limit_hours:g}\nover={str(over).lower()}\n")
    summary = [
        "## Xcode Cloud compute usage\n",
        "| Window (UTC) | Build runs | Hours used | Plan | Acts at |",
        "|---|---|---|---|---|",
        f"| {since:%Y-%m-%d %H:%M} to {now:%Y-%m-%d %H:%M} | {runs} | {hours:.2f} "
        f"({hours / a.limit_hours:.1%}) | {a.limit_hours:g} h | {hm(trigger_at)} ({a.threshold:.0%} less {a.buffer_minutes:g} min) |",
        "",
    ]

    failed = False
    if not over:
        summary.append("Under the threshold: nothing to do.")
    else:
        prefix = "Would" if a.dry_run else "Did"
        disabled, errors = disable_workflows(asc, product_id, a.dry_run)
        for err in errors:
            print(f"::error::Couldn't disable workflow {err}")
            summary.append(f"- Couldn't disable {err}")
            failed = True
        if not disabled and not errors:
            msg = ("Over the threshold, and every Xcode Cloud workflow is already disabled: "
                   "already handed off to CircleCI, nothing to do.")
            print(msg)
            summary.append(f"**{msg}**")
            write("GITHUB_STEP_SUMMARY", "\n".join(summary) + "\n")
            return
        print(f"{prefix} disable Xcode Cloud workflows: {', '.join(disabled) or 'none'}")
        summary.append(f"**Over the threshold.** {prefix} disable Xcode Cloud workflows: "
                       f"{', '.join(disabled) or 'none'}.")
        try:
            number = trigger_circleci(a.circleci_project, a.circleci_branch, a.dry_run)
            msg = (f"{prefix} trigger a CircleCI pipeline on {a.circleci_project} ({a.circleci_branch})"
                   + (f": pipeline #{number}" if number else ""))
            print(msg)
            summary.append(msg + ".")
        except RuntimeError as e:
            print(f"::error::Couldn't trigger CircleCI: {e}")
            summary.append(f"Couldn't trigger CircleCI: {e}")
            failed = True

    write("GITHUB_STEP_SUMMARY", "\n".join(summary) + "\n")
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    main()
