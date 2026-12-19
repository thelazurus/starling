# With more than one account for an agent, typing its name uses the account you picked
d="$HOME/.local/state/starling/agent-accounts/bin"
[ -d "$d" ] && case ":$PATH:" in *":$d:"*) ;; *) PATH="$d:/usr/share/starling/agents/bin:$PATH"; export STARLING_PATH=/usr/share/starling/agents PATH ;; esac
unset d
