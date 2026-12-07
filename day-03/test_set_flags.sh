#!/bin/bash

echo "=== 1. Testing set -x (Execution Tracing) ==="
APP_NAME="payment-service"
PORT=8080

# Turn ON debug tracing for just this block
set -x
DEPLOY_TARGET="/opt/${APP_NAME}:${PORT}"
echo "Deploying $DEPLOY_TARGET"
set +x
# Tracing is now OFF

echo -e "\n=== 2. Testing set -u (Unset Variable Protection) ==="
set -u

echo "Defined variable works: $APP_NAME"
echo "Next line intentionally uses an undefined variable (UNDEF_VAR)..."

# This will immediately abort the script with 'unbound variable'
echo "Deploying to $UNDEF_VAR"

echo "THIS LINE WILL NEVER PRINT because set -u stopped the script!"
