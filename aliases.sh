#!/bin/bash
set -euo pipefail

ALIAS_FILE="$HOME/.bash_aliases"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"

# Backup existing ~/.bash_aliases with a datetime suffix
if [[ -f "$ALIAS_FILE" ]]; then
  BACKUP_FILE="${ALIAS_FILE}.bak.${TIMESTAMP}"
  cp "$ALIAS_FILE" "$BACKUP_FILE"
  echo "Backed up existing $ALIAS_FILE to $BACKUP_FILE"
fi

cat << 'EOF' > "$HOME/.bash_aliases"
# ==============================================================================
# General & Reload
# ==============================================================================
alias ref='source ~/.bash_aliases'
alias c='clear'
alias h='history'
alias path='echo -e ${PATH//:/\\n}'
alias dfh='df -hT'
alias duh='du -sh * 2>/dev/null | sort -hr'
alias ports='ss -tulpn'

# ==============================================================================
# Navigation & Listing
# ==============================================================================
alias ..='cd ..'
alias ...='cd ../..'
alias grep='grep --color=auto'
alias ls='ls --color=auto'
alias ll='ls -alFh'
alias la='ls -A'
alias lg='ls -laFh | grep -i'
lt() {
  echo "Showing first ${1:-10} most recently modified items:"
  ls -lacth --show-control-chars -F --color | head -n "$(( ${1:-10} + 1 ))"
}

# ==============================================================================
# Terminal Multiplexers
# ==============================================================================
alias tmux1='tmux new -A -s tmux1'
alias tmuxls='tmux ls'
alias screen1='screen -d -r screen1 || screen -S screen1'

# ==============================================================================
# kubectl Core Shortcuts
# ==============================================================================
alias k='kubectl'
alias ka='kubectl apply -f'
alias kak='kubectl apply -k'
alias kdel='kubectl delete -f'
alias kdelp='kubectl delete pod --grace-period=0 --force'
alias kd='kubectl describe'
alias kdp='kubectl describe pod'
alias kdd='kubectl describe deployment'
alias kdn='kubectl describe node'
alias kex='kubectl exec -it'
alias ke='kubectl edit'
alias kpf='kubectl port-forward'
alias kscale='kubectl scale'

# ==============================================================================
# kubectl Overview, Resources & Watching
# ==============================================================================
alias kall='kubectl get po,deploy,svc,rs,ds,ingress,pvc -o wide'
alias kallw='watch kubectl get po,deploy,svc,rs,ds,ingress,pvc -o wide'
alias kjob='kubectl get job,cronjob,pod -o wide'
alias kjobw='watch kubectl get job,cronjob,pod -o wide'
alias kev='kubectl get events --sort-by=.metadata.creationTimestamp'
alias kevw='kubectl get events --sort-by=.lastTimestamp -w'

alias kpo='kubectl get po --sort-by=.metadata.creationTimestamp'
alias kpow='kubectl get po -w'
alias kpoa='kubectl get po -A -o wide'
alias kdep='kubectl get deploy'
alias ksvc='kubectl get svc'
alias ksvca='kubectl get svc -A'
alias king='kubectl get ingress -A'
alias knodes='kubectl get nodes -o wide'
alias kns='kubectl get namespaces'
alias kcm='kubectl get configmaps'
alias ksec='kubectl get secrets'
alias kpvc='kubectl get pvc'
alias kpv='kubectl get pv'
alias ksts='kubectl get statefulsets'
alias kds='kubectl get daemonsets'

# ==============================================================================
# kubectl Logs, Rollouts & Metrics
# ==============================================================================
alias kl='kubectl logs'
alias klf='kubectl logs -f'
alias klp='kubectl logs -p'
alias klt='kubectl logs --tail=100 -f'

alias krs='kubectl rollout status'
alias krr='kubectl rollout restart'
alias kru='kubectl rollout undo'
alias krh='kubectl rollout history'

