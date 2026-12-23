#!/usr/bin/env bash
#
# Publish the API reference end to end, from a laptop, in one command.
#
#   ./deploy/publish.sh              # the whole chain
#   ./deploy/publish.sh api          # API only — spec, push, deploy, verify
#   ./deploy/publish.sh api docs     # several targets, in the chain's own order
#   ./deploy/publish.sh --skip mcp   # everything except one target
#   ./deploy/publish.sh --list       # what the target names are
#   ./deploy/publish.sh --dry-run    # say what it would do, touch nothing
#   ./deploy/publish.sh --no-backup  # skip the database backup before the API deploy
#   ./deploy/publish.sh rollback admin   # back to the version before the last deploy
#                                       # (api | admin | partners | web)
#
# Before an API deploy the production database is dumped and the dump is restored into a
# throwaway container to prove it works (deploy/db-backup.sh, kept 7 days in /root/db-backups).
# Before every deploy the previous commit is written to .deploy-state/<target>.prev and a
# frontend's previous build is kept as .next.prev, which is what `rollback` goes back to.
#
# Naming a target skips everything else, including its verification. The order
# below never changes: `api docs` and `docs api` both deploy the API first,
# because the docs build reads the live spec.
#
# The chain exists because the two halves are coupled and ordered: the docs site
# builds its API Reference by fetching the live spec from api.loyalty.lt, so the
# API must be deployed first or the docs publish the previous API surface.
#
#   1. regenerate the OpenAPI spec locally and commit it if it changed
#   2. push api.loyalty.lt and docs.loyalty.lt
#   3. deploy api.loyalty.lt, clear its caches, regenerate its spec
#   4. verify the live spec: no ghost endpoints, credentials declared correctly
#   5. deploy the frontends (admin, partners, loyalty.lt) and reload them
#   5b. deploy the MCP servers (sales agent + partner agents) and reload them
#   6. deploy docs.loyalty.lt against that now-correct spec
#   7. verify the published pages and the frontends
#
# Every app is a git checkout on the server, so deploys are `git pull` all the
# way down. Only our own pm2 processes are reloaded: the box also runs unrelated
# projects (avitra, care, convylo, manskin, meet), and `pm2 restart all` would
# take those down too. Pass --restart-all if you really mean every process.
#
# Every step is idempotent — re-running it when nothing changed is a no-op.

set -euo pipefail

SSH_HOST="root@185.170.198.15"
SSH_PORT=29485
SSH_KEY="$HOME/.ssh/id_ed25519"
REMOTE_ROOT="/var/www/vhosts/loyalty.lt"

DOCS_LOCAL="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
API_LOCAL="$(cd "$DOCS_LOCAL/../api.loyalty.lt" && pwd)"

# vietinis katalogas | nuotolinis katalogas | pm2 proceso vardas | viešas adresas
# loyalty.lt serveryje gyvena `httpdocs`, ne to paties pavadinimo kataloge.
# vietinis katalogas | nuotolinis katalogas | pm2 vardas | adresas | taikinys
FRONTENDS=(
  "admin.loyalty.lt|admin.loyalty.lt|admin.loyalty.lt|https://admin.loyalty.lt|admin"
  "partners.loyalty.lt|partners.loyalty.lt|partners.loyalty.lt|https://partners.loyalty.lt|partners"
  "loyalty.lt|httpdocs|loyalty.lt|https://loyalty.lt|web"
)

# MCP serveriai: tie patys git checkout'ai, tik node procesai be Next.js.
# `mcp.loyalty.lt` yra partnerių serveris - jį naudos visi partneriai, todėl jam
# tenka trumpiausias vardas. `mcp-admin.loyalty.lt` - mūsų pačių pardavimų
# agentas. Jie atskiri sąmoningai: administracinis turi mūsų servisinį raktą ir
# mato viską, partnerių neturi jokio rakto ir mato tik tiek, kiek duoda
# užklausą atsiuntęs partneris.
# vietinis katalogas | nuotolinis katalogas | pm2 vardas | GitHub repo | sveikatos adresas
MCP_SERVERS=(
  "mcp/mcp.loyalty.lt|mcp.loyalty.lt|mcp.loyalty.lt|https://github.com/Loyalty-lt/mcp.git|https://mcp.loyalty.lt/health"
  "mcp/mcp-admin.loyalty.lt|mcp-admin.loyalty.lt|mcp-admin.loyalty.lt|https://github.com/Loyalty-lt/mcp-admin.git|https://mcp-admin.loyalty.lt/health"
)

# Pašto tarpininkas (admin pašto klientui): toks pat node procesas kaip MCP, viešai
# pasiekiamas per admin.loyalty.lt/mail-gateway/ (nginx proxy į 127.0.0.1:3094).
MAIL_GATEWAY="mail-gateway.loyalty.lt|mail-gateway.loyalty.lt|mail-gateway.loyalty.lt|https://github.com/Loyalty-lt/mail-gateway.git|https://admin.loyalty.lt/mail-gateway/health"

