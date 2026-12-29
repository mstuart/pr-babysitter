#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMPDIR="$(mktemp -d)"
trap 'rm -rf "$TMPDIR"' EXIT

STUB_DIR="$TMPDIR/stubs"
mkdir -p "$STUB_DIR"

cat > "$STUB_DIR/gh" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
case "${1:-}" in
  auth)
    case "${2:-}" in
      status) exit 0 ;;
      token) echo "stub-token"; exit 0 ;;
    esac
    ;;
  api)
    if [ "${2:-}" = "graphql" ]; then
      echo '0'
      exit 0
    fi
    if [ "${2:-}" = "user" ]; then
      if [ "${3:-}" = "--jq" ]; then
        echo 'stub-user'
      else
        echo '{"login":"stub-user"}'
      fi
      exit 0
    fi
    ;;
  pr)
    case "${2:-}" in
      list) printf '%s\n' '[{"number":42,"title":"Handle \"quoted\" input","labels":[]}]'; exit 0 ;;
      view) echo 'MERGEABLE'; exit 0 ;;
      checks)
        printf 'unit tests\tfail\t2s\t\nformat\tpass\t1s\t\n'
        exit 1
        ;;
    esac
    ;;
esac
echo "unexpected gh call: $*" >&2
exit 9
STUB

cat > "$STUB_DIR/git" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
case "$*" in
  "remote get-url origin") echo "https://github.com/owner/repo.git"; exit 0 ;;
esac
echo "unexpected git call: $*" >&2
exit 9
STUB

cat > "$STUB_DIR/claude" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
echo "claude stub"
STUB

cat > "$STUB_DIR/launchctl" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
if [ "${1:-}" = "list" ]; then
  exit 1
fi
echo "unexpected launchctl call: $*" >&2
exit 9
STUB

chmod +x "$STUB_DIR"/*

WORK="$TMPDIR/work"
mkdir -p "$WORK"
cd "$WORK"

PATH="$STUB_DIR:/usr/bin:/bin" BABYSITTER_PATH="$STUB_DIR" HOME="$TMPDIR/home" "$ROOT/bin/babysitter" init > "$TMPDIR/init.out"
[ -f .babysitterrc ]
grep -q 'BABYSITTER_REPO="owner/repo"' .babysitterrc
grep -q 'BABYSITTER_AUTHOR=' .babysitterrc

PATH="$STUB_DIR:/usr/bin:/bin" BABYSITTER_PATH="$STUB_DIR" HOME="$TMPDIR/home" "$ROOT/bin/babysitter" --version | grep -q '^babysitter '
PATH="$STUB_DIR:/usr/bin:/bin" BABYSITTER_PATH="$STUB_DIR" HOME="$TMPDIR/home" "$ROOT/bin/babysitter" --help | grep -q 'babysitter doctor'
PATH="$STUB_DIR:/usr/bin:/bin" BABYSITTER_PATH="$STUB_DIR" HOME="$TMPDIR/home" "$ROOT/bin/babysitter" doctor > "$TMPDIR/doctor.out"
grep -q 'read-only' "$TMPDIR/doctor.out"
grep -q 'Doctor completed without blocking failures' "$TMPDIR/doctor.out"

PATH="$STUB_DIR:/usr/bin:/bin" BABYSITTER_PATH="$STUB_DIR" HOME="$TMPDIR/home" "$ROOT/bin/babysitter" status > "$TMPDIR/status.out"
grep -Fq 'Handle "quoted" input' "$TMPDIR/status.out"
grep -Fq '1 failing' "$TMPDIR/status.out"

# Doctor should flag command strings that would be unsafe for unattended automation,
# without executing them.
cat >> .babysitterrc <<'CONF'
BABYSITTER_TEST_CMD="git push"
CONF
PATH="$STUB_DIR:/usr/bin:/bin" BABYSITTER_PATH="$STUB_DIR" HOME="$TMPDIR/home" "$ROOT/bin/babysitter" doctor > "$TMPDIR/doctor-warn.out"
grep -q 'potentially destructive' "$TMPDIR/doctor-warn.out"

echo "smoke ok"
