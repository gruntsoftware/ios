# Agent guidance

Project setup, build and test commands are in [CLAUDE.md](CLAUDE.md).

## Writing and maintaining tests
- Delegate unit test writing and pruning to the `unit-test-writer` subagent. Review its changes before finishing.
- For a suite-wide audit, split the suite into non-overlapping areas, run one subagent per area, then reconcile deletions against the final retained suite.
- Before adding a test, identify the specific behavior, a credible mistake it should catch, and an independently justified expected result.
- Prefer small, fast, reliable tests whose failures identify the broken behavior. Use integration/E2E tests for
  interactions that isolated tests cannot establish.
- Do not reproduce implementation logic in assertions or mocks.
- Protect contracts, not incidental internal structure.
- Distinguish temporary development scaffolding from checks worth maintaining, and delete the scaffolding.
- Never delete or weaken a failing test just to make the suite pass.
