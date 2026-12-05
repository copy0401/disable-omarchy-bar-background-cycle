#!/usr/bin/env bash
# Undo install.sh: restore the real omarchy-bar for the Omarchy shell and
# remove the shim. ~/.bash_profile is backed up before it is edited.
set -euo pipefail

profile="$HOME/.bash_profile"
shim_dir="$HOME/.local/libexec/omarchy-shim"

if [ -f "$profile" ]; then
  backup="$profile.bak.$(date +%Y%m%d-%H%M%S)"
  cp "$profile" "$backup"
  printf '已備份 %s -> %s\n' "$profile" "$backup"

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
fi

rm -rf "$shim_dir"

resolved="$(bash -lc 'command -v omarchy-bar')"
printf 'login shell 現在解析到：%s\n' "$resolved"
printf '雙擊背景循環已恢復。\n'
