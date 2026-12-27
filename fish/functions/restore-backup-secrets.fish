function restore-backup-secrets
    set -l secrets_dir ~/.local/share/secrets
    set -l secrets_file $secrets_dir/fish.fish

    if not bw-auth
        return 1
    end

    set -l item_id (bw-item-id fish-secrets-backup)
    if test -z "$item_id"
        echo "No fish-secrets-backup in vault (run update-secrets first)"
        return 1
    end

    set -l tmpdir (mktemp -d)
    set -l had_local 0
    if test -e $secrets_file
        set had_local 1
        cp $secrets_file $tmpdir/previous
    end

    echo "Downloading fish-secrets-backup..."
    if not bw get item $item_id | jq -j '.notes // ""' >$secrets_file
        echo "Failed to download fish-secrets-backup"
        if test $had_local -eq 1
            cp $tmpdir/previous $secrets_file
            echo "Previous local file restored"
        end
        rm -rf $tmpdir
        return 1
    end

    chmod 600 $secrets_file

    if test $had_local -eq 1
        if not diff -u $tmpdir/previous $secrets_file
            echo "Restored fish-secrets-backup (diff above: previous local vs backup)"
        else
            echo "Restored fish-secrets-backup (identical to previous local file)"
        end
    else
        echo "Restored fish-secrets-backup to $secrets_file"
    end

    rm -rf $tmpdir
end
