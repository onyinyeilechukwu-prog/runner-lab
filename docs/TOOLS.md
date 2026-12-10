# Runner toolchain standard — v1.0.0

**Status:** Draft for mentor review (posted 2026-12-09). If there are no comments within 2 working days, this list is treated as agreed.
**Applies to:** Self-hosted GitHub Actions runners on **Ubuntu 24.04 LTS (x86_64)**.
**Runner user:** `ghrunner`, which is non-root, has no sudo, and is not in the `docker` group.

## Why this file exists

Today our runners do not all have the same tools. A job can pass on one runner and fail on another. This file is the **single list** of what every runner must have, and at which version.
The Ansible role (Week 2) installs exactly this list. The self-check workflow (Week 3) checks exactly this list.

## How versions are pinned

There are two kinds of pin, and they are used for different reasons:

| Install source | What is pinned | Why |
|---|---|---|
| **Ubuntu apt** (`noble` archive) | The **upstream version** (for example jq `1.7.1`). Ubuntu's security revision (`-1ubuntu0.x`) is allowed to update. | Ubuntu 24.04 keeps the same upstream version for its whole life and only backports security fixes. We get the fixes without any surprise version jumps. |
| **Official vendor release** (tarball or zip) | The **exact version + SHA-256 checksum** | Ubuntu's package is too old or missing (Node 22, Vault, gh). A checksum makes sure we install the exact file we reviewed. |

The self-check compares the **upstream version** only, for example `jq-1.7.1`. It does not compare the Ubuntu revision.

## 1. Tools the example workflows use

| Tool | Pinned version | Source | Self-check command | Used by | Why |
|---|---|---|---|---|---|
| git | 2.43.0 | apt | `git --version` | all (`actions/checkout`) | Checkout uses the git CLI when it exists. Without it, checkout falls back to the REST API and loses history and tags. |
| curl | 8.5.0 | apt | `curl --version` | release-helper | The "Call an API" step, and the role uses it to download releases. |
| jq | 1.7.1 | apt | `jq --version` | node-ci, release-helper | Reads `package.json` and Vault's JSON output. |
| tar | 1.35 | apt | `tar --version` | node-ci | Packs `dist-$VERSION.tgz`. |
| gzip | 1.12 | apt | `gzip --version` | node-ci | `tar -z` calls gzip. If gzip is missing, tar fails. |
| zip | 3.0 | apt | `zip -v` | release-helper (making release zips) | Pairs with unzip so jobs can make and open the same format. |
| unzip | 6.0 | apt | `unzip -v` | release-helper | Unpacks the previous release. |
| make | 4.3 | apt | `make --version` | python-ci | `make lint`. |
| Node.js (includes npm) | **22.24.0** (LTS "Jod"), npm as bundled | nodejs.org tarball + SHA-256 | `node --version`, `npm --version` | node-ci | The workflow expects Node 22 LTS. 22.24.0 is the security release of 2026-12-09. Node 22 reaches end of life on **2027-04-30**, so a move to Node 24 must be planned before then (see "Open decisions"). |
| python3.12 | 3.12.3 | apt (`python3.12`) | `python3.12 --version` | python-ci | Ubuntu 24.04's default Python 3.12 package. |
| python3.12-venv | 3.12.3 | apt | `python3.12 -m venv --help` | python-ci | Ubuntu splits `venv` and `ensurepip` into a separate package. Without it, `python3.12 -m venv` fails. |
| Vault CLI | **2.2.2** | releases.hashicorp.com zip + SHA-256 | `vault version` | release-helper | Reads secrets in the release job. Released 2026-11-11, it is the latest Community Edition. |
| GitHub CLI (gh) | **2.106.1** | GitHub release tarball + SHA-256 | `gh --version` | release-helper | Downloads previous releases. Released 2026-12-04. Ubuntu's own package is far too old. |

## 2. Tools I added (not called directly, but needed)

| Tool | Pinned version | Source | Self-check command | Why (one line) |
|---|---|---|---|---|
| GitHub Actions runner | 2.338.2 (starting version) | GitHub release + SHA-256 | file `~/actions-runner/bin/Runner.Listener --version` | This is the agent itself. It updates itself, so this is the version we *install*, not a hard pin. |
| ca-certificates | 20240203 | apt | file `/etc/ssl/certs/ca-certificates.crt` exists | Without it, every HTTPS call (curl, git, npm, pip) fails. |
| libicu74 | 74.2 | apt | `dpkg -s libicu74` | The runner (.NET) will not start without ICU. |
| xz-utils | 5.4.5 (Ubuntu package is named `5.6.1+really5.4.5`) | apt | `xz --version` | Node's official tarball is `.tar.xz`, and many tools ship that way. After the 2024 xz backdoor, Ubuntu rolled the code back to 5.4.5, so the self-check expects 5.4.5. |
| zstd | 1.5.5 | apt | `zstd --version` | `actions/cache` compresses with zstd when it exists. A cache saved on a runner *with* zstd cannot be restored on one *without* it. That is the same "depends on the runner" bug this task is fixing. |
| build-essential (gcc, g++) | 12.10ubuntu1 (gcc 13.2) | apt | `gcc --version` | `npm ci` and `pip install` sometimes compile native code (for example `bcrypt`). |
| git-lfs | 3.4.1 | apt | `git lfs version` | Needed when a repo uses `actions/checkout` with `lfs: true`. |
| openssh-client | 9.6p1 | apt | `ssh -V` | Git over SSH (deploy keys, private submodules). |
| gnupg | 2.4.4 | apt | `gpg --version` | Checks signatures on downloads and signed commits or tags. |
| shellcheck | 0.9.0 | apt | `shellcheck --version` | Lints our own setup and self-check scripts. |

## 3. Considered and *not* added in v1

| Tool | Decision | Reason |
|---|---|---|
| **docker** | Not on the standard runner (open decision) | Membership of the `docker` group gives root on the host, and that breaks the "no sudo" rule. Options: (a) rootless Docker for `ghrunner`, or (b) a separate runner pool with the label `docker`. None of the three example workflows needs Docker. |
| pip / python3-pip (system-wide) | Not added | Ubuntu 24.04 blocks system-wide `pip install` (PEP 668). Jobs must use a venv, which `python3.12-venv` provides. |
| yq | Not added | No current job uses it. Add it when one does. |

## 4. Rules for every runner

1. Jobs run as `ghrunner` and **never** need sudo. If a job needs a tool, the tool goes on this list. The job does not install it.
2. Tools in `/usr/local/bin` are owned by root, so jobs cannot overwrite them.
3. The runner gets the label `toolchain-v1`. When this list changes, the version and the label change together (for example `toolchain-v2`). Jobs can then ask for the toolchain they were tested on.
4. Changing a version = a pull request that changes this file, the role's variables and the self-check together.

## 5. Open decisions for the mentor

1. **Docker:** rootless Docker on every runner, or a separate pool?
2. **Node 22 end of life (2027-04-30):** plan the move to Node 24 LTS in Q1 2027?
3. **Runner self-update:** leave it on (simplest), or turn it off and pin, so that the self-check also covers the runner version?

## Change log

| Version | Date | Change |
|---|---|---|
| 1.0.0 | 2026-12-09 | First list. Node pinned to 22.24.0 (security release of the same day). |
