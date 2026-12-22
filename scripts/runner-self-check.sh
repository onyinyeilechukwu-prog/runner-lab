#!/usr/bin/env bash
# Runner self-check: checks that this runner has every tool in versions.json,
# at the right version. It checks ALL tools, then fails at the end with a list
# that names each missing or wrong tool.
#
#   bash scripts/runner-self-check.sh [path/to/versions.json]
#
# Run it as the user that runs the jobs (ghrunner). The runner-self-check
# workflow runs it on every check; you can also run it by hand on a runner.
set -uo pipefail

versions="${1:-versions.json}"
if ! command -v jq >/dev/null 2>&1; then
  echo "jq is MISSING: the self-check needs jq to read $versions" >&2
  exit 1
fi
if [ ! -r "$versions" ]; then
  echo "Cannot read $versions" >&2
  exit 1
fi

# The version a tool must print, read from versions.json
apt_expect()    { jq -er --arg k "$1" '.apt[$k].expect' "$versions"; }
docker_expect() { jq -er --arg k "$1" '.docker[$k].expect' "$versions"; }
download()      { jq -er --arg k "$1" --arg f "$2" '.downloads[$k][$f]' "$versions"; }

# Rootless Docker: the runner gives jobs DOCKER_HOST; set it when run by hand
export DOCKER_HOST="${DOCKER_HOST:-unix:///run/user/$(id -u)/docker.sock}"

problems=()

# check NAME EXPECTED COMMAND...
# Runs COMMAND, and checks that its output contains EXPECTED as a whole version.
check() {
  local name="$1" expected="$2"; shift 2
  if ! command -v "$1" >/dev/null 2>&1; then
    printf '%-17s MISSING   (expected %s)\n' "$name" "$expected"
    problems+=("$name is MISSING (expected $expected)")
    return
  fi
  local output pattern got
  # "|| true": a tool that is installed but broken must not stop the whole check
  output="$("$@" 2>&1 | head -n 5)" || true
  pattern="(^|[^0-9.])${expected//./\\.}([^0-9]|\$)"
  if grep -Eq "$pattern" <<<"$output"; then
    printf '%-17s OK        %s\n' "$name" "$expected"
  else
    got="$(grep -m 1 . <<<"$output" || true)"   # first line that is not empty
    printf '%-17s WRONG     expected %s, got: %s\n' "$name" "$expected" "$got"
    problems+=("$name has the WRONG VERSION: expected $expected, got: $got")
  fi
}

# present PACKAGE: checks that an apt package is installed (no version to compare)
present() {
  if dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q "install ok installed"; then
    printf '%-17s OK        installed\n' "$1"
  else
    printf '%-17s MISSING   (apt package not installed)\n' "$1"
    problems+=("$1 is MISSING (apt package not installed)")
  fi
}

echo "Versions from: $versions"
echo "Tool              Result    Details"
echo "----------------- --------- ----------------------------------------"

# Ubuntu packages
check git        "$(apt_expect git)"             git --version
check curl       "$(apt_expect curl)"            curl --version
check jq         "$(apt_expect jq)"              jq --version
check tar        "$(apt_expect tar)"             tar --version
check gzip       "$(apt_expect gzip)"            gzip --version
check zip        "$(apt_expect zip)"             zip -v
check unzip      "$(apt_expect unzip)"           unzip -v
check make       "$(apt_expect make)"            make --version
check python3.12 "$(apt_expect python3.12)"      python3.12 --version
check xz         "$(apt_expect xz-utils)"        xz --version
check zstd       "$(apt_expect zstd)"            zstd --version
check gcc        "$(apt_expect build-essential)" gcc --version
check git-lfs    "$(apt_expect git-lfs)"         git lfs version
check ssh        "$(apt_expect openssh-client)"  ssh -V
check gpg        "$(apt_expect gnupg)"           gpg --version
check shellcheck "$(apt_expect shellcheck)"      shellcheck --version
present ca-certificates
present libicu74
present uidmap
present dbus-user-session

