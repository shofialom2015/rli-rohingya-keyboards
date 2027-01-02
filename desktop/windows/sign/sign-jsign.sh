#!/bin/bash
# Signs one Windows file (exe/dll) with jsign (https://ebourg.github.io/jsign/), for certificates kept in a
# cloud signing service, which is how most OV code-signing certificates are delivered today:
#   SSL.com eSigner (RLI_JSIGN_STORETYPE=ESIGNER), DigiCert KeyLocker (DIGICERTONE), Sectigo/others via
#   Azure Key Vault (AZUREKEYVAULT), Google Cloud KMS (GOOGLECLOUD), AWS KMS (AWS), or a USB token (ETOKEN/YUBIKEY).
# Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute. No secret is stored in this file.
#   RLI_JSIGN_JAR=/path/jsign.jar   RLI_JSIGN_STORETYPE=...   RLI_JSIGN_KEYSTORE=...   RLI_JSIGN_ALIAS=...
#   RLI_JSIGN_STOREPASS_FILE=/path/secret.txt (the service's login or PIN, kept outside the repository)
#   RLI_JSIGN_KEYPASS_FILE=/path/totp.txt (SSL.com eSigner: the base64 TOTP secret)
#   RLI_JSIGN_CERTFILE=/path/chain.pem (only when the service needs it)
# SSL.com eSigner example: RLI_JSIGN_STORETYPE=ESIGNER, RLI_JSIGN_STOREPASS_FILE holds "username|password",
#   RLI_JSIGN_ALIAS = the certificate (credential) ID shown in the SSL.com account, RLI_JSIGN_KEYPASS_FILE = TOTP secret.
#   RLI_TIMESTAMP=http://timestamp.digicert.com (default)
set -euo pipefail
f="$1"
args=(--storetype "${RLI_JSIGN_STORETYPE:?}" --alg SHA-256 --tsaurl "${RLI_TIMESTAMP:-http://timestamp.digicert.com}" --tsmode RFC3161
      --name "Rohingya Phonetic Keyboard" --url "https://www.rohingyalanguageinstitute.org")
[ -n "${RLI_JSIGN_KEYSTORE:-}" ] && args+=(--keystore "$RLI_JSIGN_KEYSTORE")
[ -n "${RLI_JSIGN_ALIAS:-}" ] && args+=(--alias "$RLI_JSIGN_ALIAS")
[ -n "${RLI_JSIGN_STOREPASS_FILE:-}" ] && args+=(--storepass "$(cat "$RLI_JSIGN_STOREPASS_FILE")")
[ -n "${RLI_JSIGN_KEYPASS_FILE:-}" ] && args+=(--keypass "$(cat "$RLI_JSIGN_KEYPASS_FILE")")
[ -n "${RLI_JSIGN_CERTFILE:-}" ] && args+=(--certfile "$RLI_JSIGN_CERTFILE")
java -jar "${RLI_JSIGN_JAR:?}" "${args[@]}" "$f"
echo "signed: $f"
