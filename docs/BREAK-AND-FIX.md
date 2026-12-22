# Break-and-fix demo

These demos show that the self-check catches a broken runner (a missing tool, and a wrong version), and that re-running the role fixes it. I ran it on my lab runner (Ubuntu 24.04 VM in VMware).

## Test 1: Remove a tool, see the self-check go red, re-run the role, see it go green

**Goal:** show that the self-check goes red when a tool is missing, and that re-running the role fixes it.

**Step 1: Break the runner.** On the VM, I removed Vault:

```bash
sudo rm /usr/local/bin/vault
```

This deletes the `vault` command, so the runner no longer has a tool from `docs/TOOLS.md`.

**Step 2: Run the self-check.** On GitHub: Actions > runner-self-check > Run workflow.

**Result: red.** The run failed and named the missing tool: `vault is MISSING (expected v2.2.2)`.

![Self-check failed: vault is missing (1 of 2)](evidence/week4-1a-selfcheck-red-vault-missing.png)

*Evidence: `week4-1a-selfcheck-red-vault-missing.png`*

![Self-check failed: vault is missing (2 of 2)](evidence/week4-1b-selfcheck-red-vault-missing.png)

*Evidence: `week4-1b-selfcheck-red-vault-missing.png`*

**Step 3: Fix the runner.** From the control node, I re-ran the setup for the Vault part only:

```bash
./setup.sh --tags vault
```

`--tags vault` runs only the tasks of the role that install Vault. The play recap showed `changed=1`: the role found the missing Vault link and put it back, and changed nothing else.

![setup.sh --tags vault: changed=1](evidence/week4-2-setup-tags-vault-changed-1.png)

*Evidence: `week4-2-setup-tags-vault-changed-1.png`*

**Step 4: Run the self-check again.**

**Result: green.** Every tool, including Vault, was OK.

![Self-check passed after the fix (1 of 2)](evidence/week4-3a-selfcheck-green-after-fix.png)

*Evidence: `week4-3a-selfcheck-green-after-fix.png`*

![Self-check passed after the fix (2 of 2)](evidence/week4-3b-selfcheck-green-after-fix.png)

*Evidence: `week4-3b-selfcheck-green-after-fix.png`*

## Test 2: Install a wrong version, see the self-check go red, re-run the role, see it go green

**Step 1: Break the runner with a wrong version.** On the VM, I downloaded an older release of gh (2.105.0) and pointed the `gh` command at it:

```bash
cd /tmp
curl -fsSLO https://github.com/cli/cli/releases/download/v2.105.0/gh_2.105.0_linux_amd64.tar.gz
tar -xzf gh_2.105.0_linux_amd64.tar.gz
sudo ln -sf /tmp/gh_2.105.0_linux_amd64/bin/gh /usr/local/bin/gh
gh --version
```

`curl` downloads the older gh, `tar` unpacks it, and `ln -sf` points `/usr/local/bin/gh` at it instead of the pinned version. `gh --version` then prints `gh version 2.105.0`, so gh is present, but at the wrong version.

**Step 2: Run the self-check.** On GitHub: Actions > runner-self-check > Run workflow.

**Result: red.** The run failed and named the tool with its expected and actual version: `gh has the WRONG VERSION: expected 2.106.1, got: gh version 2.105.0`.

![Self-check failed: gh has the wrong version (1 of 2)](evidence/week4-6a-selfcheck-break.png)

*Evidence: `week4-6a-selfcheck-break.png`*

![Self-check failed: gh has the wrong version (2 of 2)](evidence/week4-6b-selfcheck-break.png)

*Evidence: `week4-6b-selfcheck-break.png`*

**Step 3: Fix the runner.** From the control node, I re-ran the setup for the gh part only:

```bash
./setup.sh --tags gh
```

The play recap showed `changed=1`: the role pointed `gh` back at the pinned version from `versions.json`, and changed nothing else.

![setup.sh --tags gh: changed=1](evidence/week4-7a-selfcheck-fix.png)

*Evidence: `week4-7a-selfcheck-fix.png`*

**Step 4: Run the self-check again.**

**Result: green.** Every tool, including gh, was OK.

![Self-check passed after the gh fix (1 of 2)](evidence/week4-7b-selfcheck-fix.png)

*Evidence: `week4-7b-selfcheck-fix.png`*

![Self-check passed after the gh fix (2 of 2)](evidence/week4-7c-selfcheck-fix.png)

*Evidence: `week4-7c-selfcheck-fix.png`*
