# runner-lab

Builds a standard self-hosted GitHub Actions runner on Ubuntu 24.04, so every runner has the same tools at the same versions, and checks it.

## What is in this repo

| Path | What it is |
|---|---|
| `versions.json` | The one place where every tool version and SHA-256 fingerprint is written. The role and the self-check both read it. |
| `docs/TOOLS.md` | The standard: every tool, where it comes from, how it is checked, and why |
| `setup.sh` | One command that builds a runner |
| `ansible/` | The Ansible role that `setup.sh` runs (`site.yml` and `roles/runner_toolchain/`) |
| `.github/workflows/runner-self-check.yml` | Runs the self-check on a runner: daily, on push, by hand, or when another repo calls it |
| `scripts/runner-self-check.sh` | The self-check itself: checks every tool against `versions.json` and fails with a list of anything missing or wrong |
| `.github/workflows/node-ci.yml`, `python-ci.yml`, `release-helper.yml` | The three example workflows used as test load, with the small Node and Python apps they build |
| `docs/RUNBOOK.md` | How to roll this out to real runners, check them, roll back, and fix problems |
| `docs/BREAK-AND-FIX.md` | The break-and-fix demos (a missing tool and a wrong version), with screenshots |
| `docs/evidence/` | Screenshots used as evidence |

## Build a runner with one command

On the Ansible control node (the machine where Ansible is installed, with SSH key access to the runner):

```bash
./setup.sh
```

It asks for the runner's IP, the admin user, and, the first time only, the repo URL and a runner registration token (GitHub: Settings > Actions > Runners > New self-hosted runner). Nothing you type is saved in a file.

Then run the self-check: Actions > runner-self-check > Run workflow.

## Acceptance criteria and where to find them

| Acceptance criterion | Where it is in this repo |
|---|---|
| `docs/TOOLS.md` lists every tool with a pinned version and was posted in the task chat | `docs/TOOLS.md`: every tool, its source, its check command and the reason for it. It was posted in the task chat and reviewed by the mentor (fixes merged in pull request #1). Following the mentor's later review, the pinned versions themselves now live in one file, `versions.json`, which the role and the self-check both read. |
| A new runner can be built from the role alone and passes the self-check | `setup.sh` and `ansible/` build the runner. `docs/RUNBOOK.md`, section "Lab rebuild from scratch (tested)", shows a fresh VM rebuilt with `./setup.sh` (`changed=29`, `failed=0`) and the self-check passing on it. |
| The three example workflows pass on the rebuilt runner | `.github/workflows/node-ci.yml`, `python-ci.yml` and `release-helper.yml`. Their green runs on the rebuilt runner are in the repo's Actions tab. |
| The self-check workflow can be copied into any repo and checks versions, not only that a tool exists | `.github/workflows/runner-self-check.yml` can be called from any repo with `uses:` (one copy to maintain), or copied as one file. It runs `scripts/runner-self-check.sh`, which compares each tool's printed version with `versions.json` and fails with a message naming each missing or wrong tool. |
| Break-and-fix demo: remove a tool or install a wrong version, show the self-check go red, re-run the role, show it go green | `docs/BREAK-AND-FIX.md`: Test 1 removes Vault, Test 2 installs a wrong version of gh. Each shows the self-check red, `./setup.sh --tags ...` (`changed=1`), and the self-check green, with screenshots. |
| No tokens or secrets anywhere in the git history | `ansible/inventory.ini` reads the runner's address and user from environment variables. `setup.sh` asks for the registration token in a hidden prompt and never writes it to a file. The Ansible task that uses the token has `no_log: true`. The lab Vault token is stored as the GitHub repository secret `LAB_VAULT_TOKEN`, not in a file. |

## Known challenge: Ubuntu's automatic updates

On a fresh Ubuntu machine, the automatic security updates (`unattended-upgrades`) often run right after boot and lock apt, so the setup cannot install packages. The role waits up to 15 minutes for them. If they are stuck, pause them, run `./setup.sh`, and switch them back on. `docs/RUNBOOK.md` has the exact commands.

## Rules

- No IP addresses, usernames, tokens or other secrets are stored in this repo.
- To change a tool version, change `versions.json` only. The role and the self-check both read it.
