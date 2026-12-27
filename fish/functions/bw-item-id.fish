function bw-item-id
    set -l name $argv[1]
    if test -z "$name"
        return 1
    end

    set -l ids (bw list items --search $name 2>/dev/null | jq -r --arg name $name '[.[] | select(.name == $name) | .id][]')
    if test (count $ids) -gt 1
        printf "WARNING: %d items named %s found; using the first\n" (count $ids) $name >&2
    end
    if test (count $ids) -eq 0
        return 0
    end
    echo $ids[1]
end
