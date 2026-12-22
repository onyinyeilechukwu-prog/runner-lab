# Runbook: rolling out the standard runner

This runbook is for the engineer who applies this repo to the real self-hosted runners. It builds each runner from `docs/TOOLS.md` with one command, and proves it with the self-check workflow.

## What you need

- **The runner:** Ubuntu 24.04 LTS, x86_64, with an admin user that has sudo, and SSH open.
- **An Ansible control node:** the machine where Ansible is installed and where you run the setup. It needs Ansible, a copy of this repo, and an SSH key copied to the runner (`ssh-copy-id <admin user>@<runner IP>`).
- **GitHub:** admin access to the repo or organization the runner will serve, to get a registration token.
- **Internet access from the runner** to: archive.ubuntu.com, security.ubuntu.com, download.docker.com, nodejs.org, releases.hashicorp.com and github.com.

## Roll out one runner

1. **Check that Ubuntu's automatic updates are not running** on the runner. A fresh machine often runs them right after it boots, and they lock apt. On the runner:
   ```bash
   pgrep -af /usr/bin/unattended-upgrade || echo "No update running"
   ```
   Go on when it prints `No update running`. If an update keeps running for more than 15 minutes, it is stuck: pause the automatic updates with `sudo systemctl stop apt-daily.timer apt-daily-upgrade.timer apt-daily.service apt-daily-upgrade.service`, and switch them back on after step 3 with `sudo systemctl start apt-daily.timer apt-daily-upgrade.timer`.
2. **Get a registration token.** GitHub: Settings > Actions > Runners > New self-hosted runner. Copy the code after `--token`. It expires after 1 hour, so do step 3 straight away.
3. **Run the setup.** From the repo folder on the control node:
   ```bash
   ./setup.sh
   ```
   Enter the runner's IP, the admin user, the repo URL and the token. Enter the sudo password at `BECOME password:`. A first build takes 10 to 30 minutes and must end with `failed=0`. If your terminal still has an old `RUNNER_TOKEN` from an earlier run, clear it first with `unset RUNNER_TOKEN`, so the script asks for the new one.
4. **Check it on GitHub.** Settings > Actions > Runners shows the runner as Idle, with the labels `self-hosted`, `linux`, `X64` and `toolchain-v1`.
5. **Run the self-check.** Actions > runner-self-check > Run workflow. It must be green, and its table must show every tool as OK.
6. **Run the example workflows.** node-ci and python-ci: Actions > the workflow > Run workflow. Both must be green.

   release-helper also reads a secret from Vault, so Vault must be running first. In the lab, Vault runs in dev mode on the runner itself:
   1. **Start Vault** on the runner, and leave this terminal open:
      ```bash
      vault server -dev -dev-root-token-id="lab-root-token" -dev-listen-address="127.0.0.1:8200"
      ```
      `-dev` runs a practice Vault that keeps everything in memory, so it forgets all secrets when it stops or the machine restarts. Never use it for real secrets. `-dev-listen-address` makes it listen only on the runner itself, at the `VAULT_ADDR` that release-helper uses. `-dev-root-token-id` sets its admin token to the made-up value `lab-root-token`.
   2. **Seed the secret** in a second terminal on the runner:
      ```bash
      export VAULT_ADDR=http://127.0.0.1:8200
      export VAULT_TOKEN=lab-root-token
      vault kv put secret/demo api_url=https://api.example.test
      ```
      This stores the secret `secret/demo`, with the key `api_url`, that release-helper reads. `api.example.test` is a reserved test address that does not exist.
   3. **Give GitHub the token** once per repo: Settings > Secrets and variables > Actions > New repository secret, name `LAB_VAULT_TOKEN`, value `lab-root-token`. This is only the lab dev token. It opens nothing but the practice Vault above. On real runners, `VAULT_ADDR` points at the company's Vault and the token comes from the security team.
   4. **Run release-helper:** Actions > release-helper > Run workflow. It must be green, and its "Read a secret from Vault" step must print `https://api.example.test`.

   After the machine restarts, repeat steps 1 and 2, because the dev Vault forgets its secrets.

## Lab rebuild from scratch (tested)

