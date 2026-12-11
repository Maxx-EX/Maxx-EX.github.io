#!/usr/bin/env bash
# 用法： GH_TOKEN=ghp_xxx bash deploy.sh
# 作用：创建/更新 Maxx-EX.github.io 仓库 -> 推送站点 -> 开启 Pages -> 绑定 xyx-ea.cc.cd -> 等证书 -> 实测访问
set -euo pipefail

: "${GH_TOKEN:?需要 GH_TOKEN}"
OWNER="Maxx-EX"
REPO="Maxx-EX.github.io"
DOMAIN="xyx-ea.cc.cd"
API="https://api.github.com"
cd "$(dirname "$0")"

api() { curl -sS -H "Authorization: token $GH_TOKEN" -H "Accept: application/vnd.github+json" "$@"; }

echo "== 1. 校验令牌 =="
api "$API/user" | python3 -c "import sys,json;d=json.load(sys.stdin);print('login:',d.get('login') or d.get('message'))"

echo "== 2. 创建仓库（已存在则跳过）=="
api -X POST "$API/user/repos" -d "{\"name\":\"$REPO\",\"description\":\"第七十八关·帮助吕羿航追黄俊凤\",\"private\":false,\"auto_init\":false}" \
  | python3 -c "import sys,json;d=json.load(sys.stdin);print('repo:',d.get('full_name') or d.get('message'))"

echo "== 3. 推送文件 =="
rm -rf .git
git init -q -b main
git add -A
git -c user.name="Maxx-EX" -c user.email="maxx-ex@users.noreply.github.com" commit -qm "feat: 第78关迷宫" || true
git remote add origin "https://x-access-token:$GH_TOKEN@github.com/$OWNER/$REPO.git"
git push -f origin main

echo "== 4. 开启 Pages 并绑定域名 =="
api -X POST "$API/repos/$OWNER/$REPO/pages" -d '{"source":{"branch":"main","path":"/"}}' | head -c 400; echo
api -X PUT "$API/repos/$OWNER/$REPO/pages" -d "{\"cname\":\"$DOMAIN\",\"source\":{\"branch\":\"main\",\"path\":\"/\"}}" | head -c 400; echo

echo "== 5. 轮询构建状态 =="
for i in $(seq 1 40); do
  st=$(api "$API/repos/$OWNER/$REPO/pages" | python3 -c "import sys,json;d=json.load(sys.stdin);print(d.get('status'), d.get('cname'), (d.get('https_certificate') or {}).get('state'))")
  echo "  [$i] $st"
  case "$st" in
    built*) break;;
  esac
  sleep 10
done

echo "== 6. 实测访问 =="
for u in "https://$DOMAIN/" "https://www.$DOMAIN/"; do
  printf "%-32s " "$u"
  curl -s -o /dev/null -w '%{http_code}\n' -m 25 "$u" || echo "fail"
done