#!/usr/bin/env bash
#
# 비밀 정보 검사. 비밀번호·토큰·개인키가 들어가거나 게시 글에 HTML 주석이 남으면 실패한다.
#
# 사용: bash tools/check-private.sh [검사할 경로...]   (기본: _posts index.html pages _data _config.yml docs README.md, 있으면 _drafts)

set -euo pipefail

cd "$(dirname "$0")/.."

patterns_file=$(mktemp)
trap 'rm -f "$patterns_file"' EXIT

# 막는 것: 비밀번호·토큰·개인키 형태
cat >"$patterns_file" <<'ALWAYS'
-----BEGIN [A-Z ]*PRIVATE KEY-----
(password|passwd|비밀번호)[[:space:]]*[:=][[:space:]]*[^[:space:]<]+
gh[pousr]_[A-Za-z0-9]{30,}
ALWAYS

if [[ $# -gt 0 ]]; then
  targets=("$@")
else
  targets=(_posts index.html pages _data _config.yml docs README.md)
  [[ -d _drafts ]] && targets+=(_drafts)
fi

# 아직 없는 경로(글이 하나도 없을 때의 _posts 등)는 뺀다.
existing=()
for t in "${targets[@]}"; do [[ -e "$t" ]] && existing+=("$t"); done
targets=("${existing[@]}")

if grep -rniE -f "$patterns_file" --include='*.md' --include='*.yml' --include='*.yaml' --include='*.html' "${targets[@]}"; then
  echo "비밀 정보가 발견됐다. 위 줄을 고친 뒤 다시 실행한다." >&2
  exit 1
fi
# 게시 글에는 HTML 주석이 남으면 안 된다. 초안의 출처·확인 필요·경험 자리 주석은 페이지 소스에 그대로 나간다.
if [[ -d _posts ]] && grep -rln --include='*.md' -e '<!--' _posts; then
  echo "게시 글(_posts)에 HTML 주석이 남아 있다. 출처·확인 필요·경험 주석을 지운 뒤 다시 실행한다." >&2
  exit 1
fi
echo "비밀 정보 검사 통과"
