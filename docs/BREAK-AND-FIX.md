# Break-and-fix demo

This demo shows that the self-check catches a broken runner, and that re-running the role fixes it. I ran it on my lab runner (Ubuntu 24.04 VM in VMware).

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

**Step 3: Fix the runner.** From WSL, I re-ran the setup for the Vault part only:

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
