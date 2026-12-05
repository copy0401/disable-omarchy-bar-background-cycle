#!/usr/bin/env bash
# Disable the Omarchy bar's double-click background cycle.
#
# The Omarchy shell (Quickshell) runs bar actions through `bash -lc`, so a shim
# on the login-shell PATH can swallow the one call the double-click gesture
# makes (`omarchy-bar background cycle`) while forwarding everything else to the
# real command. Nothing in /usr/share/omarchy is modified, so package updates
# do not undo it.
set -euo pipefail

shim_dir="$HOME/.local/libexec/omarchy-shim"
shim="$shim_dir/omarchy-bar"
profile="$HOME/.bash_profile"

# 1. Install the shim.
install -d -m 0755 "$shim_dir"
cat > "$shim" <<'SHIM'
#!/bin/bash
# Shadow the packaged omarchy-bar for login shells, which is how the Omarchy
# shell runs bar actions (`bash -lc`). Swallow the bar's double-click
# `background cycle`; forward everything else to the real command.
real="${OMARCHY_PATH:-/usr/share/omarchy}/bin/omarchy-bar"
[[ -x $real ]] || real=/usr/bin/omarchy-bar

if [[ $# -eq 2 && $1 == background && $2 == cycle ]]; then
  exit 0
fi

exec "$real" "$@"
SHIM
chmod 0755 "$shim"

# 2. Prepend the shim directory in ~/.bash_profile.
#    Any previous version of the block (marked, or the older unmarked one) is
#    removed first, so this is safe to run more than once.
touch "$profile"
python3 - "$profile" <<'PY'
import pathlib, re, sys

p = pathlib.Path(sys.argv[1])
text = p.read_text()
text = re.sub(
    r'\n?# >>> omarchy-bar-shim >>>.*?# <<< omarchy-bar-shim <<<\n?',
    '\n', text, flags=re.S,
)
text = re.sub(
    r'\n?# The Omarchy shell runs bar actions through.*?\nunset omarchy_shim\n?',
    '\n', text, flags=re.S,
)
p.write_text(text)
PY

cat >> "$profile" <<'PROFILE'
# >>> omarchy-bar-shim >>>
# Omarchy's bar runs its actions through `bash -lc`, which reads this file, so
# this shim is only in login-shell PATH. Interactive terminals keep the real
# omarchy-bar. Remove this block and the shim directory to undo.
if [ -d "$HOME/.local/libexec/omarchy-shim" ]; then
  case ":$PATH:" in
    *":$HOME/.local/libexec/omarchy-shim:"*) ;;
    *) PATH="$HOME/.local/libexec/omarchy-shim${PATH:+:$PATH}" ;;
  esac
  export PATH
fi
# <<< omarchy-bar-shim <<<
PROFILE

# 3. Verify a fresh login shell (what Quickshell uses) resolves the shim.
resolved="$(bash -lc 'command -v omarchy-bar')"
if [ "$resolved" = "$shim" ]; then
  printf 'OK: login shells resolve omarchy-bar to %s\n' "$resolved"
  printf '目前背景：%s（雙擊已停用；手動循環：/usr/share/omarchy/bin/omarchy-bar background cycle）\n' \
    "$(bash -lc 'omarchy-bar background')"
else
  printf 'FAIL: login shell resolved omarchy-bar to %s\n' "$resolved" >&2
  exit 1
fi
