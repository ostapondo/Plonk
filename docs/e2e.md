# Plonk end-to-end tests

The runner starts a signed Plonk app for each case. It seeds an isolated profile,
waits for the app to accept that profile's API token, and shuts down the app and
removes the profile when the case finishes. The app uses the bundle identifier
`dev.plonk.app.e2e` and listens on `127.0.0.1:53917`.

## Run locally

Use macOS, the Swift toolchain and the signing identity from
[Running the app](../CONTRIBUTING.md#running-the-app). The test runner uses Swift
and macOS tools from the existing build environment.

```sh
./scripts/test-e2e.sh --list
./scripts/test-e2e.sh build
./scripts/test-e2e.sh smoke
./scripts/test-e2e.sh workspace.persist
```

Run the desktop plan in an unlocked test session with a display. The test app
and driver keep their signatures across rebuilds with the same identity.

```sh
./scripts/test-e2e.sh request-permissions
./scripts/test-e2e.sh permissions
./scripts/test-e2e.sh desktop
./scripts/test-e2e.sh shot.capture-window
```

Grant Screen Recording to `.build/e2e/PlonkE2E.app` in System Settings. For
keyboard input, grant Accessibility to the driver at `.build/e2e/plonk-e2e`
or to the launching app that macOS identifies in the prompt. Check permissions
from the same Terminal or runner session that will execute the tests.

| Plan | Case | Evidence |
| --- | --- | --- |
| Smoke | `control.startup` | Plonk responds to the liveness endpoint and reads the update setting from the test profile. |
| Smoke | `workspace.persist` | A saved workspace keeps its window frame and launch option across an app restart. Deleting it removes it from the API state. |
| Desktop | `shot.capture-window` | Plonk captures this run's named AppKit window. The exported PNG has the fixture's dimensions and center pixel color. |
| Desktop | `shot.cancel-region` | The region shortcut opens the overlay twice. Escape dismisses it both times and the output folder stays empty. |

`all` runs both plans. Each run writes `junit.xml`, `environment.json`,
per-case logs, and any exported PNG to `.build/e2e/results/run-*`. Pass
`--results <directory>` to choose the parent directory. Exit code 1 signals
an assertion failure and exit code 2 signals an environment, setup, or cleanup
failure. The report records the stage for each case.

## GitHub Actions

- [Plonk E2E](../.github/workflows/e2e.yml) runs the smoke plan on pushes to
  `main` and on pull requests, with a manual trigger as well. GitHub's macOS VM creates a
  signing identity for that job. Each run uploads its logs and JUnit report.
- [Plonk desktop E2E](../.github/workflows/e2e-desktop.yml) runs nightly and
  supports manual runs of the plan or a case ID from the default branch. To
  enable it, register a dedicated Mac runner labeled `plonk-desktop`, start
  it in the logged-in, unlocked desktop account, and run the build and
  permission checks there. Set the repository variable `PLONK_DESKTOP_E2E` to
  `true` after preflight passes. The workflow runs desktop jobs serially and
  uploads the report and captured PNG. [GitHub runner setup](https://docs.github.com/en/actions/how-tos/manage-runners/self-hosted-runners/add-runners)

## How the suite is organized

Mullvad iOS uses a test manifest to select suites, holds environment setup in
base test cases, and runs named suites against a prepared build. The CI job
archives its results even when tests fail. [Mullvad test manifest](https://github.com/mullvad/mullvadvpn-app/blob/main/ios/MullvadVPNUITests/tests.json) · [Mullvad iOS E2E workflow](https://github.com/mullvad/mullvadvpn-app/blob/main/.github/workflows/ios-end-to-end-tests.yml) · [Mullvad run and report action](https://github.com/mullvad/mullvadvpn-app/blob/main/.github/actions/ios/run-ios-e2e-tests/action.yml)

Plonk uses [plans.json](../App/Tests/E2E/plans.json) for selection.
[Cases.swift](../App/Tests/E2E/Cases.swift) keeps actions and assertions together.
[TestRun.swift](../App/Tests/E2E/TestRun.swift) manages the signed app, temporary
profile, and fixture lifecycle. [Desktop.swift](../App/Tests/E2E/Desktop.swift)
provides the AppKit fixture, system input, and PNG inspection. To add a case,
register its ID in the Swift case table and in the appropriate plan. Give it a
fresh fixture and assert the observable result.