# Ką galima deployinti atskirai. `staging` visada eina su `api` - jie privalo
# turėti tą patį commit'ą, kitaip integratoriai testuoja API, kurio nebėra.
TARGETS_ALL=(api admin partners web mcp mail docs)

DRY_RUN=0
RESTART_ALL=0
BACKUP=1
ROLLBACK=
SELECTED=()
SKIPPED=()

target_exists() {
  local needle="$1" item
  for item in "${TARGETS_ALL[@]}"; do
    [[ "$item" == "$needle" ]] && return 0
  done
  return 1
}

while (( $# )); do
  case "$1" in
    --dry-run) DRY_RUN=1 ;;
    --restart-all) RESTART_ALL=1 ;;
    --no-backup) BACKUP=0 ;;
    rollback)
      shift
      [[ $# -gt 0 ]] || { echo "rollback be taikinio (api | admin | partners | web)" >&2; exit 2; }
      ROLLBACK="$1"
      ;;
    --list)
      printf 'Taikiniai: %s\n' "${TARGETS_ALL[*]}"
      printf '  api      api.loyalty.lt + staging + OpenAPI spec\n'
      printf '  admin    admin.loyalty.lt\n'
      printf '  partners partners.loyalty.lt\n'
      printf '  web      loyalty.lt\n'
      printf '  mcp      mcp.loyalty.lt ir mcp-admin.loyalty.lt\n'
      printf '  mail     mail-gateway.loyalty.lt (admin pašto tarpininkas)\n'
      printf '  docs     docs.loyalty.lt\n'
      exit 0
      ;;
    --skip)
      shift
      [[ $# -gt 0 ]] || { echo "--skip be taikinio" >&2; exit 2; }
      target_exists "$1" || { echo "nežinomas taikinys: $1 (žr. --list)" >&2; exit 2; }
      SKIPPED+=("$1")
      ;;
    -*) echo "unknown flag: $1" >&2; exit 2 ;;
    *)
      target_exists "$1" || { echo "nežinomas taikinys: $1 (žr. --list)" >&2; exit 2; }
      SELECTED+=("$1")
      ;;
  esac
  shift
done

