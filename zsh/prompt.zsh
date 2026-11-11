# Standalone native-Zsh version of the mobe2 prompt.
# Uses Zsh's built-in prompt escapes, datetime module, and vcs_info.

zmodload zsh/datetime
autoload -Uz add-zsh-hook vcs_info

# Git branch and working-tree state.
zstyle ':vcs_info:git:*' formats ' %F{blue}%b%c%u%f'
zstyle ':vcs_info:git:*' actionformats ' %F{blue}%b %F{red}(%a)%c%u%f'
# Disable pre-prompt working-tree status checks while keeping branch display.
zstyle ':vcs_info:git:*' check-for-changes false
zstyle ':vcs_info:git:*' stagedstr ' %F{green}●'
zstyle ':vcs_info:git:*' unstagedstr '%F{red}●'

_mobe2_prompt_precmd() {
  vcs_info

  # Local time is formatted by Zsh when it displays the prompt.
  local utc_time
  TZ=UTC strftime -s utc_time '%H:%M:%S'

  # Show username and the machine's IP in SSH sessions.
  local ssh_prefix=''
  if [[ -n ${SSH_CONNECTION-} ]]; then
    local host_ip
    host_ip=$(ipconfig getifaddr en0 2>/dev/null)
    if [[ -z $host_ip ]]; then
      host_ip=$(hostname -I 2>/dev/null | awk '{print $1}')
    fi
    ssh_prefix="%F{red}%n_${host_ip}@%f"
  fi

  # Show the active virtual environment, when present.
  local venv_info=''
  if [[ -n ${VIRTUAL_ENV-} ]]; then
    local venv_name=${VIRTUAL_ENV:t}
    venv_info="%F{blue}(${venv_name})%f"
  fi

  # Preserve the original root/user prompt character and colors.
  local prompt_symbol
  if [[ $UID -eq 0 ]]; then
    prompt_symbol='%F{red}#%f'
  else
    prompt_symbol='%F{green}$%f'
  fi

  PROMPT="${ssh_prefix}%B%F{white}[%D{%H:%M:%S}]%f%b %F{yellow}[${utc_time} UTC]%f %B%F{cyan}%~%f%b${vcs_info_msg_0_:-} ${venv_info}
${prompt_symbol} "
  RPROMPT=''
}

add-zsh-hook precmd _mobe2_prompt_precmd
