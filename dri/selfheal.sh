#!/usr/bin/env bash
# Tibo self-heal probe — GET-only, zero prod mutations.
# Canonical credentials are EXACTLY these two files (stale copies live only in
# dri/stale-scratch-auth/ and must never be sourced):
#   dri/.scratch-challenge-id   -> "id=<hex>"
#   dri/.scratch-owner-token    -> "owner_token=<uuid>"
# Never POST action=create here: unflagged creates inflate real signup counters
# (cycle 33 / issue #10).
set -euo pipefail
cd "$(dirname "$0")/.."

BASE="${PP_BASE_URL:-https://push-or-pay.vercel.app}"
ID_FILE=dri/.scratch-challenge-id
TOK_FILE=dri/.scratch-owner-token

fail() { echo "SELFHEAL FAIL: $*"; exit 1; }

[ -f "$ID_FILE" ] || fail "missing $ID_FILE — canonical pair ONLY; a missing file means wrong path, check for dri/stale-scratch-auth/"
[ -f "$TOK_FILE" ] || fail "missing $TOK_FILE — canonical pair ONLY"

ID=$(tr -d ' \t\r\n' < "$ID_FILE"); ID=${ID#id=}
TOK=$(tr -d ' \t\r\n' < "$TOK_FILE"); TOK=${TOK#owner_token=}
[ -n "$ID" ] || fail "empty challenge id after prefix strip from $ID_FILE"
[ -n "$TOK" ] || fail "empty owner token after prefix strip from $TOK_FILE"

if ! HP_CODE=$(curl -s -o /dev/null -w '%{http_code}' --max-time 15 "$BASE/"); then
  fail "homepage $BASE unreachable"
fi
[ "$HP_CODE" = "200" ] || fail "homepage $BASE returned HTTP $HP_CODE"

RESP=$(curl -s --max-time 15 "$BASE/api?action=get&id=$ID&t=$TOK") || true
[ -n "$RESP" ] || fail "challenge API unreachable or empty response"
echo "$RESP" | grep -q '"role":"owner"' \
  || fail "challenge $ID response lacks role=owner (check stats totals + recent[].id before assuming data loss): ${RESP:0:200}"

echo "SELFHEAL PASS: homepage 200 · challenge $ID role=owner (GET-only)"
