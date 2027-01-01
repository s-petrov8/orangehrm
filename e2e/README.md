# OrangeHRM end-to-end suite

A Playwright suite in TypeScript (API, UI and end-to-end tests) that runs against a private, throwaway OrangeHRM built from this repository. Everything for the suite lives in `e2e/`; the rest of the repository is the application under test.

- `tests/`, `pages/`, `fixtures/`, `helpers/`, `enums/`, `test-data/`, `config/`: the suite.
- `infra/`: builds OrangeHRM from a commit of this repository, starts it with MariaDB in Docker Compose and installs it unattended.
- `AGENTS.md`, `CLAUDE.md`, `.claude/`, `.agents/`: the rules, skills and Constitution hook for coding agents. Start the agent in `e2e/`.

## Run it locally

Run these from `e2e/`. They need Node, Docker, `curl`, `openssl` and `envsubst` (from `gettext`). On Linux, add `--with-deps` to the Chromium install. `npm ci` also installs the repository's pre-commit hook, which lints staged suite files.

```bash
npm ci
npx playwright install chromium

export DB_ROOT_PASSWORD="$(openssl rand -hex 16)"
export ADMIN_USERNAME=Admin
export ADMIN_PASSWORD="Local-$(openssl rand -hex 12)-Aa1"

COMPOSE_PROJECT_NAME=ohrm-a infra/start-orangehrm.sh
APP_URL=http://localhost:8080 API_URL=http://localhost:8080 npx playwright test
```

That runs the released `orangehrm/orangehrm:5.9` image. To test this repository's code instead, build it first, which also needs `composer` and `corepack`. The build takes the committed `HEAD`, or the ref given as the second argument:

```bash
infra/build-orangehrm.sh orangehrm-source:local
OHRM_IMAGE=orangehrm-source:local COMPOSE_PROJECT_NAME=ohrm-a infra/start-orangehrm.sh
```

Give a second instance its own Compose project and port, and run its suite from its own git worktree, because `.auth/`, `test-results/` and `playwright-report/` belong to the checkout:

```bash
COMPOSE_PROJECT_NAME=ohrm-b OHRM_PORT=8081 infra/start-orangehrm.sh
APP_URL=http://localhost:8081 API_URL=http://localhost:8081 npx playwright test
```

Remove an instance and its data by its project name:

```bash
COMPOSE_PROJECT_NAME=ohrm-b docker compose -f infra/docker-compose.yml down -v
```

## How CI runs it

`.github/workflows/orangehrm-suite.yml` (**OrangeHRM suite**) runs only on `workflow_dispatch`. Each run checks out the commit under test, builds OrangeHRM from it, installs it with credentials generated for that run, runs the suite and uploads the reports and app logs as the artifact `evidence-run-<n>`. Its inputs:

- `runs`: the number of independent runs, each a separate job on a fresh instance.
- `debug_logs`: runs OrangeHRM in debug mode, which changes its logging.
- `runner_prep`: an encrypted script that `infra/prepare-runner.sh` decrypts with the `RUNNER_PREP_KEY` secret and starts in the background before the tests.

## The failure analyser

The suite is plugged into [why-is-my-test-red](https://github.com/why-is-my-test-red/playwright), pinned to `v0.4.0`:

- The suite's last step, the `upload-evidence` action, writes `why-is-my-test-red-build.json`, naming this repository as both the app and the test repo at the commit under test, and uploads it with the evidence.
- `.github/workflows/analyse-failure.yml` calls the analyser's reusable workflow when a suite run fails, or by hand with a run id. It needs the `CLAUDE_CODE_OAUTH_TOKEN` secret, a Claude subscription token, or, when `ANALYSER_BASE_URL` names another provider, that provider's key in `ANTHROPIC_API_KEY`; the variables `ANALYSER_MODEL`, `ANALYSER_BASE_URL` and `ANALYSE_ON_FAILURE` are optional. Its second job puts the reports on GitHub Pages, at [s-petrov8.github.io/orangehrm](https://s-petrov8.github.io/orangehrm/), where anyone can read them. GitHub lets only runs on `main` publish.
- `.github/why-is-my-test-red.yml` tells the analyser which workflow builds, which files are test code and which app logs the evidence holds.

## Credits

The suite is built on Ivan Davidov's Playwright scaffold, and its agent rules and skills come from [agentic-playwright](https://github.com/idavidov13/agentic-playwright) v2.0.1 (MIT); `LICENSE` and `NOTICE.md` cover them.
