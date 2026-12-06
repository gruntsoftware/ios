#!/usr/bin/env python3
"""Switch the repo's CI between Xcode Cloud and CircleCI by hand.

  --target circleci     disables every enabled Xcode Cloud workflow for the app, so no new builds
                        start, then triggers a CircleCI pipeline on --branch. With --run-unit-tests
                        the pipeline runs the unit tests (.circleci/config.yml runs nothing without
                        that parameter).
  --target xcode-cloud  enables every disabled Xcode Cloud workflow again.

Builds already running are not cancelled: the App Store Connect API can't cancel a build run.
Uses the same App Store Connect and CircleCI helpers as xcode_cloud_usage_guard.py.

Needs:
  ASC_KEY_ID, ASC_ISSUER_ID, and ASC_PRIVATE_KEY (the .p8 contents) or ASC_PRIVATE_KEY_PATH, for a
    key whose role may edit Xcode Cloud workflows (App Manager or Admin).
  CIRCLECI_TOKEN  a CircleCI personal API token, for --target circleci.

Usage:
  python ci_switch.py --app-id 6444157498 --target circleci|xcode-cloud
      [--branch develop] [--run-unit-tests] [--circleci-project gh/gruntsoftware/ios] [--dry-run]

--dry-run reports what it would do and changes nothing.
Writes a summary to $GITHUB_STEP_SUMMARY when it's set.
"""

import argparse
import os
import sys

from xcode_cloud_usage_guard import ASC, CIRCLECI_API, disable_workflows, request, write


def enable_workflows(asc, product_id, dry_run):
    """Enable every disabled workflow. Returns the names enabled (or, in a dry run, that would be)
    and any errors."""
    enabled, errors = [], []
    for wf in asc.pages(f"/v1/ciProducts/{product_id}/workflows?limit=200"):
        name = wf["attributes"]["name"]
        if wf["attributes"].get("isEnabled"):
            continue
        if dry_run:
            enabled.append(name)
            continue
        try:
            asc.call(f"/v1/ciWorkflows/{wf['id']}", "PATCH",
                     {"data": {"type": "ciWorkflows", "id": wf["id"], "attributes": {"isEnabled": True}}})
            enabled.append(name)
        except RuntimeError as e:
            errors.append(f"{name}: {e}")
    return enabled, errors


def trigger_pipeline(project, branch, run_unit_tests, dry_run):
    """Start a CircleCI pipeline. Returns the pipeline number, or None in a dry run."""
    if dry_run:
        return None
    token = os.environ.get("CIRCLECI_TOKEN")
    if not token:
        raise RuntimeError("CIRCLECI_TOKEN is not set")
    body = {"branch": branch}
    if run_unit_tests:
        body["parameters"] = {"run-unit-tests": True}
    resp = request(f"{CIRCLECI_API}/project/{project}/pipeline", {"Circle-Token": token}, "POST", body)
    return resp.get("number")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--app-id", required=True)
    ap.add_argument("--target", required=True, choices=["circleci", "xcode-cloud"])
    ap.add_argument("--branch", default="develop")
    ap.add_argument("--run-unit-tests", action="store_true")
    ap.add_argument("--circleci-project", default="gh/gruntsoftware/ios")
    ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args()

    prefix = "Would" if a.dry_run else "Did"
    asc = ASC()
    product_id = asc.call(f"/v1/apps/{a.app_id}/ciProduct")["data"]["id"]
    summary = [f"## CI switch to {'CircleCI' if a.target == 'circleci' else 'Xcode Cloud'}"
               + (" (dry run)" if a.dry_run else "") + "\n"]
    failed = False

    if a.target == "circleci":
        changed, errors = disable_workflows(asc, product_id, a.dry_run)
        verb = "disable"
    else:
        changed, errors = enable_workflows(asc, product_id, a.dry_run)
        verb = "enable"

    for err in errors:
        print(f"::error::Couldn't {verb} workflow {err}")
        summary.append(f"- Couldn't {verb} {err}")
        failed = True
    msg = (f"{prefix} {verb} Xcode Cloud workflows: {', '.join(changed)}" if changed
           else f"Every Xcode Cloud workflow was already {verb}d")
    print(msg)
    summary.append(msg + ".")

    if a.target == "circleci":
        try:
            number = trigger_pipeline(a.circleci_project, a.branch, a.run_unit_tests, a.dry_run)
            msg = (f"{prefix} trigger a CircleCI pipeline on {a.circleci_project} ({a.branch}"
                   + (", run-unit-tests" if a.run_unit_tests else "") + ")"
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
