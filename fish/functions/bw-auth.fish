function bw-auth
    set -l st (bw status 2>/dev/null | jq -r '.status // ""')

    if test -z "$st"; or test "$st" = unauthenticated
        bw logout >/dev/null 2>&1
        echo "Logging in to Bitwarden..."
        set -gx BW_SESSION (bw login --raw)
        if test -z "$BW_SESSION"
            echo "Bitwarden login failed"
            return 1
        end
        set st unlocked
    end

    if test "$st" = locked
        echo "Unlocking vault..."
        set -gx BW_SESSION (bw unlock --raw)
        if test -z "$BW_SESSION"
            echo "Unlock failed; clearing stale session and logging in fresh..."
            bw logout >/dev/null 2>&1
            echo "Logging in to Bitwarden..."
            set -gx BW_SESSION (bw login --raw)
            if test -z "$BW_SESSION"
                echo "Bitwarden login failed"
                return 1
            end
        end
    end

    if not bw sync >/dev/null 2>&1
        echo "Failed to sync Bitwarden vault"
        return 1
    end
end
