#!/bin/sh
# Run the plugin tests with a clean Vim. Usage: test/run.sh
set -e
cd "$(dirname "$0")/.."

vim -es -u NONE -i NONE -N -S test/test_outliner.vim </dev/null

# :q in the text window must not leave the outline as the last window.
# Vim should exit on `quit`, so the sentinel file is never written. The
# control run removes the WinEnter hook and must write it.
dir=$(mktemp -d)
printf '# One\n' > "$dir/a.md"
run_close() {
  rm -f "$dir/survived"
  vim -es -u NONE -i NONE -N \
    --cmd "set rtp^=$PWD" --cmd 'filetype on' --cmd 'runtime plugin/outliner.vim' \
    -c "edit $dir/a.md" -c 'OutlinerOpen' "$@" -c 'quit' \
    -c "call writefile(['x'], '$dir/survived')" -c 'qall!' </dev/null || true
}
run_close -c 'autocmd! Outliner WinEnter'
[ -f "$dir/survived" ] || { echo "FAIL  quit check control did not run"; rm -rf "$dir"; exit 1; }
run_close
if [ -f "$dir/survived" ]; then
  echo "FAIL  outline_quits_with_last_window"; rm -rf "$dir"; exit 1
fi
echo "ok    outline_quits_with_last_window"
rm -rf "$dir"

# Starting Vim on a markdown file must leave the cursor in the text. Vim picks
# the first window after startup, which is the outline, so the plugin has to
# move it back. The control run removes the VimEnter hook and must fail.
dir=$(mktemp -d)
printf '# One\n' > "$dir/a.md"
startup_window() {
  rm -f "$dir/where"
  vim -es -u NONE -i NONE -N \
    --cmd "set rtp^=$PWD" --cmd 'filetype plugin on' --cmd 'runtime plugin/outliner.vim' \
    --cmd "$1" \
    --cmd "autocmd VimEnter * call writefile([exists('b:outliner_buffer') ? 'outline' : 'text'], '$dir/where')" \
    "$dir/a.md" </dev/null || true
  cat "$dir/where" 2>/dev/null || echo missing
}
control=$(startup_window 'autocmd! Outliner VimEnter')
actual=$(startup_window 'let g:unused = 1')
rm -rf "$dir"
if [ "$control" != "outline" ]; then
  echo "FAIL  startup control did not reproduce the bug ($control)"; exit 1
fi
if [ "$actual" = "text" ]; then
  echo "ok    startup_cursor_in_text"
else
  echo "FAIL  startup_cursor_in_text ($actual)"; exit 1
fi
