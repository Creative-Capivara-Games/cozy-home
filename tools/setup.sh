#!/usr/bin/env bash
set -euo pipefail

project_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
tool_dir="$project_root/.tools"
install_dir="$tool_dir/godot"

godot_version=4.7.2
godot_build="$godot_version.stable.official.ed1daf0bf"
template_version="$godot_version.stable"
release_url="https://github.com/godotengine/godot-builds/releases/download/$godot_version-stable"
editor="Godot_v$godot_version-stable_linux.x86_64"
templates="Godot_v$godot_version-stable_export_templates.tpz"

fail() {
    printf 'Setup failed: %s\n' "$*" >&2
    exit 1
}

[[ "$(uname -s)" == Linux && "$(uname -m)" == x86_64 ]] || fail "Linux x86_64 is required."
for dependency in curl unzip sha512sum flock; do
    command -v "$dependency" >/dev/null || fail "Missing dependency: $dependency."
done

mkdir -p -- "$tool_dir"
exec 9>"$tool_dir/setup.lock"
flock -x 9

if [[ -d "$install_dir" ]]; then
    [[ -f "$install_dir/_sc_" &&
       -s "$install_dir/editor_data/export_templates/$template_version/web_nothreads_release.zip" &&
       -s "$install_dir/editor_data/export_templates/$template_version/web_nothreads_debug.zip" &&
       "$("$install_dir/godot" --version)" == "$godot_build" ]] ||
        fail "Existing toolchain is incomplete or has a different version. Remove $install_dir and rerun setup."
    printf 'Godot %s and matching Web templates are ready.\n' "$godot_build"
    exit 0
fi

staging_dir="$(mktemp -d "$tool_dir/setup.XXXXXX")"
trap 'rm -rf -- "$staging_dir"' EXIT

verified_archive() {
    local filename="$1"
    local checksum="$2"
    local archive
    if [[ -n "${GODOT_ARCHIVE_DIR:-}" ]]; then
        archive="$GODOT_ARCHIVE_DIR/$filename"
        [[ -f "$archive" ]] || fail "Missing archive: $archive."
    else
        archive="$staging_dir/$filename"
        printf 'Downloading %s\n' "$filename" >&2
        curl --fail --location --silent --show-error --retry 3 --connect-timeout 30 \
            --max-time 600 --output "$archive" "$release_url/$filename" ||
            fail "Download failed for $filename. Check allowed hosts or set GODOT_ARCHIVE_DIR."
    fi
    printf '%s  %s\n' "$checksum" "$archive" | sha512sum --check --status ||
        fail "SHA-512 verification failed for $filename."
    printf 'Verified SHA-512 for %s\n' "$filename" >&2
    printf '%s\n' "$archive"
}

# SHA-512 values from the official release's SHA512-SUMS.txt.
editor_archive="$(verified_archive "$editor.zip" \
    9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65)"
template_archive="$(verified_archive "$templates" \
    ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079)"

staged_install="$staging_dir/install"
template_dir="$staged_install/editor_data/export_templates/$template_version"
mkdir -p -- "$template_dir"
unzip -p "$editor_archive" "$editor" > "$staged_install/godot"
chmod +x "$staged_install/godot"
touch "$staged_install/_sc_"

[[ "$(unzip -p "$template_archive" templates/version.txt)" == "$template_version" ]] ||
    fail "Export template version mismatch."
for template in web_nothreads_release.zip web_nothreads_debug.zip; do
    unzip -p "$template_archive" "templates/$template" > "$template_dir/$template"
done

[[ "$("$staged_install/godot" --version)" == "$godot_build" ]] ||
    fail "Godot executable version mismatch."
mv -T -- "$staged_install" "$install_dir"
printf 'Installed Godot %s and matching single-threaded Web templates.\n' "$godot_build"
