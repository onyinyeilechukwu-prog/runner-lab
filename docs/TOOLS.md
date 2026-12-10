# Runner toolchain standard — v1.0.1

Every self-hosted GitHub Actions runner must have these tools at these versions. This makes a job pass or fail the same way on any runner.

- **OS:** Ubuntu 24.04 LTS, x86_64
- **Runner user:** `ghrunner` (non-root, no sudo)
- **Runner label:** `toolchain-v1`

**How versions are pinned:** Ubuntu packages are pinned to their upstream version, and Ubuntu security updates are allowed. Node, Vault, gh and the runner come from the official releases at an exact version, and each download is checked with SHA-256.

## 1. Tools used by the example workflows

| Tool | Pinned version | Source | Check command → expected output | Why |
|---|---|---|---|---|
| git | 2.43.0 | apt | `git --version` → `2.43.0` | `actions/checkout` uses it to clone the repo |
| curl | 8.5.0 | apt | `curl --version` → `8.5.0` | release-helper "Call an API" step; downloads |
| jq | 1.7.1 | apt | `jq --version` → `jq-1.7` (see note in section 3) | node-ci reads `package.json`; release-helper reads Vault's JSON |
| tar | 1.35 | apt | `tar --version` → `1.35` | node-ci packs `dist-$VERSION.tgz` |
| gzip | 1.12 | apt | `gzip --version` → `1.12` | `tar -z` calls gzip to compress |
| zip | 3.0 | apt | `zip -v` → `3.0` | Makes release zips (pairs with unzip) |
| unzip | 6.0 | apt | `unzip -v` → `6.0` | release-helper unpacks the previous release |
| make | 4.3 | apt | `make --version` → `4.3` | python-ci runs `make lint` |
| Node.js | 22.24.0 (LTS) | nodejs.org + SHA-256 | `node --version` → `v22.24.0` | node-ci expects Node 22 LTS |
| npm | 10.9.9 (bundled with Node) | with Node | `npm --version` → `10.9.9` | node-ci runs `npm ci` and `npm test` |
| python3.12 | 3.12.3 | apt | `python3.12 --version` → `3.12.3` | python-ci |
| python3.12-venv | 3.12.3 | apt | `python3.12 -m venv <dir>` works | python-ci creates `.venv`. Ubuntu ships venv as a separate package. |
| Vault CLI | 2.2.2 | releases.hashicorp.com + SHA-256 | `vault version` → `v2.2.2` | release-helper reads a secret |
| gh (GitHub CLI) | 2.106.1 | GitHub release + SHA-256 | `gh --version` → `2.106.1` | release-helper downloads the previous release |

## 2. Tools added (not called directly, but needed)

| Tool | Pinned version | Source | Why |
|---|---|---|---|
| GitHub Actions runner | 2.338.2 | GitHub release + SHA-256 | The runner agent itself (it updates itself) |
| ca-certificates | 20240203 | apt | Every HTTPS call (curl, git, npm, pip) needs it |
| libicu74 | 74.2 | apt | The runner will not start without it |
| xz-utils | 5.4.5 | apt | Unpacks Node's `.tar.xz` download |
| zstd | 1.5.5 | apt | `actions/cache` uses it. A cache made with zstd cannot be restored on a runner without it. |
| build-essential (gcc 13.2) | 12.10ubuntu1 | apt | Some npm and pip packages compile native code |
| git-lfs | 3.4.1 | apt | Needed for `actions/checkout` with `lfs: true` |
| openssh-client | 9.6p1 | apt | Git over SSH |
| gnupg | 2.4.4 | apt | Checks signatures |
| shellcheck | 0.9.0 | apt | Lints our setup and self-check scripts |


## 3. My manual test

I tested this list manually before writing the automation.

1. I built a fresh Ubuntu Server 24.04.4 VM in VMware and created the `ghrunner` user (no sudo).
2. I checked what a fresh install already has.
   - Present: git, curl, jq, tar, gzip, python3.12, xz, zstd, ssh, gpg, libicu74.
   - Missing: zip, unzip, make, node, npm, vault, gh, gcc, git-lfs, shellcheck, python3.12-venv.
3. I installed only the tools on this list. Every SHA-256 check passed.
4. I checked every tool **as `ghrunner`**: all were found, and the versions match this file.
5. I made a test repo, `runner-lab`, with the 3 example workflows plus a tiny Node app and a tiny Python app for them to build and test.
6. I registered the VM as a self-hosted runner on `runner-lab`. I typed the registration token into a hidden prompt, so it was never saved to a file or to git.
7. I ran the 3 example workflows on my runner:

| Workflow | Result | Notes |
|---|---|---|
| node-ci | ✅ Passed | |
| python-ci | ✅ Passed | |
| release-helper | ✅ Passed | I ran a Vault dev server on the same VM, stored a lab-only token as the repo secret `LAB_VAULT_TOKEN`, and created a test release `v0.0.1` with a zip, so the `gh` download and `unzip` steps ran for real. |

**What I found:**
- `jq --version` prints `jq-1.7`, not `1.7.1`, so the self-check must compare the printed text, not the package version.
- Ubuntu Server already includes some tools (git, jq, curl). I kept them on the list, because other Ubuntu images may not include them.