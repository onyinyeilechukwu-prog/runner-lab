# Runner toolchain standard — v1.2.0

Every self-hosted GitHub Actions runner must have these tools at these versions. This makes a job pass or fail the same way on any runner.

- **OS:** Ubuntu 24.04 LTS, x86_64
- **Runner user:** `ghrunner` (non-root, no sudo, not in the `docker` group)
- **Runner label:** `toolchain-v1`

**How versions are pinned:** Node, Vault and gh come from their official releases at an exact version, and each download is checked with SHA-256. Ubuntu packages come from apt. An apt version has up to three parts, `epoch:upstream-ubuntu_revision`. For example, git `1:2.43.0-1ubuntu7.3` has epoch `1`, upstream version `2.43.0` and Ubuntu revision `1ubuntu7.3`. The role installs each package as `name=epoch:upstream-*` (shown in the "Role pin" column). The `*` accepts any Ubuntu revision, so Ubuntu security updates still install, but a different upstream version never matches, so it is never installed by accident. The self-check compares only the upstream version that the tool prints (for example `2.43.0` from `git --version`) and ignores the Ubuntu revision. So when a security update changes git from `1ubuntu7.3` to `1ubuntu7.4`, the self-check stays green. If Ubuntu ever ships a new upstream version, the self-check goes red on purpose, so that someone reviews it and changes the pin in this file and in the role.

## 1. Tools used by the example workflows

| Tool | Pinned version | Source | Role pin | Check command → expected output | Why |
|---|---|---|---|---|---|
| git | 2.43.0 | apt | `git=1:2.43.0-*` | `git --version` → `2.43.0` | `actions/checkout` uses it to clone the repo |
| curl | 8.5.0 | apt | `curl=8.5.0-*` | `curl --version` → `8.5.0` | release-helper "Call an API" step; downloads |
| jq | 1.7.1 | apt | `jq=1.7.1-*` | `jq --version` → `jq-1.7` | node-ci reads `package.json`; release-helper reads Vault's JSON. The installed package is 1.7.1, but Ubuntu's build prints `jq-1.7`, so the self-check expects `jq-1.7`. |
| tar | 1.35 | apt | `tar=1.35+dfsg-*` | `tar --version` → `1.35` | node-ci packs `dist-$VERSION.tgz` |
| gzip | 1.12 | apt | `gzip=1.12-*` | `gzip --version` → `1.12` | `tar -z` calls gzip to compress |
| zip | 3.0 | apt | `zip=3.0-*` | `zip -v` → `3.0` | Makes release zips (pairs with unzip) |
| unzip | 6.0 | apt | `unzip=6.0-*` | `unzip -v` → `6.0` | release-helper unpacks the previous release |
| make | 4.3 | apt | `make=4.3-*` | `make --version` → `4.3` | python-ci runs `make lint` |
| Node.js | 22.24.0 (LTS) | nodejs.org + SHA-256 | exact version | `node --version` → `v22.24.0` | node-ci expects Node 22 LTS |
| npm | 10.9.9 | bundled with Node | comes with Node | `npm --version` → `10.9.9` | node-ci runs `npm ci` and `npm test` |
| python3.12 | 3.12.3 | apt | `python3.12=3.12.3-*` | `python3.12 --version` → `3.12.3` | python-ci |
| python3.12-venv | 3.12.3 | apt | `python3.12-venv=3.12.3-*` | `python3.12 -m venv <dir>` works | python-ci creates `.venv`. Ubuntu ships venv as a separate package. |
| pip | 24.0 | apt `python3-pip-whl` (installed with python3.12-venv) | `python3-pip-whl=24.0+dfsg-*` | `.venv/bin/pip --version` → `pip 24.0` | python-ci runs `.venv/bin/pip install`. venv copies this pip into every new `.venv`. |
| Vault CLI | 2.2.2 | releases.hashicorp.com + SHA-256 | exact version | `vault version` → `v2.2.2` | release-helper reads a secret |
| gh (GitHub CLI) | 2.106.1 | GitHub release + SHA-256 | exact version | `gh --version` → `2.106.1` | release-helper downloads the previous release |

