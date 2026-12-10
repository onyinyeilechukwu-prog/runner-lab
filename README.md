# runner-lab

Test repo for Task 2 (standard self-hosted runner toolchain).
It holds the 3 example workflows and the small app files they need, so each workflow has something real to build and test.

| Workflow | Trigger | What it needs in the repo |
|---|---|---|
| `node-ci` | push, manual | `package.json`, `package-lock.json`, `build.js` (makes `dist/`), `test/add.test.js` |
| `python-ci` | push, manual | `requirements.txt` (pytest), `app.py`, `test_app.py`, `Makefile` (`lint` target) |
| `release-helper` | manual only | Vault dev server on the runner VM, plus the repo secret `LAB_VAULT_TOKEN` |

The tool list and pinned versions are in [docs/TOOLS.md](docs/TOOLS.md).

## Rules

- No secrets in this repo. The runner registration token is typed on the command line, never saved in a file.
- `LAB_VAULT_TOKEN` is a **lab-only** Vault dev token, stored in GitHub as a repository secret (Settings → Secrets and variables → Actions).
