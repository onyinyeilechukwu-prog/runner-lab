# Runner toolchain standard — v1.4.0

Every self-hosted GitHub Actions runner must have these tools at these versions. This makes a job pass or fail the same way on any runner.

- **OS:** Ubuntu 24.04 LTS, x86_64
- **Runner user:** `ghrunner` (non-root, no sudo, not in the `docker` group)
- **Runner label:** `toolchain-v1`

**Where the versions are:** every version and SHA-256 fingerprint is written in one file only, `versions.json` at the top of the repo. The Ansible role installs from it, and the self-check checks against it. To change a version, change `versions.json` only. This file explains which tools are needed and why.

**How versions are pinned:** Node, Vault, gh and the runner come from their official releases at an exact version, and each download is checked against the SHA-256 in `versions.json`. Ubuntu packages come from apt. An apt version has up to three parts, `epoch:upstream-ubuntu_revision`. For example, git `1:2.43.0-1ubuntu7.3` has epoch `1`, upstream version `2.43.0` (the version from git's own makers) and Ubuntu revision `1ubuntu7.3` (Ubuntu's security fixes). `versions.json` pins each package as `epoch:upstream-*`, for example `git=1:2.43.0-*`. The `*` accepts any Ubuntu revision, so Ubuntu security updates still install, but a different upstream version never matches, so it is never installed by accident. The self-check compares only the version the tool prints (the `expect` value in `versions.json`, for example `2.43.0` from `git --version`), so a security update does not turn it red. If Ubuntu ever ships a new upstream version, the self-check goes red on purpose, so that someone reviews it and changes `versions.json`.

## 1. Tools used by the example workflows

| Tool | Source | Check command | Why |
|---|---|---|---|
| git | apt | `git --version` | `actions/checkout` uses it to clone the repo |
| curl | apt | `curl --version` | release-helper "Call an API" step; downloads |
| jq | apt | `jq --version` | node-ci reads `package.json`; release-helper reads Vault's JSON; the self-check reads `versions.json`. Ubuntu's build prints a shorter version than the package version, so `versions.json` stores the printed text as `expect`. |
| tar | apt | `tar --version` | node-ci packs `dist-$VERSION.tgz` |
| gzip | apt | `gzip --version` | `tar -z` calls gzip to compress |
| zip | apt | `zip -v` | Makes release zips (pairs with unzip) |
| unzip | apt | `unzip -v` | release-helper unpacks the previous release |
| make | apt | `make --version` | python-ci runs `make lint` |
| Node.js | nodejs.org + SHA-256 | `node --version` | node-ci expects Node 22 LTS |
| npm | bundled with Node | `npm --version` | node-ci runs `npm ci` and `npm test` |
| python3.12 | apt | `python3.12 --version` | python-ci |
| python3.12-venv | apt | `python3.12 -m venv <dir>` works | python-ci creates `.venv`. Ubuntu ships venv as a separate package. |
| pip | apt `python3-pip-whl` (installed with python3.12-venv) | `.venv/bin/pip --version` | python-ci runs `.venv/bin/pip install`. venv copies this pip into every new `.venv`. |
| Vault CLI | releases.hashicorp.com + SHA-256 | `vault version` | release-helper reads a secret |
| gh (GitHub CLI) | GitHub release + SHA-256 | `gh --version` | release-helper downloads the previous release |

## 2. Tools added (not called directly, but needed)

| Tool | Source | Check command | Why |
|---|---|---|---|
| Docker Engine, rootless | Docker apt repo (`docker-ce`, `docker-ce-cli`, `docker-ce-rootless-extras`) | `docker version --format '{{.Server.Version}}'` | Many of our CI jobs build images, so the runners need Docker. The normal setup adds the user to the `docker` group, but that group can tell Docker to do anything as root, which would break the no-sudo rule. In rootless mode, Docker runs with only `ghrunner`'s normal permissions, so jobs can build and run images but cannot change the rest of the machine. |
| docker-buildx-plugin | Docker apt repo | `docker buildx version` | `docker build` uses it to build images. Pinned so every runner builds images the same way. |
| containerd.io | Docker apt repo | `containerd --version` | Docker Engine runs every container through containerd. Pinned so it cannot change on its own. |
| uidmap | apt | package installed | Rootless Docker needs it. It lets a container's "root" user act as `ghrunner` on the real machine. |
| dbus-user-session | apt | package installed | Rootless Docker runs as a background service owned by `ghrunner`, and that needs a user session. |
| GitHub Actions runner | GitHub release + SHA-256 | `Runner.Listener --version` | The runner program itself. Auto-update stays on, and the self-check accepts the version in `versions.json` or newer. If auto-update were turned off, GitHub would stop sending jobs to the runner 30 days after each new runner release, unless someone updated it by hand every time. With auto-update on, GitHub keeps it current, and the version in `versions.json` is the oldest one we have tested. |
| ca-certificates | apt, always the latest (not pinned) | package installed | Every HTTPS call (curl, git, npm, pip) needs it. It is the list of certificate authorities the runner trusts. Ubuntu ships new upstream versions of it on purpose, to add new authorities and remove unsafe ones, so keeping an old copy would be a security risk. It is the only package that is not pinned, so it is not in `versions.json`. |
| libicu74 | apt | package installed | The runner will not start without it |
| xz-utils | apt | `xz --version` | Unpacks Node's `.tar.xz` download. Ubuntu names the package after a newer version than the code it ships, so `versions.json` stores the printed version as `expect`. |
| zstd | apt | `zstd --version` | `actions/cache` uses it. A cache made with zstd cannot be restored on a runner without it. |
| build-essential (gcc) | apt | `gcc --version` | Some npm and pip packages compile native code. build-essential pulls in gcc, so the self-check checks the gcc version. |
| git-lfs | apt | `git lfs version` | Needed for `actions/checkout` with `lfs: true` |
| openssh-client | apt | `ssh -V` | Git over SSH |
| gnupg | apt | `gpg --version` | Checks signatures |
| shellcheck | apt | `shellcheck --version` | Lints our setup and self-check scripts |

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
- I confirmed every apt version in this file on the VM with `dpkg-query -W` and `apt-cache policy`, and the pip version by creating a venv and running `pip --version`.
- On the rebuilt VM, gcc was `13.3.0`, not 13.2, because Ubuntu updated it. I corrected the gcc line.
- Between two checks, Ubuntu's automatic security updates moved ca-certificates from `20240203` to `20261130ubuntu0.24.04.1`. The first role run then refused to downgrade it. That is why ca-certificates is not pinned.

Docker was added after the mentor review, so it was not part of this manual test. The Ansible role installs it, and the Week 3 self-check verifies it.