## 2. Tools added (not called directly, but needed)

| Tool | Pinned version | Source | Role pin | Check command → expected output | Why |
|---|---|---|---|---|---|
| Docker Engine, rootless | 29.10.2 | Docker apt repo (`docker-ce`, `docker-ce-cli`, `docker-ce-rootless-extras`, `docker-buildx-plugin`) | `docker-ce=5:29.10.2-*` (same for `docker-ce-cli` and `docker-ce-rootless-extras`) | `docker version --format '{{.Server.Version}}'` → `29.10.2` | Many of our CI jobs build images, so the runners need Docker. The normal setup adds the user to the `docker` group, but that group can tell Docker to do anything as root, which would break the no-sudo rule. In rootless mode, Docker runs with only `ghrunner`'s normal permissions, so jobs can build and run images but cannot change the rest of the machine. |
| uidmap | 4.13 | apt | `uidmap=1:4.13+dfsg1-*` | `newuidmap` exists | Rootless Docker needs it. It lets a container's "root" user act as `ghrunner` on the real machine. |
| dbus-user-session | 1.14.10 | apt | `dbus-user-session=1.14.10-*` | package installed | Rootless Docker runs as a background service owned by `ghrunner`, and that needs a user session. |
| GitHub Actions runner | 2.338.2 or newer | GitHub release + SHA-256 | 2.338.2 at install, then auto-update | `Runner.Listener --version` → `2.338.2` or higher | The runner agent itself. Auto-update stays on, and the self-check accepts 2.338.2 or newer. If auto-update were turned off, GitHub would stop sending jobs to the runner 30 days after each new runner release, unless someone updated it by hand every time. With auto-update on, GitHub keeps it current, and 2.338.2 is the oldest version we have tested. |
| ca-certificates | not pinned (latest from Ubuntu) | apt | `ca-certificates`, always the latest | package installed | Every HTTPS call (curl, git, npm, pip) needs it. It is the list of certificate authorities the runner trusts. Ubuntu ships new upstream versions of it on purpose, to add new authorities and remove unsafe ones, so keeping an old copy would be a security risk. It is the only apt package that is not pinned. |
| libicu74 | 74.2 | apt | `libicu74=74.2-*` | package installed | The runner will not start without it |
| xz-utils | 5.4.5 | apt | `xz-utils=5.6.1+really5.4.5-*` | `xz --version` → `5.4.5` | Unpacks Node's `.tar.xz` download. Ubuntu names the package 5.6.1 but ships 5.4.5 code, so the self-check expects `5.4.5`. |
| zstd | 1.5.5 | apt | `zstd=1.5.5+dfsg2-*` | `zstd --version` → `1.5.5` | `actions/cache` uses it. A cache made with zstd cannot be restored on a runner without it. |
| build-essential (gcc 13.3) | 12.10ubuntu1 | apt | `build-essential=12.10ubuntu1*` | `gcc --version` → `13.3` | Some npm and pip packages compile native code. build-essential pulls in gcc, and Ubuntu updated gcc from 13.2 to 13.3 (`13.3.0-6ubuntu2~24.04.2`), so the self-check expects `13.3`. |
| git-lfs | 3.4.1 | apt | `git-lfs=3.4.1-*` | `git lfs version` → `3.4.1` | Needed for `actions/checkout` with `lfs: true` |
| openssh-client | 9.6p1 | apt | `openssh-client=1:9.6p1-*` | `ssh -V` → `9.6p1` | Git over SSH |
| gnupg | 2.4.4 | apt | `gnupg=2.4.4-*` | `gpg --version` → `2.4.4` | Checks signatures |
| shellcheck | 0.9.0 | apt | `shellcheck=0.9.0-*` | `shellcheck --version` → `0.9.0` | Lints our setup and self-check scripts |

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
