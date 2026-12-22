# Shared helpers for the layer scripts. Sourced, never executed.
# Override the login:  LOGIN=someone bash 2-ospf.sh
LOGIN="${LOGIN:-hel-magh}"

SPINE=1
LEAVES="2 3 4"

# Container id for a node name. GNS3 names them GNS3.<node>.<uuid>, so the
# node name is enough - and it cannot pick the wrong console tab.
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
# vtysh exits 0 even when it rejects a command - it prints a line starting
# with '%' instead, so the output has to be read as well.
#
# But '% Configuration applied with notes:' is a success: it means the config
# was already there, which happens on any re-run and after a re-import. Only
# the real rejections (% Unknown command, % Invalid input) count.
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
