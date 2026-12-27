function update-secrets
    set -l secrets_dir ~/.local/share/secrets
    set -l secrets_file $secrets_dir/fish.fish

    if not test -e $secrets_file
        echo "No secrets file at $secrets_file (run restore-secrets first)"
        return 1
    end

    if not bw-auth
        return 1
    end

    set -l tmpdir (mktemp -d)
    set -l item_json $tmpdir/item.json
    set -l prev_notes $tmpdir/prev_notes

    set -l has_item 0
    set -l item_id (bw-item-id fish-secrets)
    set -l item_json $tmpdir/item.json
    set -l prev_notes $tmpdir/prev_notes

    if test -n "$item_id"
        set has_item 1
        if not bw get item $item_id >$item_json 2>/dev/null
            echo "Failed to fetch fish-secrets"
            shred -u $prev_notes 2>/dev/null
            rm -rf $tmpdir
            return 1
        end
        jq -j '.notes // ""' $item_json >$prev_notes
    else
        echo "No existing fish-secrets in vault (first upload, nothing to back up)"
    end

    set -l size (stat -c %s $secrets_file)
    echo "About to upload $secrets_file ($size bytes) to Bitwarden."
    echo "The current vault value (if any) will first be stored in fish-secrets-backup."
    read -l -P "Update fish-secrets in Bitwarden? [y/N] " reply
    if not string match -qi 'y*' -- $reply
        echo Aborted
        shred -u $prev_notes 2>/dev/null
        rm -rf $tmpdir
        return 1
    end

    echo "Backing up previous value to fish-secrets-backup..."
    if test $has_item -eq 1
        set -l backup_id (bw-item-id fish-secrets-backup)
        if test -n "$backup_id"
            if not bw get item $backup_id >$tmpdir/backup.json 2>/dev/null
                echo "Failed to fetch fish-secrets-backup, aborting"
                shred -u $prev_notes 2>/dev/null
                rm -rf $tmpdir
                return 1
            end
            if not jq --rawfile notes $prev_notes '.notes = $notes' $tmpdir/backup.json | bw encode | bw edit item $backup_id >/dev/null
                echo "Failed to update fish-secrets-backup, aborting"
                shred -u $prev_notes 2>/dev/null
                rm -rf $tmpdir
                return 1
            end
        else
            if not bw get template item | jq --arg name fish-secrets-backup --rawfile notes $prev_notes '.name = $name | .notes = $notes | .type = 2 | .secureNote = {type: 0}' | bw encode | bw create item >/dev/null
                echo "Failed to create fish-secrets-backup, aborting"
                shred -u $prev_notes 2>/dev/null
                rm -rf $tmpdir
                return 1
            end
        end
    end

    echo "Uploading $secrets_file to fish-secrets..."
    if test $has_item -eq 1
        if not jq --rawfile notes $secrets_file '.notes = $notes' $item_json | bw encode | bw edit item $item_id >/dev/null
            echo "Failed to update fish-secrets (fish-secrets-backup holds the previous value)"
            shred -u $prev_notes 2>/dev/null
            rm -rf $tmpdir
            return 1
        end
    else
        if not bw get template item | jq --arg name fish-secrets --rawfile notes $secrets_file '.name = $name | .notes = $notes | .type = 2 | .secureNote = {type: 0}' | bw encode | bw create item >/dev/null
            echo "Failed to create fish-secrets"
            shred -u $prev_notes 2>/dev/null
            rm -rf $tmpdir
            return 1
        end
    end

    echo "Verifying upload..."
    bw sync >/dev/null
    if not bw get item $item_id >$tmpdir/vault.json 2>/dev/null
        echo "Failed to re-fetch fish-secrets"
        shred -u $prev_notes 2>/dev/null
        rm -rf $tmpdir
        return 1
    end
    jq -j '.notes // ""' $tmpdir/vault.json >$tmpdir/vault_notes

    if not cmp -s $tmpdir/vault_notes $secrets_file
        jq -Rs 'gsub("\n+$"; "")' <$tmpdir/vault_notes >$tmpdir/vault_norm
        jq -Rs 'gsub("\n+$"; "")' <$secrets_file >$tmpdir/local_norm
        if cmp -s $tmpdir/vault_norm $tmpdir/local_norm
            echo "Verified (only difference is a trailing newline added by Bitwarden)"
        else
            echo "WARNING: vault copy of fish-secrets does not match $secrets_file"
            shred -u $prev_notes 2>/dev/null
            rm -rf $tmpdir
            return 1
        end
    end

    shred -u $prev_notes 2>/dev/null
    rm -rf $tmpdir

    echo "fish-secrets updated in Bitwarden and verified against $secrets_file"
end
