# Flox activation for interactive shells.
#
# Activates the default base environment from FloxHub (jbayer/default) in run
# mode. Override it per container with $FLOX_AUTOACTIVATE_DEFAULT, or set it
# empty to skip it. The project environment is not handled here: the
# in-place activation installs Flox's prompt hook, and Flox's native
# auto-activation then activates any allowed .flox environment at or above the
# current directory (and deactivates it when you leave).
#
# Activation waits until just before the first prompt (PROMPT_COMMAND): bash
# sources /etc/bash.bashrc before ~/.bashrc, which resets PS1, so activating
# any earlier would lose flox's prompt indicator. This lives in /etc because
# the devcontainer mounts a persistent volume over /home/flox.

FLOX_AUTOACTIVATE_DEFAULT="${FLOX_AUTOACTIVATE_DEFAULT-jbayer/default}"

if [ -n "${PS1:-}" ] && [ -z "${FLOX_ENV:-}" ] && command -v flox >/dev/null 2>&1; then
  _flox_autoactivate() {
    [ -n "${_FLOX_AUTOACTIVATE_DONE:-}" ] && return
    _FLOX_AUTOACTIVATE_DONE=1
    local _script=""
    # If the default can't be activated (offline, or skipped), still install
    # the hook so project auto-activation works.
    [ -n "$FLOX_AUTOACTIVATE_DEFAULT" ] && \
      _script="$(flox activate -r "$FLOX_AUTOACTIVATE_DEFAULT" -m run)"
    [ -n "$_script" ] || _script="$(flox activate print-hook)"
    eval "$_script"
    # The hook was added to PROMPT_COMMAND while it was already running, so
    # run it once now to auto-activate the project at the first prompt.
    declare -F _flox_hook >/dev/null && _flox_hook
  }
  PROMPT_COMMAND="_flox_autoactivate${PROMPT_COMMAND:+;$PROMPT_COMMAND}"
fi
