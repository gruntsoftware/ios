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

## End-to-end tests
- They live in `BrainwalletUITests` (scheme `brainwalletUITests`) and cover journeys that cross screens, the keychain and
  the wallet core. Add one only when a unit test can't establish the behavior.
- Running them erases the Brainwallet wallet on that simulator. Never use one that holds a wallet you need.
- Subclass `E2ETestCase` and call `launch(_:)` with the state the test needs. `E2ETestMode` in the app resets and seeds it,
  in Debug simulator builds only.
- No live services: `E2EURLProtocol` answers with made-up data and blocks everything else, and nothing can be broadcast.
- Find elements by accessibility identifier, and wait for conditions instead of sleeping.
- `XCTExpectFailure` marks a known app bug. When the bug is fixed the test fails: remove the marker then.
- Without the private config files, run `scripts/write_e2e_config.sh` first. Treat fixtures, logs and results as public.
