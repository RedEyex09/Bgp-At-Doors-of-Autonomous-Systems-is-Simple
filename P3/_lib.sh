# Shared helpers for the Part 3 stage scripts. Sourced, never executed.
#
# Override the login if you are reusing this:   LOGIN=someone bash 2-ospf.sh
LOGIN="${LOGIN:-hel-magh}"

SPINE=1
LEAVES="2 3 4"

# Container id for a node name, or stop with a message that says what to do.
# GNS3 names its containers GNS3.<node-name>.<project-uuid>, so filtering on
# the node name finds it without looking up an id - and without the chance of
# picking the wrong console tab, which is the commonest way to configure the
# wrong device.
cid() {
    local c
    c=$(docker ps -qf "name=$1")
    if [ -z "$c" ]; then
        echo "ERROR: node '$1' is not running. Is the P3 project started in GNS3?" >&2
        exit 1
    fi
    printf '%s' "$c"
}

# Run vtysh commands inside a router.  rtr <n> -c "..." -c "..."
#
# vtysh exits 0 even when it rejects a command - it just prints a line
# starting with '%'. Checking only the exit status would let a typo pass
# silently, so the output is inspected too.
#
# But not every '%' line is an error. Re-applying configuration that is
# already present prints
#     % Configuration applied with notes:
#     No changes found to be committed!
# which is vtysh being declarative, and is a success. That happens every
# time these scripts are run twice, and after re-importing the project -
# frr.conf comes back with the export, so layers 1, 2, 4 and 5 are already
# in place and every command is a no-op. Only the genuine rejections
# (% Unknown command, % Invalid input) count as failures.
rtr() {
    local n="routeur-$LOGIN-$1"; shift
    local out
    printf '  %-26s' "$n"
    if out=$(docker exec "$(cid "$n")" vtysh "$@" 2>&1); then
        if printf '%s' "$out" | grep '^%' | grep -qvE '^% Configuration applied with notes'; then
            echo 'FAILED'; printf '%s\n' "$out" | sed 's/^/      /'; return 1
        fi
        echo 'ok'
    else
        echo 'FAILED'; printf '%s\n' "$out" | sed 's/^/      /'; return 1
    fi
}

# Run shell commands inside any node.  node_sh <full-node-name> '<commands>'
node_sh() {
    local n="$1"; shift
    local out
    printf '  %-26s' "$n"
    if out=$(docker exec "$(cid "$n")" sh -c "$*" 2>&1); then
        echo 'ok'
    else
        echo 'FAILED'; printf '%s\n' "$out" | sed 's/^/      /'; return 1
    fi
}

banner() { echo; echo "== $*"; }