I followed this runbook on my lab runner (Ubuntu 24.04 VM in VMware) to prove that a fresh machine becomes a complete runner with one command.

**Step 1: Start from a fresh machine.** In VMware, I restored the VM to Snapshot1, which was taken right after installing Ubuntu Server 24.04 and SSH, before any runner tools were installed.

**Step 2: Copy my SSH key to the fresh VM**, so Ansible can log in:

```bash
ssh-copy-id <admin user>@<VM IP>
```

**Step 3: Run the one command:**

```bash
./setup.sh
```

It asked for the VM's IP, the admin user, the repo URL and a new runner registration token from GitHub. The token was typed into a hidden prompt and was not saved anywhere.

**Result:** the whole role ran on the fresh machine and finished with no failures:

```
PLAY RECAP ****************************************************************************************
runner                     : ok=39   changed=29   unreachable=0    failed=0    skipped=1    rescued=0    ignored=0
```

`changed=29` shows that the role installed and set up everything on the empty machine. `failed=0` shows that nothing went wrong.

![Fresh rebuild: play recap with changed=29 and failed=0](evidence/week4-4-fresh-rebuild-play-recap.png)

*Evidence: `week4-4-fresh-rebuild-play-recap.png`*

**Step 4: Run the self-check on the rebuilt runner.** On GitHub: Actions > runner-self-check > Run workflow.

**Result: green.** Every tool was present at the right version.

![Self-check passed on the rebuilt runner](evidence/week4-5-selfcheck-green-after-rebuild.png)

*Evidence: `week4-5-selfcheck-green-after-rebuild.png`*

## Roll out to many runners (rolling rollout)

The setup changes runners in batches: 1 runner, then 10, then 25% at a time. If any runner fails, it stops before the next batch, so the rest keep working.

1. **List the runners** in an inventory file outside this repo (it holds IPs, so never commit it), for example `~/runners.ini`. Each name must be different, because it becomes the runner's name on GitHub.
   ```ini
   [runners]
   runner-001 ansible_host=<IP> ansible_user=<automation user>
   runner-002 ansible_host=<IP> ansible_user=<automation user>
   ```
2. **Make sure Ansible can log in.** The runners should be created from the company's base template or image, which already contains the automation user, its SSH key, and sudo for that user. Then nothing has to be done on each runner. Only for a few runners without such a template, copy the key to each one: `ssh-copy-id <user>@<IP>`.
3. **Get one registration token.** It registers all the runners, for 1 hour.
4. **Run the setup once:** `./setup.sh -i ~/runners.ini`, and enter the repo URL, the token and the sudo password.
5. **If it stops,** fix the runner named at the end of the output and run the same command again. Finished runners are skipped. If the token expired, run `unset RUNNER_TOKEN` first and use a new one.
6. **Check:** every runner is Idle on GitHub, and the self-check and example workflows are green.

## Check a runner at any time

- **Self-check:** `runner-self-check.yml` runs by itself every day at 06:17 UTC, and you can start it at any time with Actions > runner-self-check > Run workflow. A red run lists every missing or wrong tool by name. Each run checks the one runner that picks up the job, so with many runners, a daily run checks one of them. To check a specific runner, run `./setup.sh` against it: it reports anything it has to fix.
- **From another repo:** other repos can run the same self-check without copying it, by adding this job to one of their workflows:
  ```yaml
  jobs:
    runner-self-check:
      uses: onyinyeilechukwu-prog/runner-lab/.github/workflows/runner-self-check.yml@main
  ```
  The checks are in `scripts/runner-self-check.sh` and the versions in `versions.json`, so there is one copy to maintain. If this repo moves to the company organization, change `TOOLCHAIN_REPO` at the top of `runner-self-check.yml`.
- **Fix a runner that has drifted:** run `./setup.sh` again (press Enter for the repo URL and token, because the runner is already registered). It only changes what is wrong. To fix one tool only, add its tag, for example `./setup.sh --tags vault`.

## Change a tool version

Every version and SHA-256 fingerprint is written once, in `versions.json` at the top of the repo. The role installs from it, and the self-check checks against it, so a change is one edit in one file:
1. In `versions.json`, change the tool's `pin` and `expect` (apt or Docker packages), or its `version` and `sha256` (downloaded tools).
2. Open a pull request. The self-check runs on push and checks a runner against the new values.
3. Roll it out with `./setup.sh` (or `./setup.sh -i <inventory file>`), one batch at a time.