alias ktop='kubectl top pods -A --sort-by=cpu'
alias ktopm='kubectl top pods -A --sort-by=memory'
alias ktopn='kubectl top nodes'

# ==============================================================================
# kubectl Helper Functions
# ==============================================================================
# Show unhealthy pods in all namespaces (non-Running/Completed or not fully Ready)
kpoderrors() {
  kubectl get pods -A | awk '
    NR == 1 { print; next }
    $4 == "Completed" || $4 == "Succeeded" { next }
    $4 != "Running" { print; next }
    {
      split($3, ready, "/")
      if (ready[1] != ready[2]) print
    }
  ' | column -t
}

# List container images running in the current namespace (or -A for all)
kimg() {
  kubectl get pods "${@}" -o jsonpath="{range .items[*]}{.metadata.namespace}{'\t'}{.metadata.name}{'\t'}{range .spec.containers[*]}{.image}{' '}{end}{'\n'}{end}" | column -t
}

# Quickly spin up an ephemeral debug pod with curl/dig/etc.
kdebug() {
  local name="${1:-debug-pod}"
  local image="${2:-nicolaka/netshoot}"
  kubectl run -it --rm "$name" --image="$image" --restart=Never -- /bin/bash
}

# ==============================================================================
# Dry-run Helpers
# ==============================================================================
export do='--dry-run=client -o yaml'
export dor='--restart=Never --dry-run=client -o yaml'
export rn='--restart=Never'

# ==============================================================================
# kubectl Context & Namespace Shortcuts
# ==============================================================================
alias kgc='kubectl config get-contexts'
alias kuc='kubectl config use-context'
alias kcc='kubectl config current-context'
alias kn='kubectl config set-context --current --namespace'
alias knone='kubectl config set-context --current --namespace=default'

# ==============================================================================
# kubectl Auto-completion
# ==============================================================================
if command -v kubectl >/dev/null 2>&1; then
  source <(kubectl completion bash)
  complete -o default -F __start_kubectl k
fi

# ==============================================================================
# Paths & KUBECONFIG (avoid duplicates when re-sourcing)
# ==============================================================================
if [[ ":$PATH:" != *":$HOME/bin:"* && -d "$HOME/bin" ]]; then
  export PATH="$HOME/bin:$PATH"
fi

if [[ -f "$HOME/.kube/config2" ]]; then
  export KUBECONFIG="$HOME/.kube/config:$HOME/.kube/config2"
fi

# ==============================================================================
# Prompt with kubectl context & namespace
# ==============================================================================
__k8s_prompt() {
  if command -v kubectl >/dev/null 2>&1; then
    local ctx ns
    ctx="$(kubectl config current-context 2>/dev/null || echo 'no-ctx')"
    ns="$(kubectl config view --minify --output 'jsonpath={..namespace}' 2>/dev/null || true)"
    echo "(${ctx}|${ns:-default})"
  fi
}
export PS1='\[\033[0;32m\]\u \h $(__k8s_prompt)\[\033[0m\] \W\n\$ '
EOF

# Only create .vimrc / .tmux.conf if they don't already exist
if [[ ! -f "$HOME/.vimrc" ]]; then
  echo 'set tabstop=2 softtabstop=0 expandtab shiftwidth=2 smarttab' > "$HOME/.vimrc"
fi

if [[ ! -f "$HOME/.tmux.conf" ]]; then
  echo 'set -g prefix C-a' > "$HOME/.tmux.conf"
fi

# Ensure ~/.bashrc sources ~/.bash_aliases
if [[ -f "$HOME/.bashrc" ]] && ! grep -q '\.bash_aliases' "$HOME/.bashrc"; then
  cat << 'EOF' >> "$HOME/.bashrc"

if [ -f ~/.bash_aliases ]; then
  . ~/.bash_aliases
fi
EOF
  echo "Added ~/.bash_aliases sourcing block to ~/.bashrc"
fi

echo "Aliases updated in $ALIAS_FILE. To use them now, run:"
echo "  source ~/.bash_aliases"
