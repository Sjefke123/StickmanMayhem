#!/usr/bin/env bash
# Creates the app signing key ONCE, outside the repository. Back this folder up: without it no update can be published.
set -euo pipefail
D="${SM_SIGNING_DIR:-$HOME/stickman-signing}"; [ -f "$D/release.keystore" ] && { echo "Key already exists in $D - it is kept."; exit 0; }
mkdir -p "$D"; chmod 700 "$D"; PW=$(openssl rand -hex 20)
keytool -genkeypair -keystore "$D/release.keystore" -storetype PKCS12 -alias stickmanmayhem -keyalg RSA -keysize 4096 -validity 12000 -storepass "$PW" -keypass "$PW" -dname "CN=Stickman Mayhem" 2>/dev/null
printf 'SM_KEY_ALIAS=stickmanmayhem\nSM_KEY_PASSWORD=%s\n' "$PW" > "$D/signing.env"; chmod 600 "$D"/*
echo "Created $D/release.keystore and $D/signing.env. Back both up in a safe place. Never put them in git."
