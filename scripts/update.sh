#!/usr/bin/env bash
# Bumps the packaged FoundationDB release of one or more series to the latest
# upstream patch release.
#
#   scripts/update.sh              every series of pkgs/sources
#   scripts/update.sh 7.4 8.0      these series, to their latest release
#   scripts/update.sh 7.4.11       this exact release (also to go back)
#
# Rewrites the version and the hashes of pkgs/sources/fdb_XY.nix, and the
# series' row in the README. Nothing is built: commit the result and let
# `nix flake check` (CI) fetch and test the new release on every system.
#
# Hashes come from the `<asset>.sha256` files upstream publishes next to each
# release asset, so no asset is downloaded. The one exception is
# fdb_c_types.h, taken from the source tree (see pkgs/common/fdb-headers.nix),
# which has no such file: it is downloaded (a few kB) and hashed here.
#
# Needs: bash, curl, git, jq, nix, sha256sum.
set -euo pipefail

repo=https://github.com/apple/foundationdb
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
nix=(nix --extra-experimental-features nix-command)

log() { printf '%s\n' "$*" >&2; }
die() {
  log "error: $*"
  exit 1
}

fetch() { curl --fail --silent --show-error --location --retry 3 "$@"; }

to_sri() {
  [[ $1 =~ ^[0-9a-f]{64}$ ]] || die "not a sha256 in hex: '$1'"
  "${nix[@]}" hash convert --hash-algo sha256 --to sri "$1"
}

# SRI hash of a release asset, from its upstream .sha256 file.
# Fails (without output) if the release does not have the asset.
asset_hash() { # version asset
  local hex
  hex=$(fetch "$repo/releases/download/$1/$2.sha256" 2>/dev/null | awk 'NR == 1 { print $1 }') || return 1
  [[ -n $hex ]] || return 1
  to_sri "$hex"
}

# SRI hash of fdb_c_types.h at a release tag.
types_hash() { # version
  local hex
  hex=$(fetch "https://raw.githubusercontent.com/apple/foundationdb/$1/bindings/c/foundationdb/fdb_c_types.h" 2>/dev/null | sha256sum | awk '{ print $1 }') || return 1
  to_sri "$hex"
}

# Every upstream release tag, oldest first. Listed with git rather than the
# GitHub API, which rate-limits anonymous callers.
tags=
all_tags() {
  if [[ -z $tags ]]; then
    tags=$(git ls-remote --tags --refs "$repo" | sed -n 's|.*refs/tags/\([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\)$|\1|p' | sort -V)
    [[ -n $tags ]] || die "could not list the tags of $repo"
  fi
  printf '%s\n' "$tags"
}

# Prints "<old hash> <new hash>" for every hash of the table at `file`, for
# release `new`. Fails if the release lacks an asset the table needs.
replacements() { # file new
  local file=$1 new=$2 table path old arch asset hash
  table=$("${nix[@]}" eval --json --file "$file")

  while IFS=$'\t' read -r path old; do
    case $path in
      headers.tarball) asset="fdb-headers-$new.tar.gz" ;;
      headers.types) asset= ;;
      linux.*.libfdb | linux.*.fdbserver | linux.*.fdbcli | linux.*.fdbmonitor | linux.*.fdbbackup | darwin.*.pkg)
        arch=$(jq -r --arg p "${path%.*}" 'getpath($p | split(".")).arch' <<<"$table")
        case ${path##*.} in
          libfdb) asset="libfdb_c.$arch.so" ;;
          pkg) asset="FoundationDB-${new}_$arch.pkg" ;;
          *) asset="${path##*.}.$arch" ;;
        esac
        ;;
      *) die "$file: do not know which release asset '$path' is" ;;
    esac

    if [[ -n $asset ]]; then
      hash=$(asset_hash "$new" "$asset") || {
        log "  $new has no $asset.sha256"
        return 1
      }
    else
      hash=$(types_hash "$new") || {
        log "  $new has no fdb_c_types.h"
        return 1
      }
    fi
    printf '%s %s\n' "$old" "$hash"
  done < <(jq -r 'paths(type == "string" and startswith("sha256-")) as $p | [($p | join(".")), getpath($p)] | @tsv' <<<"$table")
}

update() { # series (X.Y) or release (X.Y.Z)
  local series new= pinned=false file old candidates candidate pairs from to
  if [[ $1 =~ ^([0-9]+\.[0-9]+)\.[0-9]+$ ]]; then
    series=${BASH_REMATCH[1]} new=$1 pinned=true
  elif [[ $1 =~ ^[0-9]+\.[0-9]+$ ]]; then
    series=$1
  else
    die "'$1' is neither a series (7.4) nor a release (7.4.11)"
  fi

  file=$root/pkgs/sources/fdb_${series//./}.nix
  [[ -f $file ]] || die "series $series is not packaged (no ${file#"$root"/})"
  old=$("${nix[@]}" eval --raw --file "$file" version)

  if $pinned; then
    candidates=$new
  else
    # Releases of the series newer than the packaged one, newest first.
    candidates=$(all_tags | grep -E "^${series//./\\.}\.[0-9]+$" | awk -v old="$old" '$0 == old { seen = 1; next } seen' | tac)
  fi

  # A tag can exist before its release assets do: take the newest release
  # that has everything the table needs.
  new=
  for candidate in $candidates; do
    [[ $candidate == "$old" ]] && break
    if pairs=$(replacements "$file" "$candidate"); then
      new=$candidate
      break
    fi
    $pinned && die "$candidate does not have every asset of ${file#"$root"/}"
    log "  skipping $candidate"
  done

  if [[ -z $new ]]; then
    log "$series: $old is up to date"
    return
  fi

  while read -r from to; do
    [[ -n $from ]] || continue
    sed -i "s|\"$from\"|\"$to\"|" "$file"
  done <<<"$pairs"
  sed -i -e "1s|FoundationDB ${old//./\\.},|FoundationDB $new,|" \
    -e "s|^  version = \"${old//./\\.}\";|  version = \"$new\";|" "$file"
  # The "Packaged release" column of the README table.
  sed -i -E "/^\| ${series//./\\.} +\| ${old//./\\.} +\|/s/\| ${old//./\\.} +\|/$(printf '| %-16s |' "$new")/" "$root/README.md"

  [[ $("${nix[@]}" eval --raw --file "$file" version) == "$new" ]] || die "${file#"$root"/}: could not rewrite the version"
  log "$series: $old -> $new"
  printf '%s %s %s\n' "$series" "$old" "$new"
}

if [[ $# -eq 0 ]]; then
  for file in "$root"/pkgs/sources/fdb_*.nix; do
    version=$("${nix[@]}" eval --raw --file "$file" version)
    set -- "$@" "${version%.*}"
  done
fi

for arg in "$@"; do
  update "$arg"
done
