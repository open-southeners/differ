#!/usr/bin/env bash
# Signs Differ.app with a Developer ID Application certificate (hardened runtime,
# secure timestamp), has Apple notarize it, staples the ticket and writes the zip
# that gets released.
#
#   scripts/sign-and-notarize.sh <path/to/Differ.app> <output.zip>
#
# Environment:
#   SIGN_IDENTITY     Signing identity; default "Developer ID Application".
#   SIGN_KEYCHAIN     Keychain holding it (CI uses a temporary one); optional.
#   Notarization credentials, one of:
#     APPLE_NOTARY_KEY_BASE64 + APPLE_NOTARY_KEY_ID + APPLE_NOTARY_ISSUER_ID
#                       an App Store Connect API key: the base64 of its .p8 file,
#                       its key ID and its issuer ID (CI)
#     NOTARY_PROFILE                              a `notarytool store-credentials` profile
#   SKIP_NOTARIZE=1   Only sign (for checking the signature locally).
set -euo pipefail

APP="${1:?usage: sign-and-notarize.sh <Differ.app> <output.zip>}"
ZIP="${2:?usage: sign-and-notarize.sh <Differ.app> <output.zip>}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
IDENTITY="${SIGN_IDENTITY:-Developer ID Application}"

keychain_args=()
if [[ -n "${SIGN_KEYCHAIN:-}" ]]; then
  keychain_args=(--keychain "${SIGN_KEYCHAIN}")
fi

# codesign <entitlements or ""> <path> [extra options]
sign() {
  local entitlements="$1" path="$2"
  shift 2
  echo "Signing ${path#"${APP}/"} as \"${IDENTITY}\""
  codesign --force --options runtime --timestamp \
    ${entitlements:+--entitlements "${entitlements}"} \
    --sign "${IDENTITY}" ${keychain_args[@]+"${keychain_args[@]}"} "$@" \
    "${path}"
}

# Inside out: the shared framework, the `differ` tool, the two extensions, then the app around them.
# The tool has no Info.plist, so its identifier is given here.
for framework in "${APP}"/Contents/Frameworks/*.framework; do
  sign "" "${framework}"
done
sign "" "${APP}/Contents/Helpers/differ" --identifier com.unikia.differ.tool
sign "${ROOT}/App/CompareAction/CompareAction.entitlements" "${APP}/Contents/PlugIns/CompareAction.appex"
sign "${ROOT}/App/PatchPreview/PatchPreview.entitlements" "${APP}/Contents/PlugIns/PatchPreview.appex"
sign "${ROOT}/App/Differ/Differ.entitlements" "${APP}"
codesign --verify --strict --deep --verbose=2 "${APP}"

rm -f "${ZIP}"
ditto -c -k --keepParent "${APP}" "${ZIP}"

if [[ "${SKIP_NOTARIZE:-}" == "1" ]]; then
  echo "Signed only (SKIP_NOTARIZE=1): ${ZIP}"
  exit 0
fi

if [[ -n "${APPLE_NOTARY_KEY_BASE64:-}" ]]; then
  KEY_DIR="$(mktemp -d)"
  trap 'rm -rf "${KEY_DIR}"' EXIT
  (umask 077 && printf '%s' "${APPLE_NOTARY_KEY_BASE64}" | base64 --decode > "${KEY_DIR}/AuthKey.p8")
  credentials=(--key "${KEY_DIR}/AuthKey.p8" --key-id "${APPLE_NOTARY_KEY_ID:?}" --issuer "${APPLE_NOTARY_ISSUER_ID:?}")
elif [[ -n "${NOTARY_PROFILE:-}" ]]; then
  credentials=(--keychain-profile "${NOTARY_PROFILE}")
else
  echo "error: set APPLE_NOTARY_KEY_BASE64/APPLE_NOTARY_KEY_ID/APPLE_NOTARY_ISSUER_ID or NOTARY_PROFILE to notarize" >&2
  exit 1
fi

echo "Submitting for notarization"
RESULT="$(xcrun notarytool submit "${ZIP}" "${credentials[@]}" --wait --output-format json)"
echo "${RESULT}"
STATUS="$(/usr/bin/plutil -extract status raw - <<<"${RESULT}" 2>/dev/null || echo unknown)"
if [[ "${STATUS}" != "Accepted" ]]; then
  ID="$(/usr/bin/plutil -extract id raw - <<<"${RESULT}" 2>/dev/null || true)"
  [[ -n "${ID}" ]] && xcrun notarytool log "${ID}" "${credentials[@]}" || true
  echo "error: notarization finished as ${STATUS}" >&2
  exit 1
fi

# The ticket goes on the app, so the zip is made again after stapling.
xcrun stapler staple "${APP}"
xcrun stapler validate "${APP}"
spctl --assess --type execute --verbose=2 "${APP}"

rm -f "${ZIP}"
ditto -c -k --keepParent "${APP}" "${ZIP}"
echo "Signed and notarized: ${ZIP}"
