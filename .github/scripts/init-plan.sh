#!/usr/bin/env bash
set -euo pipefail

IMG="$1"
PLAN_PATH="$2"
TMP_ROOTFS="$3"

cat > "${PLAN_PATH}" <<'EOF'
image: ""
chunk_rule:
  max_chunk_size: "50MB"
  max_dir_level: 2
chunks: []
EOF

yq -i ".image = \"${IMG}\"" "${PLAN_PATH}"

CHUNK_ARRAY=()
while IFS= read -r dir; do
  dir_rel="${dir#${TMP_ROOTFS}}"
  du_kb=$(du -s "${dir}" | awk '{print $1}')
  du_mb=$(( du_kb / 1024 ))
  id=$(echo "${dir_rel}" | tr '/' '_' | sed 's/^_//')
  item=$(jq -n \
    --arg id "${id}" \
    --arg path "${dir_rel}" \
    --arg size "${du_mb}M" \
    '{id:$id, path:$path, size:$size, status:"pending", repo:"", release_url:"", sha256:""}')
  CHUNK_ARRAY+=("${item}")
done < <(find "${TMP_ROOTFS}" -mindepth 2 -maxdepth 2 -type d | sort)

printf '%s\n' "${CHUNK_ARRAY[@]}" | jq -s '.' | yq -i ".chunks = input" "${PLAN_PATH}"
