#!/usr/bin/env bash
# scripts/agent/lib/release-notes.sh — T-293: release determinista.
# Biblioteca compartida por update-changelog.sh, close-sprint.sh y
# promote-to-main.sh. Sin efectos al cargarse: solo define funciones.

# release_prev_tag <root>: último tag de versión publicado (v* por semver).
release_prev_tag() {
  git -C "$1" tag --list 'v*' --sort=-v:refname 2>/dev/null | head -1 || true
}

# release_range <root>: imprime "<tag>..HEAD"; aborta (rc=1) si no hay tag
# previo: sin tag no hay rango validado y el changelog arrastraría histórico.
release_range() {
  local root="$1" tag
  tag=$(release_prev_tag "$root")
  if [ -z "$tag" ]; then
    echo "❌ ERROR: sin tag de versión previo; rango de release no validado (T-293)." >&2
    return 1
  fi
  echo "${tag}..HEAD"
}

# release_dedup_subjects: stdin líneas "sha asunto" → una por asunto normalizado.
release_dedup_subjects() {
  awk '{ sha=$1; $1=""; sub(/^ /,""); key=tolower($0); if (!(key in seen)) { seen[key]=1; print sha" "$0 } }'
}

# release_target_sha <root>: SHA de origin/main si HEAD está pusheado en él;
# rc=1 si HEAD no es ancestro de origin/main (push pendiente).
release_target_sha() {
  local root="$1" head origin_main
  head=$(git -C "$root" rev-parse HEAD 2>/dev/null) || return 1
  origin_main=$(git -C "$root" rev-parse origin/main 2>/dev/null) || return 1
  if git -C "$root" merge-base --is-ancestor "$head" "$origin_main" 2>/dev/null; then
    echo "$origin_main"
    return 0
  fi
  echo "❌ ERROR: HEAD no está pusheado en origin/main; release bloqueada (T-293)." >&2
  return 1
}
