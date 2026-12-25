#
# ~/.bashrc
#

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

alias ls='ls --color=auto'
alias grep='grep --color=auto'
PS1='[\u@\h \W]\$ '

if [[ $- == *i* ]]; then
fastfetch
fi


# Added by Antigravity CLI installer
export PATH="/home/subhodeep/.local/bin:$PATH"
