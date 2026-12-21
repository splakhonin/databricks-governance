#!/usr/bin/env bash
set -uo pipefail

fail() {
    printf 'Result: TECHNICAL FAILURE - %s\n' "$1" >&2
    exit 2
}

command -v jq >/dev/null || fail "jq is required"

# Require exactly one JSON response per successful CLI call.
request() {
    databricks "$@" --output json |
        jq -cse 'if length == 1 then .[0] else error("invalid CLI response") end'
}

# SCIM filters narrow the search. Check exact matches again locally.
identity_matches() {
    local kind=$1 field=$2 owner=$3 filter
    filter=$(jq -nr --arg name "$owner" --arg field "$field" '$field + " eq " + ($name | tojson)') || return 1
    request "$kind" list --filter "$filter" |
        jq -e --arg key "$field" --arg name "$owner" '
            if type == "array" and all(.[]; (.[$key] | type) == "string")
            then map(select(.[$key] == $name)) | length
            else error("invalid identity response") end'
}

resolve_owner() {
    local users groups services
    users=$(identity_matches users userName "$1") || return 1
    groups=$(identity_matches groups displayName "$1") || return 1
    services=$(identity_matches service-principals applicationId "$1") || return 1

    case "$users:$groups:$services" in
        1:0:0) echo USER ;;
        0:1:0) echo GROUP ;;
        0:0:1) echo SERVICE_PRINCIPAL ;;
        *) return 1 ;;
    esac
}

live_snapshot() {
    local catalog=$1 metadata owner owner_type permissions
    metadata=$(request catalogs get "$catalog") || fail "catalog lookup failed"
    owner=$(jq -er --arg name "$catalog" 'select(.name == $name) | .owner |
        strings | select(test("\\S") and (test("[[:cntrl:]]") | not))' <<< "$metadata") ||
        fail "invalid catalog metadata"
    owner_type=$(resolve_owner "$owner") || fail "cannot uniquely resolve owner"
    permissions=$(request grants get catalog "$catalog") || fail "grants lookup failed"
    jq -ce --arg catalog "$catalog" --arg owner "$owner" --arg kind "$owner_type" '
        if .next_page_token != null and .next_page_token != ""
        then error("incomplete grants: another page exists")
        else {catalog: $catalog, owner: $owner, owner_type: $kind, grants: .privilege_assignments}
        end' <<< "$permissions" || fail "cannot normalize grants"
}

if [[ $# == 2 && $1 == --live && -n $2 && $2 != -* ]]; then
    command -v databricks >/dev/null || fail "Databricks CLI is required"
    snapshot=$(live_snapshot "$2") || exit 2
elif [[ $# == 1 && $1 != -* ]]; then
    [[ -f $1 && -r $1 ]] || fail "cannot read $1"
    snapshot=$(cat < "$1") || fail "input read failed"
else
    fail "usage: $0 FILE | --live CATALOG"
fi

findings=$(jq -sr --arg analysts "${ANALYST_GROUP-grp-finance-analysts}" '
    def name: type == "string" and test("\\S") and (test("[[:cntrl:]]") | not);
    def valid:
        type == "object" and (.catalog | name) and (.owner | name) and
        (.owner_type == "USER" or .owner_type == "GROUP" or .owner_type == "SERVICE_PRINCIPAL") and
        (.grants | type == "array" and all(.[];
            (.principal | name) and (.privileges | type == "array" and all(.[]; name))));
    def modifies($group):
        any(.grants[]; .principal == $group and (.privileges | index("MODIFY") != null));

    if length != 1 or (.[0] | valid | not) or ($analysts | name | not)
    then error("invalid snapshot or analyst group") else .[0] end |
    (if modifies("account users") then "[CRITICAL] UC-001: account users has MODIFY" else empty end),
    (if modifies($analysts) then "[HIGH]     UC-002: analyst group has MODIFY" else empty end),
    (if .owner_type == "USER" then "[HIGH]     UC-003: catalog is owned by an individual" else empty end)
' <<< "$snapshot") || fail "invalid compliance input"

catalog=$(jq -er '.catalog' <<< "$snapshot") || fail "invalid catalog"
printf 'Scanning catalog: %s\n' "$catalog"
if [[ -n $findings ]]; then
    printf '%s\n' "$findings"
    echo "Result: NON-COMPLIANT"
    exit 1
fi
echo "Result: COMPLIANT"
