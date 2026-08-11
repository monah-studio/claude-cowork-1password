#!/bin/sh
# Bootstrap the 1Password channel for a Claude Cowork sandbox session.
# Safe to commit: contains NO secrets.
#
# Usage:  . ./op_env.sh
#
# The token is provided at source time, one of:
#   - OP_SERVICE_ACCOUNT_TOKEN  environment variable, or
#   - OP_TOKEN_FILE             path to a 0600 file containing the token
#
# The op binary is located from:
#   - OP_BIN_DIR   (set this to the folder containing the op binary), or
#   - common workspace paths.

if [ -z "${OP_SERVICE_ACCOUNT_TOKEN}" ] && [ -n "${OP_TOKEN_FILE}" ]; then
  export OP_SERVICE_ACCOUNT_TOKEN="$(cat "${OP_TOKEN_FILE}")"
fi

if ! command -v op >/dev/null 2>&1; then
  for d in \
    "${OP_BIN_DIR}" \
    "$PWD/1password/opbin" \
    "$HOME/1password/opbin" \
    /tmp/opbin; do
    if [ -n "$d" ] && [ -x "$d/op" ]; then
      export PATH="$d:$PATH"
      break
    fi
  done
fi

if command -v op >/dev/null 2>&1; then
  echo "op: $(op --version 2>/dev/null)"
  op whoami >/dev/null 2>&1 \
    && echo "1Password channel: ONLINE" \
    || echo "1Password channel: token set but auth failed"
else
  echo "op CLI not found (set OP_BIN_DIR or add op to PATH)"
fi
