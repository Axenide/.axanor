function restore-secrets
    set -l secrets_dir ~/.local/share/secrets
    set -l secrets_file $secrets_dir/fish.fish

    if not bw-auth
        return 1
    end

    mkdir -p $secrets_dir

    set -l item_id (bw-item-id fish-secrets)
    if test -z "$item_id"
        echo "No fish-secrets item in vault"
        return 1
    end

    echo "Downloading secrets..."
    if not bw get item $item_id | jq -j '.notes // ""' >$secrets_file
        echo "Failed to download fish-secrets"
        return 1
    end

    chmod 600 $secrets_file

    echo "Secrets restored to $secrets_file"
end