## Roll back

If a rebuilt runner fails the self-check or an example workflow, take it out of service: GitHub > Settings > Actions > Runners > the runner > Remove, or on the runner `sudo systemctl stop` the `actions.runner.*` service. Jobs go to the other runners. Fix the cause, then run `./setup.sh` again with a new token.

## Problems and fixes

| What you see | Cause | Fix |
|---|---|---|
| `Could not get lock /var/lib/dpkg/lock-frontend ... (unattended-upgr)` | Ubuntu's automatic updates are running, or are stuck. | Wait for them to finish, or pause them: `sudo systemctl stop apt-daily.timer apt-daily-upgrade.timer apt-daily.service apt-daily-upgrade.service`, run `./setup.sh` again, then `sudo systemctl start apt-daily.timer apt-daily-upgrade.timer`. |
| `TimeoutError` or `FAILED - RETRYING` on a download | The network is slow or dropped the connection. | The role retries 5 times. If it still fails, check the runner's internet access and run `./setup.sh` again. |
| `Show why registration failed` with a message about the token | The token expired (1 hour) or was already used. | Run `unset RUNNER_TOKEN`, get a new token, and run `./setup.sh` again. |
| `RUNNER_HOST is not set` (or `RUNNER_USER`, `RUNNER_REPO_URL`, `RUNNER_TOKEN`) | A value was not given. | Run `./setup.sh` and answer the question, or `export` the value first. |
| `This playbook is for Ubuntu 24.04 on x86_64 only` | The machine is the wrong OS or chip type. | Use an Ubuntu 24.04 x86_64 machine. |
| `Permission denied (publickey,password)` | The SSH key is not on the runner, or the user name is wrong. | `ssh-copy-id <admin user>@<runner IP>`, and check the user name. |
| The runner shows Offline on GitHub | The runner service stopped, or the machine is off. | On the runner: `sudo systemctl status 'actions.runner.*'`, then `sudo systemctl restart 'actions.runner.*'`. |

## Challenge: Ubuntu's automatic updates lock apt

**What happened:** on a fresh machine, Ubuntu starts its automatic security updates (`unattended-upgrades`) soon after booting. While they run, apt is locked, and only one program can install packages at a time. The first time I ran the setup on the fresh VM, it failed with:

```
E: Could not get lock /var/lib/dpkg/lock-frontend. It is held by process 6436 (unattended-upgr)
```

The update then froze and held the lock for many hours. I added a step to the role that waits up to 15 minutes for the automatic update to finish, but the frozen update did not finish, so the setup still could not install packages.

**What I did:** before running the setup, I paused the automatic updates on the VM, stopped the frozen update, ran the setup, and then switched the automatic updates back on.

**What to do if this happens to you.** There are two options.

**Option 1: let the automatic updates finish first.** Check on the runner whether an update is running:

```bash
pgrep -af /usr/bin/unattended-upgrade || echo "No update running"
```

If it prints `No update running`, run the setup. If it shows a running update, wait a few minutes and check again. This is the best option when the update is making progress.

**Option 2: pause the automatic updates while the setup runs.** Use this when the update is stuck, for example when it is still running after 15 minutes. On the runner:

```bash
sudo systemctl stop apt-daily.timer apt-daily-upgrade.timer
sudo systemctl stop apt-daily.service apt-daily-upgrade.service
```

The first line pauses the timers that start the automatic updates. The second line stops an update that is already running.

If an update is still running after that, stop it by its process number (the number shown by `pgrep`):

```bash
sudo kill -9 <process number>
```

Then make sure apt is healthy:

```bash
sudo dpkg --configure -a
sudo apt-get check
```

`dpkg --configure -a` finishes any package that was half installed. `apt-get check` must finish without any line starting with `E:`.

Now run `./setup.sh` from the control node. When it has finished, switch the automatic updates back on, on the runner:

```bash
sudo systemctl start apt-daily.timer apt-daily-upgrade.timer
```

Do not leave the automatic updates turned off. They are how the runner keeps getting Ubuntu's security fixes.
