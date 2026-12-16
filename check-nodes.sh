#!/usr/bin/env bash
# 여러 GPU 노드 상태를 한 번에 확인한다 (Termux / WSL / Linux).
# 노드 목록: ~/.gpu-nodes  (한 줄에 "이름 URL 토큰", chmod 600 권장)
#   omen   https://<노드1>.<tailnet>.ts.net          <토큰>
#   victus https://<victus 주소>.ts.net                <토큰>
# 사용: bash check-nodes.sh          -> 상태만
#       bash check-nodes.sh bench    -> 각 노드에서 4096 행렬곱도 실행
set -u
NODES="${GPU_NODES_FILE:-$HOME/.gpu-nodes}"
[ -f "$NODES" ] || { echo "노드 목록이 없습니다: $NODES"; exit 1; }
while read -r name url token; do
  case "$name" in ''|\#*) continue;; esac
  printf '\n== %s (%s)\n' "$name" "$url"
  curl -fsS -m 10 -H "Authorization: Bearer $token" "$url/gpu-status" || echo "  (응답 없음)"
  if [ "${1:-}" = bench ]; then
    echo
    curl -fsS -m 60 -X POST -H "Authorization: Bearer $token" "$url/compute-sample?matrix_size=4096" || echo "  (bench 실패)"
  fi
  echo
done < "$NODES"
