function ax-update
    set -l repo (readlink -f ~/.config/home-manager 2>/dev/null)
    if test -z "$repo"; or not test -e $repo/scripts/ax-update.py
        set repo $HOME/.axanor
    end
    python3 $repo/scripts/ax-update.py $argv
    set -l st $status
    return $st
end
