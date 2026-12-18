#!/usr/bin/env bash
# One command to build standard self-hosted GitHub Actions runners.
#   ./setup.sh                       one runner (asks for its IP and admin user)
#   ./setup.sh -i <inventory file>   many runners, in a rolling rollout
# It asks for anything it needs that is not already set, then runs the
# Ansible role in ansible/. Safe to run again: it only fixes what is wrong.
set -euo pipefail

cd "$(dirname "$0")/ansible"

if ! command -v ansible-playbook >/dev/null 2>&1; then
  echo "ansible-playbook is not installed. Install it with: sudo apt-get install -y ansible" >&2
  exit 1
fi

# Many runners: if an inventory file is given with -i, Ansible reads the
# runners from it, so there is no single runner's IP or user to ask for.
uses_own_inventory=false
for arg in "$@"; do
  case "$arg" in -i|--inventory|-i*|--inventory=*) uses_own_inventory=true ;; esac
done

# One runner: where it is, and who to log in as
if [ "$uses_own_inventory" = false ]; then
  if [ -z "${RUNNER_HOST:-}" ]; then read -rp "Runner IP or hostname: " RUNNER_HOST; fi
  if [ -z "${RUNNER_USER:-}" ]; then read -rp "Admin user on the runner (with sudo): " RUNNER_USER; fi
  export RUNNER_HOST RUNNER_USER
fi

# Only needed the first time, to register the runner with GitHub
if [ -z "${RUNNER_REPO_URL:-}" ]; then
  read -rp "Repo URL, e.g. https://github.com/<owner>/<repo> (Enter to skip if already registered): " RUNNER_REPO_URL
fi
if [ -z "${RUNNER_TOKEN:-}" ]; then
  read -rsp "Runner registration token (Enter to skip if already registered): " RUNNER_TOKEN; echo
fi
# An empty value means "not given", so the role only asks for it if it is really needed
if [ -n "$RUNNER_REPO_URL" ]; then export RUNNER_REPO_URL; else unset RUNNER_REPO_URL; fi
if [ -n "$RUNNER_TOKEN" ]; then export RUNNER_TOKEN; else unset RUNNER_TOKEN; fi

ansible-playbook site.yml --ask-become-pass "$@"
