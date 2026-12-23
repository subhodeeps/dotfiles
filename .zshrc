# ~/.zshrc: Arch Linux (ThinkPad)

# --- PATH ---
typeset -U path fpath   # no duplicates
path=("$HOME/.local/bin" $path)
export PATH

# --- Greeting: starts first and draws while the rest of this file loads ---
# It needs 91 columns, and 27 lines with the prompt below. A smaller window starts without it,
# and so does the terminal of VS Code.
_greeting_fits() { [[ $TERM_PROGRAM != vscode ]] && (( COLUMNS >= 91 && LINES >= 32 )) }
[[ -t 1 ]] && _greeting_fits && exec {_greeting}< <(fastfetch </dev/null >$TTY 2>/dev/null; print)   # a line when it is done

# --- The first prompt: Starship works it out while the rest of this file loads ---
exec {_first_left}< <(STARSHIP_SHELL=zsh starship prompt --terminal-width=$COLUMNS 2>/dev/null)
exec {_first_right}< <(STARSHIP_SHELL=zsh starship prompt --right --terminal-width=$COLUMNS 2>/dev/null)

# --- Oh My Zsh ---
export ZSH="$HOME/.oh-my-zsh"
zstyle ':omz:update' mode disabled   # it asks GitHub before the first prompt (~105 ms); see _omz_news below
ZSH_DISABLE_COMPFIX=true
ZSH_AUTOSUGGEST_MANUAL_REBIND=1     # bind widgets once, not before every prompt
ZSH_COMPDUMP="$HOME/.cache/zsh/zcompdump-$ZSH_VERSION"
[[ -d $HOME/.cache/zsh ]] || mkdir -p "$HOME/.cache/zsh"
# The completions load after the first prompt (_late). Until then, keep what Oh My Zsh and the tools ask for.
compinit() { : }
_late_defs=()
compdef() { _late_defs+=("${(j: :)${(q)@}}") }
plugins=(git)   # the others load after the first prompt, see _late
source $ZSH/oh-my-zsh.sh
# It tells the terminal the folder before each prompt, which takes 60 ms on macOS. The terminals do that themselves.
precmd_functions=(${precmd_functions:#omz_termsupport_cwd})

# --- Environment ---
export EDITOR=micro

# --- Modern replacements ---
alias ls='lsd'
alias l='lsd -l'
alias la='lsd -a'
alias ll='lsd -la'
alias lt='lsd --tree'
alias cat='bat --paging=never'
alias less='bat'
export MANPAGER="sh -c 'col -bx | bat -l man -p'"
export MANROFFOPT="-c"

# nvtop has no themes and takes the colors of the terminal: purple instead of cyan while it runs, as in btop
nvtop() { print -n '\e]4;6;#bb6dc3\a'; command nvtop "$@"; print -n '\e]104;6\a' }

# --- Tool init (cached; the file name carries the tool's version and date, so upgrades refresh it) ---
zmodload -F zsh/stat b:zstat
_cache_init() {  # _cache_init <name> <command...>
  local bin=${commands[$1]} dir="$HOME/.cache/zsh" f
  local -a mtime
  [[ -n $bin ]] && zstat -A mtime +mtime -- "$bin" || return
  f="$dir/$1-init-${bin:A:h:h:t}-$mtime[1].zsh"
  if [[ ! -s $f ]]; then
    command rm -f "$dir/$1-init"*(N)
    "${@:2}" >| "$f.$$" && command mv -f "$f.$$" "$f" && zcompile "$f"
  fi
  [[ -s $f ]] && source "$f"
}
_cache_init zoxide   zoxide init zsh
# Work out the continuation prompt when it is needed, not at every start (~10 ms).
_starship_init() { starship init zsh | sed "s/^PROMPT2=\"\(.*\)\"\$/PROMPT2='\1'/" }
_cache_init starship _starship_init
# Run Starship once for each prompt, the left and the right side at the same time, and keep the text. zsh builds the
# prompt again at each step of a resize, and with Starship in it the prompt was missing for 40 ms each time.
_starship_left=$PROMPT _starship_right=$RPROMPT
_starship_run() {
  local right
  if [[ -n $_first_left ]]; then
    IFS= read -rd '' -u $_first_left _prompt_left; IFS= read -rd '' -u $_first_right _prompt_right
    exec {_first_left}<&- {_first_right}<&-; unset _first_left _first_right
    [[ -n $_prompt_left ]] && return
  fi
  exec {right}< <(print -rn -- "${(e)_starship_right}")
  _prompt_left=${(e)_starship_left}
  IFS= read -rd '' -u $right _prompt_right; exec {right}<&-
}
precmd_functions+=(_starship_run)
PROMPT='$_prompt_left' RPROMPT='$_prompt_right'

# --- After the first prompt: what is needed only when you type ---
_late() {
  zle -F $1; exec {1}<&-
  local p fast=-C
  # Trust the completion cache (-C) unless a completion folder changed since it was written.
  for p in $fpath; do [[ $p -nt $ZSH_COMPDUMP ]] && fast= && command rm -f "$ZSH_COMPDUMP" && break; done
  unfunction compinit compdef; autoload -Uz compinit; compinit ${=fast} -u -d "$ZSH_COMPDUMP"
  for p in $_late_defs; do eval "compdef $p"; done; unset _late_defs
  for p in custom/plugins/zsh-autosuggestions plugins/zsh-interactive-cd plugins/zsh-navigation-tools; do
    source $ZSH/$p/${p:t}.plugin.zsh
  done
  _cache_init fzf fzf --zsh   # after the navigation tools, for Ctrl+R; replaces the slower Oh My Zsh fzf plugin
  source $ZSH/custom/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.plugin.zsh   # has to be the last one
  _zsh_autosuggest_start
  unfunction _late
  _omz_news &>/dev/null </dev/null &!
}
if [[ -t 0 ]]; then exec {_late_fd}</dev/null; zle -F $_late_fd _late; unset _late_fd; fi
# Once a day, look for a new version of Oh My Zsh. The next terminals show a line about it until it is installed.
_omz_file="$HOME/.cache/zsh/omz-news"
_omz_news() {
  local -a checked=($_omz_file(N.mh-24)); (( $#checked )) && return
  local new=$(GIT_TERMINAL_PROMPT=0 git -C $ZSH ls-remote --quiet origin HEAD)
  [[ -n $new ]] || return
  [[ ${new%%[[:space:]]*} == $(git -C $ZSH rev-parse HEAD) ]] && : >| $_omz_file || print 'Oh My Zsh has an update: omz update' >| $_omz_file
}

# thefuck is slow (Python) — load it on first use only.
fuck() { unfunction fuck; eval "$(thefuck --alias)"; fuck "$@"; }

# --- LaTeX: in Claude Code, and at the prompt (type $E = mc^2$ and press Enter) ---
(( $+commands[purrtex] )) && alias claude='purrtex claude'
# book FILE: a PDF or EPUB file in bookokrat (Ctrl+Shift+O in Kitty opens one named on the screen in a split)
book() { bookokrat --zen-mode $1 }
[[ -r ~/Documents/purrtex/purrtex.zsh ]] && source ~/Documents/purrtex/purrtex.zsh

# --- Let the greeting finish before the first prompt ---
# If the window becomes too small for it, clear it, because the terminal would wrap the logo and the text.
# Draw it again when it fits. The first command removes it, because later it cannot be cleared without the output.
if [[ -t 1 ]]; then
  if [[ -n $_greeting ]]; then
    read -ru $_greeting; exec {_greeting}<&-; _greeting=1
  elif _greeting_fits; then   # a tiled window can get its size only now
    fastfetch </dev/null 2>/dev/null; _greeting=1
  else
    _greeting=0
  fi
  # The screen and the history, before the prompt: in Kitty 3J clears both.
  _greeting_clear() { zle && zle -I; print -n '\e[H\e[J\e[3J' }
  # Draw when the size has not changed for 0.15 s, so once after a drag.
  _greeting_wait() {
    _greeting_size=$COLUMNS.$LINES
    exec {_greeting_timer}< <(sleep 0.15); zle -F $_greeting_timer _greeting_draw
  }
  _greeting_draw() {
    zle -F $1; exec {_greeting_timer}<&-; unset _greeting_timer
    (( ! _greeting )) && _greeting_fits || return 0
    [[ $_greeting_size == $COLUMNS.$LINES ]] || { _greeting_wait; return 0 }
    _greeting=1; _greeting_clear
    print -n '\e]133;C\a'   # output starts: otherwise the terminal can take it for the prompt and erase it at the next resize
    fastfetch </dev/null 2>/dev/null
    zle -R
  }
  TRAPWINCH() {
    if _greeting_fits; then
      (( _greeting || ${+_greeting_timer} )) || _greeting_wait
    elif (( _greeting )); then
      _greeting=0; _greeting_clear; zle && zle -R
    fi
    return 0
  }
  # Enter: the prompt and the command move to the top.
  _greeting_finish() {
    (( _greeting )) && [[ -n $BUFFER ]] || return 0
    _greeting=0; _greeting_clear; zle -R
  }
  _greeting_end() {
    add-zle-hook-widget -d line-finish _greeting_finish
    unfunction TRAPWINCH; preexec_functions=(${preexec_functions:#_greeting_end})
    (( ${+_greeting_timer} )) && { zle -F $_greeting_timer; exec {_greeting_timer}<&-; unset _greeting_timer }
    return 0
  }
  autoload -Uz add-zle-hook-widget && add-zle-hook-widget line-finish _greeting_finish
  preexec_functions+=(_greeting_end)
  TRAPWINCH
fi
[[ -t 1 && -s $_omz_file && $_omz_file -nt $ZSH/.git/FETCH_HEAD ]] && command cat $_omz_file
true