# python3.12-venv and pip: create a real venv, then ask its pip for its version
venv_dir="$(mktemp -d)"
if command -v python3.12 >/dev/null 2>&1 && python3.12 -m venv "$venv_dir/v" >/dev/null 2>&1; then
  printf '%-17s OK        python3.12 -m venv works\n' "python3.12-venv"
  check pip "$(apt_expect python3-pip-whl)" "$venv_dir/v/bin/pip" --version
else
  printf '%-17s MISSING   (python3.12 -m venv failed)\n' "python3.12-venv"
  problems+=("python3.12-venv is MISSING (python3.12 -m venv failed)")
fi
rm -rf "$venv_dir"

# Downloaded tools
check node  "v$(download node version)" node --version
check npm   "$(download node npm)"      npm --version
check vault "v$(download vault version)" vault version
check gh    "$(download gh version)"    gh --version

# Docker (rootless)
check docker     "$(docker_expect docker-ce)"            docker version --format '{{.Server.Version}}'
check buildx     "$(docker_expect docker-buildx-plugin)" docker buildx version
check containerd "$(docker_expect containerd.io)"        containerd --version

# The runner itself: it updates itself, so accept the version in versions.json or newer.
# Find the runner's bin folder: go up from this script through its parent
# processes until one of them is the runner's Runner.Worker; Runner.Listener
# is in the same folder. If that fails, use the job's work folder, then
# the default install folder.
minimum_runner="$(download runner version)"
runner_bin=""
pid=$PPID
while [ -n "$pid" ] && [ "$pid" -gt 1 ]; do
  exe="$(readlink -f "/proc/$pid/exe" 2>/dev/null || true)"
  if [ "$(basename "$exe")" = "Runner.Worker" ]; then runner_bin="$(dirname "$exe")"; break; fi
  pid="$(ps -o ppid= -p "$pid" 2>/dev/null | tr -d ' ')"
done
if [ ! -x "$runner_bin/Runner.Listener" ] && [ -n "${RUNNER_WORKSPACE:-}" ]; then
  runner_bin="${RUNNER_WORKSPACE%/_work/*}/bin"
fi
if [ ! -x "$runner_bin/Runner.Listener" ]; then
  runner_bin="$HOME/actions-runner/bin"
fi
if [ -x "$runner_bin/Runner.Listener" ]; then
  runner_version="$("$runner_bin/Runner.Listener" --version 2>/dev/null || true)"
  lowest="$(printf '%s\n%s\n' "$minimum_runner" "$runner_version" | sort -V | head -n 1)"
  if [ -n "$runner_version" ] && [ "$lowest" = "$minimum_runner" ]; then
    printf '%-17s OK        %s (minimum %s)\n' "runner" "$runner_version" "$minimum_runner"
  else
    printf '%-17s WRONG     expected %s or newer, got: %s\n' "runner" "$minimum_runner" "$runner_version"
    problems+=("runner is TOO OLD: expected $minimum_runner or newer, got: $runner_version")
  fi
else
  printf '%-17s MISSING   (could not find Runner.Listener)\n' "runner"
  problems+=("runner: could not find Runner.Listener to read its version")
fi

# Result
echo
summary="${GITHUB_STEP_SUMMARY:-/dev/null}"
host="${RUNNER_NAME:-$(hostname)}"
if [ "${#problems[@]}" -eq 0 ]; then
  echo "All tools are present at the right version."
  echo "### ✅ Runner self-check passed on $host" >> "$summary"
  exit 0
fi

echo "Runner self-check FAILED on $host: ${#problems[@]} problem(s):"
echo "### ❌ Runner self-check failed on $host" >> "$summary"
for p in "${problems[@]}"; do
  echo "  - $p"
  [ -n "${GITHUB_ACTIONS:-}" ] && echo "::error title=Runner self-check::$p"
  echo "- $p" >> "$summary"
done
exit 1
