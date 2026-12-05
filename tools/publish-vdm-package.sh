#!/usr/bin/env bash
# Upload once and return the anonymously downloaded native package.
set +x
set -euo pipefail
umask 077

[[ $# == 6 ]] || { echo 'Usage: publish-vdm-package.sh ASSET UPLOAD_PATH DOWNLOAD_PATH KEY_PATH FINGERPRINT OUTPUT_DIR' >&2; exit 2; }
asset=$1 upload=$2 download=$3 key=$4 fingerprint=$5 output=$6
origin=${VDM_PACKAGES_URL%/}
[[ $origin =~ ^https://[A-Za-z0-9.-]+(:[0-9]+)?$ ]]
[[ $fingerprint =~ ^([A-F0-9]{40}|[A-F0-9]{64})$ ]] || { echo "Missing reviewed fingerprint for $key" >&2; exit 1; }
: "${VDM_PACKAGES_USE:?Gitea publishing username required}" "${VDM_PACKAGES_TOKE:?Gitea package write token required}"
registry="$origin/api/packages/joomengine"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
curl_args=(--disable --silent --show-error --proto '=https' --connect-timeout 15 --max-time 180)
public=(curl "${curl_args[@]}" --location --proto-redir '=https')
"${public[@]}" --fail --output "$work/key" "$registry/$key"
mkdir -m 700 "$work/gnupg"
actual=$(gpg --homedir "$work/gnupg" --batch --with-colons --show-keys "$work/key" |
    awk -F: '$1 == "pub" { primary=1 } $1 == "fpr" && primary { print $10; primary=0 }')
[[ $actual == "$fingerprint" ]] || { echo "Signing key changed: $key" >&2; exit 1; }

fetch() {
    "${public[@]}" --output "$work/package" --write-out '%{http_code}' "$registry/$download"
}
status=$(fetch)
case "$status" in
    200) ;;
    404)
        upload_status=$(curl "${curl_args[@]}" --user "$VDM_PACKAGES_USE:$VDM_PACKAGES_TOKE" \
            --upload-file "$asset" --output /dev/null --write-out '%{http_code}' "$registry/$upload") || upload_status=000
        case "$upload_status" in
            201|409|000|5??) ;;
            *) echo "Upload failed (HTTP $upload_status): $upload" >&2; exit 1 ;;
        esac
        for delay in 0 1 2 4 8; do
            if ((delay)); then sleep "$delay"; fi
            status=$(fetch) || status=000
            case "$status" in
                200) break ;;
                404|000|5??) ;;
                *) break ;;
            esac
        done
        ;;
esac
[[ $status == 200 ]] || { echo "Anonymous download failed (HTTP $status): $download" >&2; exit 1; }
cmp "$asset" "$work/package"
mkdir -p "$output"
name=${asset##*/}
mv -- "$work/package" "$output/$name"
digest=$(sha256sum "$output/$name")
printf '%s  %s\n' "${digest%% *}" "$registry/$download"
if [[ -n ${GITHUB_STEP_SUMMARY:-} ]]; then
    printf -- '- [%s](%s) · SHA-256 `%s`\n' "$name" "$registry/$download" "${digest%% *}" >>"$GITHUB_STEP_SUMMARY"
fi
