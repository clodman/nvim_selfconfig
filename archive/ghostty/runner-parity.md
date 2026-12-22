# Runner backends: side by side

Two backends, picked at startup by `$TMUX`:

- **tmux**: `lua/plugins/vimux.lua` (vimux + vim-tmux-navigator)
- **Ghostty**: `lua/runner.lua` (Ghostty AppleScript; aerospace tiles the window)

✗ = missing in that backend. **Diff** column = what to settle when homogenizing.

## Runner lifecycle

| Feature | tmux | Ghostty | Diff |
|---|---|---|---|
| Where it runs | Split pane in nvim's tmux window (`VimuxUseNearest=1`: reuses an existing neighbour pane) | Separate Ghostty window | by design |
| `<leader>tt`, no runner | Opens pane, focus stays in nvim | Opens window **and focuses it** | focus differs |
| `<leader>tt`, runner exists | `VimuxTogglePane`: moves pane ⇄ own tmux window (hide/show) | Raises/focuses the window | toggle vs focus |
| Remembers visibility | `vimux_want_hidden`: auto-created runner matches last `tt` state | ✗ (always a window) | — |
| Auto-open on first command | Yes (pane or hidden window, per last `tt`) | Yes, without stealing focus | — |
| Survives nvim restart | Tagged `@vimux-runner` pane, found anywhere in session | Runner id in `stdpath("state")/runner/id`, checked alive | — |
| Several nvims | Share first tagged pane in session | Share one window; last nvim to send "claims" it | — |
| Start directory | tmux default (nvim's pane path) | oil's dir if in oil buffer, else nvim cwd | ✗ oil-awareness in tmux |
| `<leader>tq` close | `VimuxCloseRunner` (kills pane) | Closes Ghostty terminal | — |

## Sending commands

| Feature | tmux | Ghostty | Diff |
|---|---|---|---|
| Transport | `tmux send-keys`, prefixed by reset seq `C-u` | `input text` (bracketed paste) + enter | tmux clears line first; Ghostty doesn't |
| `<leader>ts` prompt | `VimuxPromptCommand` | `vim.ui.input`, shellcmd completion | completion only in Ghostty |
| `<leader>tr` run last | `VimuxRunLastCommand` (vimux tracks) | `last_cmd`, per nvim session | — |
| `<leader>te` send line/selection (REPL) | ✗ | Yes | ✗ tmux |
| `:!cmd` → runner | `RunnerBang` via `<CR>` cmap | same | — |
| `:RunnerBang` | Yes | Yes | — |
| `<leader>bf` gcc/g++ current file | via `RunnerBang` | same | — |
| Error reporting | vimux's own | `vim.notify` on AppleScript failure | — |

## make / quickfix

| Feature | tmux | Ghostty | Diff |
|---|---|---|---|
| `:make` → `RunnerMake` (abbrev), `<leader>bm` | Yes | Yes | — |
| Output capture | `tee` + `.done` marker file | `tee` + `.done` written via `mv` (atomic) | — |
| Relative paths resolved from | nvim's cwd | runner shell's `pwd` (recorded in `.done`) | Ghostty more correct |
| Errors → `copen`+`cfirst`, else `cclose`+notify | Yes | Yes (via `M.load_quickfix`) | — |
| Poll timeout | 5 min | 5 min | — |
| `make` typed **in runner shell** → nvim quickfix | ✗ | Yes (`~/.zshrc` wrapper over RPC) | ✗ tmux |

## Output capture (`<leader>ty`)

| Feature | tmux | Ghostty | Diff |
|---|---|---|---|
| Source | `tmux capture-pane -p` (visible screen only) | `write_screen_file` (screen **+ scrollback**) | long output cut in tmux |
| Parser | inline `python3`, between last two `❯` prompts | Lua, same rule | python dep in tmux |
| Side effects | none | clipboard saved/restored around capture | — |
| Result | scratch buffer (`buftype=nofile`) | same | — |

## Navigation / going back to nvim

| Feature | tmux | Ghostty | Diff |
|---|---|---|---|
| `C-h/j/k/l` | vim-tmux-navigator: seamless nvim splits ⇄ tmux panes | plain nvim window moves | by design |
| Runner → nvim | `C-h/j/k/l` (tmux.conf `is_vim` binds) | `C-x C-t` in runner shell (zsh widget) | different keys |
| Open `file:line` in nvim from runner (`e`) | ✗ | Yes (RPC; jumps to line, raises nvim) | ✗ tmux |
| WM integration | tmux panes/windows | aerospace tiling | by design |

## Shell side (`~/.zshrc`)

| Feature | tmux | Ghostty |
|---|---|---|
| Env marker for runner shell | ✗ | `NVIM_GHOSTTY_RUNNER` = state dir |
| `e`, `make` wrapper, `C-x C-t` | ✗ | Yes |
| State shared with nvim | ✗ | `state/runner/{id,return,server}` |

## Gaps to close (summary)

tmux lacks: `<leader>te`, oil start dir, shell `e`/`make`/jump-back helpers, scrollback in `ty`, qf paths from runner cwd, `ts` completion.
Ghostty lacks: hide/show toggle (`tt` only focuses), remembered visibility, line-clear before send.
Decide: should `tt` focus the runner on first open (Ghostty) or stay in nvim (tmux)?
