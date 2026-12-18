cat << 'EOF' > quick-push.sh
#!/usr/bin/env bash
set -e
stamp=$(date "+%Y-%m-%d %H:%M")
git status -s
git add -A
git diff --cached --quiet && { echo "변경사항 없음"; exit 0; }
git commit -m "wip: auto save ($stamp)"
git push
EOF
chmod +x quick-push.sh