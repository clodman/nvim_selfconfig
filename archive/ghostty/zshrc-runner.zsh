# nvim Ghostty runner (~/.config/nvim/lua/runner.lua). NVIM_GHOSTTY_RUNNER
# is nvim's runner state dir (return = nvim's terminal id, server = socket).
#   C-x C-t                     jump back to nvim
#   e [file[:line[:col]]] ...   open in that nvim (no args: cwd in oil)
#   make [args]                 real make, output also -> nvim quickfix
if [[ -n $NVIM_GHOSTTY_RUNNER ]]; then
  e() {
    local server f q="'"
    server=$(<"$NVIM_GHOSTTY_RUNNER/server") 2>/dev/null \
      || { echo "e: no nvim to talk to" >&2; return 1 }
    for f in "${@:-.}"; do
      # absolute path (nvim's cwd may differ); '' escapes ' in vim strings
      nvim --server "$server" --remote-expr \
        "v:lua.require'runner'.open_from_shell('${${f:a}//$q/$q$q}')" </dev/null >/dev/null
    done
  }
  make() {
    local server log rc n q="'"
    log=$(mktemp -t runner-make)
    command make "$@" 2>&1 | tee "$log"
    rc=${pipestatus[1]}
    # nvim parses the log from $PWD (relative paths) and deletes it
    if server=$(<"$NVIM_GHOSTTY_RUNNER/server") 2>/dev/null &&
       n=$(nvim --server "$server" --remote-expr \
         "v:lua.require'runner'.load_quickfix('${log//$q/$q$q}', '${PWD//$q/$q$q}')" </dev/null 2>/dev/null); then
      # </dev/null: a tty on stdin makes the client emit terminal queries
      n=${n//[^0-9]/}
      (( n > 0 )) && echo "\n→ $n error(s) in nvim quickfix"
    else
      rm -f "$log"
    fi
    return rc
  }
  _nvim_runner_back() {
    local id
    id=$(<"$NVIM_GHOSTTY_RUNNER/return") 2>/dev/null || return
    osascript -e 'on run argv' \
      -e 'tell application "Ghostty" to focus terminal id (item 1 of argv)' \
      -e 'end run' "$id" >/dev/null 2>&1
  }
  zle -N _nvim_runner_back
  bindkey '^X^T' _nvim_runner_back
fi
