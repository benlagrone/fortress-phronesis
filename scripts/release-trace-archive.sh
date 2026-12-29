#!/usr/bin/env bash
# Run on the Fortress personal-site deployment host from the prod workflow.
set -Eeuo pipefail
sha=${1:?source SHA}; old=${2:?previous SHA}; graph=${3:?reviewed graph digest}
[[ "$sha" =~ ^[a-f0-9]{40}$ && "$old" =~ ^[a-f0-9]{40}$ && "$graph" =~ ^[a-f0-9]{64}$ && "$sha" != "$old" ]]
exec 9>/run/lock/trace-personal-site-release.lock
flock -w 30 9
umask 077
stage=$(mktemp -d); candidate=''
cleanup() {
  if [[ -n "$candidate" ]]; then docker rm -f "$candidate" >/dev/null || true; fi
  rm -rf "$stage"
}
trap cleanup EXIT
prefix=/root/workspace/benjaminlagrone-static-
compose=deploy/docker-compose.fortress-phronesis.yml
image="benjaminlagrone-static:sha-$sha"
current() { docker inspect -f '{{.Config.Image}}' benjaminlagrone-static; }
[[ "$(current)" == "benjaminlagrone-static:sha-$old" && -f "$prefix$old/$compose" ]]
docker image inspect "benjaminlagrone-static:sha-$old" >/dev/null
git init -q --bare "$stage/git"
export GIT_SSH_COMMAND='ssh -o BatchMode=yes -o StrictHostKeyChecking=yes'
git -C "$stage/git" fetch -q --no-tags git@github.com:benlagrone/benjaminlagrone.com.git refs/heads/main
git -C "$stage/git" merge-base --is-ancestor "$sha" FETCH_HEAD
git -C "$stage/git" archive --format=tar "$sha" > "$stage/site.tar"
mkdir "$stage/source"; tar -xf "$stage/site.tar" -C "$stage/source"
cd "$stage/source"
echo "$graph  trace/graph.json" | sha256sum -c -
files=(index.html viewer.js viewer.css graph.json collection.jsonld)
collection=trace/adam-to-jesus
(cd "$collection"; sha256sum "${files[@]}") > "$stage/chart.sha256"
# Re-use a release directory only when its original archive matches byte-for-byte.
archive_sum=$(sha256sum "$stage/site.tar" | cut -d' ' -f1)
if [[ -e "$prefix$sha" ]]; then
  [[ "$(cat "$prefix$sha/.trace-tar-sha256")" == "$archive_sum" ]]
else
  mkdir -m 700 "$prefix$sha"
  tar -xf "$stage/site.tar" -C "$prefix$sha"
  echo "$archive_sum" > "$prefix$sha/.trace-tar-sha256"
fi
start() {
  (cd "$prefix$1"; STATIC_SITE_IMAGE_TAG="sha-$1" docker compose -p benjaminlagrone-static -f "$compose" up -d --no-build)
}
(cd "$prefix$sha"; STATIC_SITE_IMAGE_TAG="sha-$sha" docker compose -p benjaminlagrone-static -f "$compose" build)
docker run --rm --network none --entrypoint nginx "$image" -t
candidate=$(docker run -d --network none "$image")
for delay in 0 1 2 3; do
  sleep "$delay"; if docker exec "$candidate" wget -qO /dev/null http://127.0.0.1/lineage/; then break; fi
done
while read -r digest file; do
  got=$(docker exec "$candidate" wget -qO- "http://127.0.0.1/lineage/adam-to-jesus/$file" | sha256sum | cut -d' ' -f1)
  [[ "$got" == "$digest" ]]
done < "$stage/chart.sha256"
[[ "$(current)" == "benjaminlagrone-static:sha-$old" ]]
rollback() {
  code=$?; trap - ERR
  echo 'Public verification or deployment failed. Restoring the previous exact site image.' >&2
  start "$old"
  exit "$code"
}
trap rollback ERR
start "$sha"
# Keep the previous image and its compose directory available throughout verification.
curl -fsS --retry 8 --retry-connrefused --retry-all-errors --retry-delay 1 http://127.0.0.1:18020/lineage/ >/dev/null
python3 "$(dirname "${BASH_SOURCE[0]}")/verify-trace-release.py" "$graph"
for base in https://benjaminlagrone.com/lineage https://lineage.benjaminlagrone.com; do
  while read -r digest file; do
    route="$file"; if [[ "$file" == index.html ]]; then route=''; fi
    got=$(curl -fsS --max-time 25 "$base/adam-to-jesus/$route" | sha256sum | cut -d' ' -f1)
    [[ "$got" == "$digest" ]]
  done < "$stage/chart.sha256"
done
[[ "$(current)" == "$image" ]]
trap - ERR
printf 'Verified live %s on both Trace routes. Previous site image preserved.\n' "$image"