# Nieko nenurodyta - visa grandinė, kaip ir buvo.
if [[ ${#SELECTED[@]} -eq 0 ]]; then
  SELECTED=("${TARGETS_ALL[@]}")
fi

want() {
  local needle="$1" item
  for item in ${SKIPPED[@]+"${SKIPPED[@]}"}; do
    [[ "$item" == "$needle" ]] && return 1
  done
  for item in "${SELECTED[@]}"; do
    [[ "$item" == "$needle" ]] && return 0
  done
  return 1
}

# Ar deployinam bent vieną frontend'ą.
want_any_frontend() {
  want admin || want partners || want web
}

bold() { printf '\n\033[1m==> %s\033[0m\n' "$1"; }
warn() { printf '\033[33m    %s\033[0m\n' "$1"; }
die() { printf '\033[31m\nFAILED: %s\033[0m\n' "$1" >&2; exit 1; }

remote() {
  ssh -i "$SSH_KEY" -p "$SSH_PORT" -o BatchMode=yes "$SSH_HOST" "$@"
}

# nvm is not loaded by non-interactive shells, so anything needing node/pm2 goes
# through this rather than `remote` directly.
remote_node() {
  remote "export NVM_DIR=\$HOME/.nvm && . \"\$NVM_DIR/nvm.sh\" && $*"
}

run() {
  if (( DRY_RUN )); then
    warn "would run: $*"
  else
    "$@"
  fi
}

STATE_DIR="$REMOTE_ROOT/.deploy-state"

# ------------------------------------------------------------------ rollback
#
# Back to the commit (and, for a frontend, the build) from before the last deploy. Migrations
# are additive only, so the code can go back without touching the database.
rollback_api() {
  remote "set -e
    prev=\$(cat $STATE_DIR/api.prev)
    for app in api.loyalty.lt staging-api.loyalty.lt; do
      cd $REMOTE_ROOT/\$app
      git checkout -- storage/api-docs/api-docs.json 2>/dev/null || true
      git stash push -m 'rollback \$(date -Iseconds)' >/dev/null 2>&1 || true
      git reset --hard -q \$prev
      composer install --no-dev --no-interaction --optimize-autoloader --quiet
      php artisan route:clear >/dev/null && php artisan config:clear >/dev/null
      php artisan queue:restart >/dev/null
      echo \"    \$app -> \$(git log --oneline -1 | cut -c1-70)\"
    done"
}

rollback_frontend() {
  local target="$1" entry local_dir remote_dir pm2_name _url t
  for entry in "${FRONTENDS[@]}"; do
    IFS='|' read -r local_dir remote_dir pm2_name _url t <<< "$entry"
    [[ "$t" == "$target" ]] || continue
    remote_node "set -e
      cd $REMOTE_ROOT/$remote_dir
      prev=\$(cat $STATE_DIR/$target.prev)
      git stash push -m 'rollback \$(date -Iseconds)' >/dev/null 2>&1 || true
      git reset --hard -q \$prev
      npm ci --no-audit --no-fund --prefer-offline --silent
      if [ -d .next.prev ]; then rm -rf .next.rolledback; mv .next .next.rolledback; mv .next.prev .next; else npm run build >/dev/null; fi
      pm2 reload ecosystem.config.cjs --update-env >/dev/null
      echo \"    $remote_dir -> \$(git log --oneline -1 | cut -c1-70)\""
    return 0
  done
  die "nežinomas taikinys rollback'ui: $target"
}

if [[ -n "$ROLLBACK" ]]; then
  bold "Rolling back $ROLLBACK"
  case "$ROLLBACK" in
    api) rollback_api ;;
    *) rollback_frontend "$ROLLBACK" ;;
  esac
  exit 0
fi

# ---------------------------------------------------------------- preflight

bold "Preflight"

# Tikrinam ir push'inam tik tai, ką deployinam - kitaip vieno švaraus taikinio
# deploy'as krenta dėl kito repo nešvaraus medžio.
ALL_REPOS=()
want api && ALL_REPOS+=("$API_LOCAL")
want docs && ALL_REPOS+=("$DOCS_LOCAL")
for entry in "${FRONTENDS[@]}"; do
  IFS='|' read -r local_dir _rest _pm2 _url target <<< "$entry"
  want "$target" && ALL_REPOS+=("$DOCS_LOCAL/../$local_dir")
done

# MCP serveris gali būti dar nesuklonuotas į šį laptopą - tada jo tiesiog
# nedeployinam, o ne stabdom visą grandinę.
MCP_PRESENT=()
NODE_SERVICES=()
if want mcp; then NODE_SERVICES+=("${MCP_SERVERS[@]}"); fi
if want mail; then NODE_SERVICES+=("$MAIL_GATEWAY"); fi
if [[ -n "${NODE_SERVICES[*]+x}" ]]; then
  for entry in "${NODE_SERVICES[@]}"; do
    IFS='|' read -r local_dir _rest <<< "$entry"
    if [[ -d "$DOCS_LOCAL/../$local_dir/.git" ]]; then
      MCP_PRESENT+=("$entry")
      ALL_REPOS+=("$DOCS_LOCAL/../$local_dir")
    else
      warn "$local_dir: nėra vietinio checkout'o - praleidžiam"
    fi
  done
fi

for repo in ${ALL_REPOS[@]+"${ALL_REPOS[@]}"}; do
  [[ -d "$repo/.git" ]] || die "$(basename "$repo") is not a git checkout"
  branch=$(git -C "$repo" branch --show-current)
  [[ "$branch" == "main" ]] || die "$(basename "$repo") is on '$branch', not main"
  echo "    $(basename "$repo"): main @ $(git -C "$repo" log --oneline -1)"
done

remote 'echo ok' >/dev/null 2>&1 || die "cannot reach $SSH_HOST:$SSH_PORT — check the VPN and that $SSH_KEY is the right key"
echo "    ssh: reachable"

# Lockfile'ai generuojami macOS'e, o buildas sukasi Linux'e. npm į lock'ą įrašo
# tik tos platformos optional binarus, todėl serveryje trūkdavo
# lightningcss / @tailwindcss/oxide / @parcel/watcher — ir deploy'as lūždavo
# viduryje. Trūkstamą binarą reikia deklaruoti `optionalDependencies`.
for entry in "${FRONTENDS[@]}"; do
  IFS='|' read -r local_dir _rest _pm2 _url target <<< "$entry"
  want "$target" || continue
  repo="$DOCS_LOCAL/../$local_dir"
  [[ -f "$repo/package-lock.json" ]] || continue
  missing=$(python3 - "$repo/package-lock.json" <<'PYCHECK'
import json, re, sys

lock = json.load(open(sys.argv[1]))
packages = lock.get("packages", {})
names = {k[len("node_modules/"):] for k in packages if k.startswith("node_modules/")}

missing = []
for name in sorted(names):
    m = re.match(r"^(.*)-darwin-(?:arm64|x64)$", name)
    if not m:
        continue
    family = m.group(1)
    if not any(n.startswith(f"{family}-linux-x64") for n in names):
        missing.append(family)

print("\n".join(missing))
PYCHECK
)
  if [[ -n "$missing" ]]; then
    warn "$local_dir: lock'e tik darwin binarai — $(echo "$missing" | tr '\n' ' ')"
    warn "    jei buildas serveryje kris ties vienu iš jų, įrašyk *-linux-x64-* į package.json optionalDependencies ir paleisk 'npm install --package-lock-only'"
  fi
done

# Vertimų auditas prieš deploy'ą.
#
# Trys tokios klaidos jau buvo pasiekusios production ir visos praėjo pro `tsc`
# bei `next build`: `navigation.email.*`, `environment.production`,
# `{lead.status}` be t(). Tikrinam čia, laptope, o ne serveryje: serveryje
# medis ateina per `git pull`, tad būtų per vėlu.
for entry in "${FRONTENDS[@]}"; do
  IFS='|' read -r local_dir _rest _pm2 _url target <<< "$entry"
  want "$target" || continue
  repo="$DOCS_LOCAL/../$local_dir"
  [[ -f "$repo/scripts/i18n-audit.mjs" ]] || continue
  if ! out=$(cd "$repo" && node scripts/i18n-audit.mjs 2>&1); then
    echo "$out" | tail -3
    die "$local_dir: vertimų auditas rado naujų spragų"
  fi
  echo "    $local_dir — $(echo "$out" | tail -1)"
done

# ------------------------------------------------- 1. regenerate the spec

if want api; then
bold "Regenerating the OpenAPI spec from the annotations"

if (( DRY_RUN )); then
  warn "would run php artisan l5-swagger:generate in $API_LOCAL"
else
  (cd "$API_LOCAL" && php artisan l5-swagger:generate >/dev/null)
  if ! git -C "$API_LOCAL" diff --quiet -- storage/api-docs/api-docs.json; then
    echo "    spec changed — committing"
    git -C "$API_LOCAL" add storage/api-docs/api-docs.json
    git -C "$API_LOCAL" commit -q -m "chore: regenerate the OpenAPI spec"
  else
    echo "    spec unchanged"
  fi
fi
fi

# ------------------------------------------------------------- 2. push

bold "Pushing"

for repo in ${ALL_REPOS[@]+"${ALL_REPOS[@]}"}; do
  name=$(basename "$repo")
  if [[ -n "$(git -C "$repo" status --porcelain --untracked-files=no)" ]]; then
    die "$name has uncommitted tracked changes — commit or stash them first"
  fi
  # api.loyalty.lt's auto-version workflow commits the bumped VERSION back to main,
  # so the remote is routinely ahead of a laptop that has not fetched since.
  run git -C "$repo" fetch --quiet origin main
  behind=$(git -C "$repo" rev-list --count "main..origin/main" 2>/dev/null || echo 0)
  if [[ "$behind" != "0" ]] && ! (( DRY_RUN )); then
    echo "    $name: $behind commit(s) behind — rebasing"
    git -C "$repo" pull --rebase --quiet origin main || die "$name: rebase hit a conflict, resolve it and re-run"
  fi

  ahead=$(git -C "$repo" rev-list --count "origin/main..main" 2>/dev/null || echo 0)
  if [[ "$ahead" == "0" ]]; then
    echo "    $name: already pushed"
  else
    echo "    $name: pushing $ahead commit(s)"
    run git -C "$repo" push origin main

    # api.loyalty.lt CI pakelia VERSION atskiru `[skip ci]` commit'u ~minutę po push'o.
    # Deployinant iš karto production gaudavo kodą be jo, o staging (deployinamas vėliau)
    # - su juo: production likdavo viena versija žemiau (2026-11-28, du kartus per dieną).
    if [[ "$name" == "api.loyalty.lt" ]] && ! (( DRY_RUN )); then
      pushed=$(git -C "$repo" rev-parse HEAD)
      echo "    $name: waiting for the auto-version commit"
      for _ in $(seq 1 36); do
        git -C "$repo" fetch --quiet origin main
        [[ "$(git -C "$repo" rev-parse origin/main)" != "$pushed" ]] && break
        sleep 5
      done
      if [[ "$(git -C "$repo" rev-parse origin/main)" == "$pushed" ]]; then
        warn "$name: no VERSION bump after 3 min — deploying without it"
      else
        git -C "$repo" merge --ff-only --quiet origin/main
        echo "    $name: VERSION $(git -C "$repo" show origin/main:VERSION)"
      fi
    fi
  fi
done

# -------------------------------------------------------- 3. deploy api

if want api; then
bold "Deploying api.loyalty.lt"

if (( DRY_RUN )); then
  warn "would back up the database, pull, clear caches and regenerate the spec on the server"
else
  if (( BACKUP )); then
    remote "bash -s" < "$DOCS_LOCAL/deploy/db-backup.sh" || die "database backup or its restore check failed — nothing deployed"
  else
    warn "--no-backup: no database backup before this deploy"
  fi
  remote "mkdir -p $STATE_DIR && git -C $REMOTE_ROOT/api.loyalty.lt rev-parse HEAD > $STATE_DIR/api.prev"
  remote "set -e
    cd $REMOTE_ROOT/api.loyalty.lt
    # l5-swagger rewrites this tracked file in place on every deploy, so the tree is
    # permanently dirty here and --ff-only refuses. It is regenerated two lines down.
    git checkout -- storage/api-docs/api-docs.json 2>/dev/null || true
    git pull --ff-only origin main
    # Priklausomybės buvo diegiamos rankomis, tad po framework'o atnaujinimo
    # serveris liktų su senu vendor/ ir kristų. Staging tai darė, production ne.
    composer install --no-dev --no-interaction --optimize-autoloader --quiet
    php artisan route:clear
    php artisan config:clear
    php artisan l5-swagger:generate
    # Without these caches every request re-read all config and ~2700 routes (~0.3 s on this box).
    # Built as the vhost user so the files and any log line they write are not root's.
    u=\$(stat -c %U .)
    runuser -u \"\$u\" -- php artisan config:cache >/dev/null
    runuser -u \"\$u\" -- php artisan route:cache >/dev/null
    runuser -u \"\$u\" -- php artisan event:cache >/dev/null
    php artisan queue:restart" | tail -4
fi

# NOTE: migrations are deliberately not run here. Laravel refuses to migrate a
# production database without a confirmation prompt, and forcing past it from a
# script is how someone loses data. Run them yourself when a deploy adds one:
#   ssh -i ~/.ssh/id_ed25519 -p 29485 root@185.170.198.15
#   cd /var/www/vhosts/loyalty.lt/api.loyalty.lt && php artisan migrate
if ! (( DRY_RUN )); then
  pending=$(remote "cd $REMOTE_ROOT/api.loyalty.lt && php artisan migrate:status 2>/dev/null | grep -c 'Pending' || true")
  if [[ "${pending:-0}" != "0" ]]; then
    warn "$pending migration(s) pending on production — run 'php artisan migrate' there yourself"
  fi
fi
fi

# ---------------------------------------------------- 3b. deploy staging

if want api; then
bold "Deploying staging-api.loyalty.lt"

# Staging ships the same commit as production, always. Integrators build against
# staging; when it lags, they are testing an API that no longer exists. It sat
# seven minor versions behind before this step existed.
if (( DRY_RUN )); then
  warn "would pull, composer install, migrate and clear caches on staging"
else
  if remote "test -d $REMOTE_ROOT/staging-api.loyalty.lt/.git"; then
    remote "$REMOTE_ROOT/staging-api.loyalty.lt/deploy/staging-deploy.sh" 2>&1 | grep -E '==>|version|FAILED' | tail -8
  else
    warn "staging is not a git checkout yet — run deploy/staging-bootstrap.sh on the server once"
    warn "  ssh -i ~/.ssh/id_ed25519 -p 29485 root@185.170.198.15"
    warn "  cd $REMOTE_ROOT/staging-api.loyalty.lt && ./deploy/staging-bootstrap.sh"
  fi
fi
fi

# ------------------------------------------------------ 4. verify the API

if want api; then
bold "Verifying the live spec"

if (( DRY_RUN )); then
  warn "would check the live spec for ghosts and credential declarations"
else
  node - <<'NODE' || die "the live spec is wrong — docs not deployed"
const GHOSTS = [
  '/{locale}/shop/auth/logout',
  '/{locale}/shop/points/summary',
  '/{locale}/shop/game-sessions/history',
  '/{locale}/shop/shops/nearby',
];
const REQUIRED = [
  '/{locale}/shop/transactions/create',
  '/{locale}/shop/coupons/verify',
  '/{locale}/sms/send',
];

const res = await fetch('https://api.loyalty.lt/docs?api-docs.json', { cache: 'no-store' });
if (!res.ok) { console.error(`    spec fetch failed: ${res.status}`); process.exit(1); }
const spec = await res.json();
const paths = spec.paths ?? {};
let bad = 0;

for (const p of GHOSTS) if (paths[p]) { console.error(`    ghost endpoint still published: ${p}`); bad++; }
for (const p of REQUIRED) if (!paths[p]) { console.error(`    endpoint missing from the spec: ${p}`); bad++; }

// X-API-Key and X-API-Secret must be required together. As separate entries in the
// security array they mean "either one", and the reference renders a picker.
const METHODS = ['get', 'post', 'put', 'patch', 'delete'];
for (const [p, item] of Object.entries(paths)) {
  if (!/^\/\{locale\}\/(shop|sms)\b/.test(p)) continue;
  for (const [m, op] of Object.entries(item)) {
    if (!METHODS.includes(m)) continue;
    const sec = op.security;
    if (!sec) continue;
    const usesKey = JSON.stringify(sec).includes('apiKey');
    if (!usesKey) continue;
    const both = sec.length === 1 && 'apiKey' in sec[0] && 'apiSecret' in sec[0];
    if (!both) { console.error(`    ${m.toUpperCase()} ${p}: apiKey/apiSecret are alternatives, not both`); bad++; }
  }
}

// The docs document one response envelope. Assert the live API still returns it,
// rather than trusting the prose — this is exactly what drifted once already.
const ok = await fetch('https://api.loyalty.lt/lt/site/partners/categories');
const okBody = await ok.json();
for (const k of ['success', 'code', 'request_id']) {
  if (!(k in okBody)) { console.error(`    success envelope is missing "${k}"`); bad++; }
}

const err = await fetch('https://api.loyalty.lt/lt/shop/transactions');
const errBody = await err.json();
for (const k of ['success', 'code', 'message', 'request_id']) {
  if (!(k in errBody)) { console.error(`    error envelope is missing "${k}"`); bad++; }
}
if (errBody.code === err.status) {
  console.error(`    error "code" equals the HTTP status — the docs say it is a separate application code`);
  bad++;
}

if (bad) process.exit(1);
const n = Object.keys(paths).filter((p) => /^\/\{locale\}\/(shop|sms)\b/.test(p)).length;
console.log(`    ok — ${n} public paths, no ghosts, credentials required together, envelope as documented`);
NODE
fi
fi

# Serveris visada turi atitikti GitHub. Vietiniai serverio pakeitimai deploy'o
# nestabdo: sekami failai keliauja į `git stash`, o nesekami, kuriuos parsiunčiamas
# commit'as perrašytų, — į $REMOTE_ROOT/.deploy-backups/<app>/<laikas>/.
# Niekas netrinama, viskas atkuriama, bet medis po šito sutampa su origin/main.
sync_from_github() {
  local dest="$1" app="$2"
  # Nekintamas tekstas — kabutėse esantys $ turi likti nuotoliniam shell'ui,
  # todėl heredoc'as cituotas, o vietos kintamieji įrašomi per sed.
  cat <<'REMOTE' | sed -e "s#__DEST__#$dest#g" -e "s#__BACKUP__#$REMOTE_ROOT/.deploy-backups/$app#g"
set -e
cd __DEST__
git fetch -q origin main
dirty=$(git status --porcelain --untracked-files=no)
if [ -n "$dirty" ]; then
  echo "    pakeisti sekami failai — į stash:"
  echo "$dirty" | sed 's/^/      /'
  git stash push -m "publish.sh $(date -Iseconds)" >/dev/null
fi
blockers=$(git diff --name-only HEAD FETCH_HEAD | while read -r f; do
  if [ -e "$f" ] && ! git ls-files --error-unmatch "$f" >/dev/null 2>&1; then printf '%s\n' "$f"; fi
done)
if [ -n "$blockers" ]; then
  backup=__BACKUP__/$(date +%Y%m%d-%H%M%S)
  echo "    nesekami failai, kuriuos perrašo GitHub — į $backup:"
  echo "$blockers" | sed 's/^/      /'
  echo "$blockers" | while read -r f; do
    mkdir -p "$backup/$(dirname "$f")"
    mv "$f" "$backup/$f"
  done
fi
git merge --ff-only FETCH_HEAD
REMOTE
}

# -------------------------------------------------- 5. deploy the frontends

if want_any_frontend; then
bold "Deploying the frontends"

for entry in "${FRONTENDS[@]}"; do
  IFS='|' read -r local_dir remote_dir pm2_name _url target <<< "$entry"
  want "$target" || continue
  dest="$REMOTE_ROOT/$remote_dir"

  if (( DRY_RUN )); then
    warn "would sync with GitHub, npm ci, build and reload pm2 '$pm2_name' in $dest"
    continue
  fi

  echo "    $local_dir -> $remote_dir"

  # The commit and the build before this deploy are what `rollback` returns to.
  remote "mkdir -p $STATE_DIR && git -C $dest rev-parse HEAD > $STATE_DIR/$target.prev"

  # Medis sulyginamas su GitHub (žr. sync_from_github), tada npm ci pagal
  # atsiųstą package-lock.json ir build. An app whose next.config reads NEXT_DIST_DIR (admin)
  # builds next to the live .next and is swapped in only after a good build; the others still
  # build in place. A failed build stops here, before pm2 is reloaded.
  if out=$(remote_node "$(sync_from_github "$dest" "$remote_dir")
    npm ci --no-audit --no-fund --prefer-offline --silent
    rm -rf .next-build
    # tsconfig includes .next/types and .next/dev/types: the live (or a dev)  build's route types point at pages a deploy may
    # have removed and fail the new build's type check. The running server never reads them.
    rm -rf .next/types .next/dev/types
    NEXT_DIST_DIR=.next-build npm run build" 2>&1); then build_ok=1; else build_ok=0; fi
  echo "$out" | grep -iE 'compiled|error|failed|warn|files changed|stash|backup|github' | tail -8
  (( build_ok )) || die "$local_dir build failed — not reloaded (the live version keeps running)"

  remote_node "cd $dest && if [ -d .next-build ]; then rm -rf .next.prev; [ -d .next ] && mv .next .next.prev; mv .next-build .next; fi
    pm2 reload ecosystem.config.cjs --update-env" >/dev/null
  echo "    pm2 reloaded $pm2_name"
done

if (( RESTART_ALL )) && ! (( DRY_RUN )); then
  warn "--restart-all: restarting EVERY pm2 process on the box, including unrelated projects"
  remote_node "pm2 restart all" >/dev/null
fi

if ! (( DRY_RUN )); then
  remote_node "pm2 save" >/dev/null
fi
fi

# --------------------------------------------------- 5b. deploy the MCPs

if want mcp || want mail; then
bold "Deploying the node services (MCP, mail gateway)"

# Tuščias masyvas su `set -u` bash 3.2 (macOS) laikomas neapibrėžtu, todėl sąlyga.
for entry in ${MCP_PRESENT[@]+"${MCP_PRESENT[@]}"}; do
  IFS='|' read -r local_dir remote_dir pm2_name repo_url health <<< "$entry"
  dest="$REMOTE_ROOT/$remote_dir"

  if (( DRY_RUN )); then
    warn "would sync with GitHub, npm ci, build and reload pm2 '$pm2_name' in $dest"
    continue
  fi

  echo "    $local_dir -> $remote_dir"

  if ! remote "test -d $dest/.git"; then
    if remote "test -d $dest"; then
      # Katalogas buvo užkeltas rankomis, be git. Paverčiam jį checkout'u vietoje:
      # `reset --hard` nesekamų failų netrina, tad .env, logs/ ir node_modules/
      # lieka kaip buvę, o medis nuo šiol sutampa su GitHub.
      echo "    ne git checkout'as - prijungiam prie $repo_url"
      remote "set -e
        cd $dest
        git init -q
        git remote add origin $repo_url
        git fetch -q origin main
        git reset -q --hard origin/main"
    else
      echo "    naujas serveris - klonuojam $repo_url"
      remote "git clone -q $repo_url $dest"
      warn "$remote_dir: .env serveryje dar nėra - nukopijuok jį prieš kitą deploy'ą"
    fi
  else
    remote_node "$(sync_from_github "$dest" "$remote_dir")" 2>&1 | grep -iE 'stash|backup|failai' || true
  fi

  remote_node "set -e
    cd $dest
    npm ci --no-audit --no-fund --prefer-offline --silent
    npm run build" 2>&1 | grep -iE 'error|failed|warn' | tail -5 || true

  # `startOrReload`, ne `reload`: pirmą kartą procesas dar neregistruotas.
  remote_node "cd $dest && pm2 startOrReload ecosystem.config.cjs --update-env" >/dev/null
  echo "    pm2 reloaded $pm2_name"
done

if ! (( DRY_RUN )) && [[ -n "${MCP_PRESENT[*]+x}" ]]; then
  remote_node "pm2 save" >/dev/null
fi
fi

# ------------------------------------------------------- 6. deploy docs

if want docs; then
bold "Deploying docs.loyalty.lt"

if (( DRY_RUN )); then
  warn "would send the manual's PDFs, pull, drop the cached spec, npm ci, build and reload pm2"
else
  # The manual's PDFs (npm run pdf) are not in git: sent before the build, which links them.
  if compgen -G "$DOCS_LOCAL/public/pdf/*.pdf" >/dev/null; then
    rsync -rtz -e "ssh -i $SSH_KEY -p $SSH_PORT -o BatchMode=yes" "$DOCS_LOCAL/public/pdf/" "$SSH_HOST:$REMOTE_ROOT/docs.loyalty.lt/public/pdf/"
    echo "    PDFs sent: $(ls "$DOCS_LOCAL"/public/pdf/*.pdf | wc -l | tr -d ' ')"
  else
    warn "    no PDFs in public/pdf (npm run pdf): the manual's download links stay as they were"
  fi
  remote_node "set -e
    cd $REMOTE_ROOT/docs.loyalty.lt
    # openapi/loyalty.json is tracked but the build regenerates it in place, so the
    # working tree is always dirty here. Discard the local copy; the build writes it
    # again two lines down — kitaip jis be reikalo atsidurtų stash'e.
    git checkout -- openapi/loyalty.json 2>/dev/null || true
$(sync_from_github "$REMOTE_ROOT/docs.loyalty.lt" "docs.loyalty.lt")
    npm ci --no-audit --no-fund --prefer-offline --silent
    rm -f openapi/full.json
    npm run build" 2>&1 | grep -E 'fetching|scoped|Compiled|Generating static|error|stash|backup|GitHub' | tail -8

  remote_node "cd $REMOTE_ROOT/docs.loyalty.lt && pm2 reload ecosystem.config.cjs --update-env && pm2 save" >/dev/null
  echo "    pm2 reloaded"
fi
fi

# ------------------------------------------- 7. verify the docs and frontends

if want docs; then
bold "Verifying the published docs"

if (( DRY_RUN )); then
  warn "would check that the key pages render"
else
  sleep 3
  node - <<'NODE' || die "the docs are not serving correctly"
const MUST_EXIST = [
  '/docs',
  '/docs/api-reference/overview',
  '/docs/api-reference/authentication',
  '/docs/api-reference/plan-limits',
  '/docs/api-reference/realtime',
  '/docs/transactions/postShopTransactionsCreate',
  '/docs/realtime/shopRealtimeConfig',
  '/docs/external-sms-api/sendSmsExternal',
  '/docs/mcp-server',
  '/docs/partner-ai-agent',
  // The manual: Lithuanian at the plain address, English under /en.
  '/',
  '/en',
  '/partners',
  '/en/partners/shops',
  '/staff/customer',
  '/en/staff/customer',
];

let bad = 0;
for (const p of MUST_EXIST) {
  const r = await fetch('https://docs.loyalty.lt' + p, { redirect: 'manual' });
  if (r.status !== 200) { console.error(`    ${r.status} ${p}`); bad++; }
}

// Tills up to 1.6.15 open the old Lithuanian address.
const old = await fetch('https://docs.loyalty.lt/kasa/klientas', { redirect: 'manual' });
if (old.status !== 308 || !old.headers.get('location')?.endsWith('/staff/customer')) {
  console.error(`    /kasa/klientas → ${old.status} ${old.headers.get('location')}, not 308 /staff/customer`);
  bad++;
}

// Tills up to 1.6.18 open /till (renamed to /staff on 2026-11-28).
const tillOld = await fetch('https://docs.loyalty.lt/till/customer', { redirect: 'manual' });
if (tillOld.status !== 308 || !tillOld.headers.get('location')?.endsWith('/staff/customer')) {
  console.error(`    /till/customer → ${tillOld.status} ${tillOld.headers.get('location')}, not 308 /staff/customer`);
  bad++;
}

const llms = await (await fetch('https://docs.loyalty.lt/llms.txt')).text();
if (/logout|game-sessions|points\/summary/.test(llms)) {
  console.error('    llms.txt still lists removed endpoints — the build used a stale spec');
  bad++;
}

// Staging and production run the same commit, or the docs' "test here first" is a lie.
// The push step waits for the auto-version commit, so the versions must match exactly.
const [prodHealth, stagingHealth] = await Promise.all([
  fetch('https://api.loyalty.lt/lt/shop/system/health').then((r) => r.json()),
  fetch('https://staging-api.loyalty.lt/lt/shop/system/health').then((r) => r.json()),
]);
if (stagingHealth.version !== prodHealth.version) {
  console.error(`    versions differ: staging ${stagingHealth.version}, production ${prodHealth.version}`);
  bad++;
}

if (bad) process.exit(1);
console.log(`    ok — ${MUST_EXIST.length} pages serving, llms.txt clean`);
NODE
fi
fi

if want_any_frontend && ! (( DRY_RUN )); then

  # Frontendai: užtenka, kad atsakytų 2xx/3xx — 502 reikštų, kad build'as
  # nulūžo arba pm2 procesas nepakilo po reload'o.
  for entry in "${FRONTENDS[@]}"; do
    IFS='|' read -r _local _remote pm2_name url target <<< "$entry"
    want "$target" || continue
    code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 20 "$url" || echo 000)

    if [[ "$code" =~ ^(2|3) ]]; then
      echo "    ok — $url ($code)"
    else
      die "$url returned $code — check 'pm2 logs $pm2_name'"
    fi
  done
fi

# MCP serveriai atsako tik per /health - / ten nėra, o /mcp be JSON-RPC
# užklausos grąžina 405. 000 reiškia, kad domenas dar nenukreiptas.
if { want mcp || want mail; } && ! (( DRY_RUN )); then
  for entry in ${MCP_PRESENT[@]+"${MCP_PRESENT[@]}"}; do
    IFS='|' read -r _local _remote pm2_name _repo health <<< "$entry"
    code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 20 "$health" || echo 000)

    if [[ "$code" == "200" ]]; then
      echo "    ok — $health"
    elif [[ "$code" == "000" ]]; then
      warn "$health neatsako - patikrink DNS ir nginx proxy į pm2 procesą '$pm2_name'"
    else
      die "$health returned $code — check 'pm2 logs $pm2_name'"
    fi
  done
fi

bold "Done"
DEPLOYED=()
for target in "${TARGETS_ALL[@]}"; do
  want "$target" && DEPLOYED+=("$target")
done
echo "    sudeployinta: ${DEPLOYED[*]-nieko}"
if want docs; then echo "    https://docs.loyalty.lt/docs"; fi
