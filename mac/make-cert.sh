#!/usr/bin/env bash
# Creates a self-signed code signing identity "OpenMic Local" in the login keychain.
# A stable identity keeps macOS permissions (Accessibility, mic) across rebuilds.
set -euo pipefail
NAME="OpenMic Local"
for n in "$NAME" "Dictate Local"; do security find-certificate -c "$n" >/dev/null 2>&1 && { echo "identity exists: $n"; exit 0; }; done
tmp=$(mktemp -d)
cat > "$tmp/cfg" <<CFG
[req]
distinguished_name=dn
x509_extensions=ext
prompt=no
[dn]
CN=$NAME
[ext]
keyUsage=critical,digitalSignature
extendedKeyUsage=critical,codeSigning
basicConstraints=critical,CA:false
CFG
openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -config "$tmp/cfg" -keyout "$tmp/key.pem" -out "$tmp/cert.pem" 2>/dev/null
openssl pkcs12 -export -legacy -inkey "$tmp/key.pem" -in "$tmp/cert.pem" -out "$tmp/id.p12" -passout pass:openmic 2>/dev/null \
  || openssl pkcs12 -export -inkey "$tmp/key.pem" -in "$tmp/cert.pem" -out "$tmp/id.p12" -passout pass:openmic
security import "$tmp/id.p12" -k ~/Library/Keychains/login.keychain-db -P openmic -T /usr/bin/codesign
rm -rf "$tmp"
echo "created identity $NAME"
