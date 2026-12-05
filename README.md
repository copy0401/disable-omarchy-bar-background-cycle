# disable-omarchy-bar-background-cycle

停用 Omarchy 上方面板（bar）「左鍵雙擊切換背景」的手勢。

Omarchy 的雙擊會把 bar 背景在 `none → glassy → opaque` 之間循環，而且**沒有設定可以關閉**。這個 repo 用一個只影響登入 shell 的 `omarchy-bar` shim 攔截這個呼叫，不動 `/usr/share/omarchy/`，所以 `omarchy update` 不會把設定蓋掉，其他 `omarchy bar ...` 子指令與終端機操作也不受影響。

```text
雙擊 bar ──▶ bash -lc "omarchy-bar background cycle"
                    │
                    ├─ shim 看到 background cycle ──▶ exit 0（什麼都不做）
                    │
                    └─ 其他任何參數 ──────────────▶ 真正的 omarchy-bar
```

## 測試環境

- Omarchy 4.6.0-1
- Quickshell 0.3.2（`Util.execDetached` 以 `bash -lc` 執行 bar 動作）
- GNU bash 5.3

## 快速開始

```bash
git clone https://github.com/copy0401/disable-omarchy-bar-background-cycle.git
bash disable-omarchy-bar-background-cycle/install.sh
```

不想 clone 的話，把下方〈安裝〉的完整指令貼進終端機即可。

## 運作原理

1. `Bar.qml` 的雙擊手勢直接呼叫 `Util.execDetached("omarchy-bar background cycle")`，沒有可設定的開關。
2. `Util.execDetached` 實際執行 `env -u MALLOC_CONF bash -lc "omarchy-bar background cycle"`，也就是 **login shell**。
3. login shell 會讀 `~/.bash_profile`，安裝指令在檔案裡把 shim 目錄排到 `PATH` 最前面。
4. shim 只在參數剛好是 `background cycle` 時 `exit 0`；其他參數原樣 `exec` 給真正的 `/usr/share/omarchy/bin/omarchy-bar`。
5. 一般終端機的互動 shell 是**非 login**（而 `~/.bashrc` 對非互動 shell 會提早 return），不會繼承這個 login-shell 的 `PATH`，所以你在終端機手動執行 `omarchy bar ...` 仍是真指令。

整個過程沒有修改 `/usr/share/omarchy/` 的任何檔案。

## 安裝

<details>
<summary><strong>完整指令（可直接貼上終端機）</strong></summary>

```bash
#!/usr/bin/env bash
set -euo pipefail

shim_dir="$HOME/.local/libexec/omarchy-shim"
shim="$shim_dir/omarchy-bar"
profile="$HOME/.bash_profile"

# 1. 建立 shim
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

# 2. 在 ~/.bash_profile 前置 shim 目錄（先移除舊版區塊，可重複執行）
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

# 3. 用新開的 login shell 驗證（就是 Quickshell 走的路徑）
resolved="$(bash -lc 'command -v omarchy-bar')"
if [ "$resolved" = "$shim" ]; then
  printf 'OK: login shells resolve omarchy-bar to %s\n' "$resolved"
  printf '目前背景：%s（雙擊已停用；手動循環：/usr/share/omarchy/bin/omarchy-bar background cycle）\n' \
    "$(bash -lc 'omarchy-bar background')"
else
  printf 'FAIL: login shell resolved omarchy-bar to %s\n' "$resolved" >&2
  exit 1
fi
```

</details>

安裝會建立：

- `~/.local/libexec/omarchy-shim/omarchy-bar`：攔截用的 shim
- `~/.bash_profile` 末尾的 `# >>> omarchy-bar-shim >>>` 區塊

指令是**幂等**的：重複執行不會重複加入區塊，也會自動清掉舊版（無標記）的區塊。

## 驗證

```bash
[ "$(bash -lc 'command -v omarchy-bar')" = "$HOME/.local/libexec/omarchy-shim/omarchy-bar" ] \
  && echo "shim 生效中" || echo "shim 未生效"
```

成功時 `install.sh` 會印出類似：

```text
OK: login shells resolve omarchy-bar to /home/<user>/.local/libexec/omarchy-shim/omarchy-bar
目前背景：opaque（雙擊已停用；手動循環：/usr/share/omarchy/bin/omarchy-bar background cycle）
```

之後雙擊 bar 背景不會再循環。

## 還原

用 repo 內的腳本：

```bash
bash disable-omarchy-bar-background-cycle/uninstall.sh
```

或把下方完整指令貼進終端機：

<details>
<summary><strong>完整指令（可直接貼上終端機）</strong></summary>

```bash
#!/usr/bin/env bash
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
```

</details>

還原後預期輸出：

```text
login shell 現在解析到：/usr/share/omarchy/bin/omarchy-bar
雙擊背景循環已恢復。
```

不必重啟 shell：Quickshell 每次雙擊都會新開一個 `bash -lc`，會重新讀取已還原的 `~/.bash_profile`。

## 手動循環背景

shim 只攔截雙擊那條路徑。要刻意循環背景時，直接呼叫真正的執行檔：

```bash
/usr/share/omarchy/bin/omarchy-bar background cycle
```

或指定固定背景：

```bash
/usr/share/omarchy/bin/omarchy-bar background opaque
/usr/share/omarchy/bin/omarchy-bar background glassy
/usr/share/omarchy/bin/omarchy-bar background none
```

## 注意事項與限制

- **只支援 bash**：安裝依賴 `~/.bash_profile` 與 `bash -lc`。若你改用 zsh/fish 當 shell，請自行調整對應的 login-shell 設定。
- **未來 Omarchy 若改變執行方式**：目前 `Util.execDetached` 使用 `bash -lc`。若之後改成非 login shell，shim 不會生效，可把 `PATH` 區塊改放 `~/.config/uwsm/env.d/`（但那會讓終端機也攔到）。
- **執行檔路徑**：shim 優先使用 `${OMARCHY_PATH}/bin/omarchy-bar`，找不到時退回 `/usr/bin/omarchy-bar`。
- **不影響更新**：沒有修改 `/usr/share/omarchy/`，`omarchy update` 不會覆蓋。
- **只停用雙擊**：`omarchy bar` 的其他子指令（`position`、`set`、`get` 等）都照常轉發。

## 疑難排解

| 症狀 | 檢查 |
| --- | --- |
| 雙擊仍會循環 | `bash -lc 'command -v omarchy-bar'` 是否指向 `~/.local/libexec/omarchy-shim/omarchy-bar` |
| shim 沒生效 | `~/.bash_profile` 是否有 `# >>> omarchy-bar-shim >>>` 區塊；shim 是否為可執行檔 |
| 想確認攔截邏輯 | 直接執行 `~/.local/libexec/omarchy-shim/omarchy-bar background cycle`，應無輸出且 exit code 為 0 |
| 要暫時恢復 | `bash uninstall.sh`，或執行 `rm -rf ~/.local/libexec/omarchy-shim` 並移除 `~/.bash_profile` 的區塊 |

## 檔案

| 檔案 | 用途 |
| --- | --- |
| `install.sh` | 安裝 shim 與 `~/.bash_profile` 設定，並自我驗證 |
| `uninstall.sh` | 備份 `~/.bash_profile`、移除區塊與 shim，恢復原本行為 |
