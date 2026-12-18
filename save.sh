#!/usr/bin/env bash
set -e

msg="${1:-chore: update project}"

git status -s
git add -A

if git diff --cached --quiet; then
  echo "변경된 내용이 없어 커밋을 건너뜁니다."
  exit 0
fi

git commit -m "$msg"
git push
echo "완료: $msg"
