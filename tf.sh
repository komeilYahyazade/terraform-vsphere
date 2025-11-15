#!/usr/bin/env bash

set -euo pipefail

GLOBAL_DIR=""
ENV_NAME=""
TF_ADDRESS_BASE=""
TF_USERNAME=""
TF_PASSWORD=""
PLUGIN_DIR=""
ACTION=""
PASS_THROUGH_ARGS=()
ROOT_DIR=""
ENV_DIR=""
COMMON_DIR=""
PLAN_FILE=""

log()  { printf '==> %s\n' "$*"; }
info() { printf '  • %s\n' "$*"; }
warn() { printf 'WARNING: %s\n' "$*" >&2; }
die()  { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

print_usage() {
  cat <<'EOF'
Usage:
  tf.sh --env <ENV> --address-base <BASE_URL> --username <USER> --password <TOKEN>
       [--global-dir <DIR>] [--plugin-dir <DIR>]
       <init|plan|apply|destroy> [-- <extra terraform args>]

Required:
  --env <ENV>               Environment name (e.g., dev, stage, prod)
  --address-base <URL>      GitLab TF state base URL (e.g., https://git.example.com/api/v4/projects/108/terraform/state)
  --username <USER>         Any non-empty string (GitLab ignores username; token is validated)
  --password <TOKEN>        Project/Personal Access Token with 'api' scope

Optional:
  --global-dir <DIR>         Root Terraform directory (default: global)
  --plugin-dir <DIR>        Terraform plugin dir (optional)

Commands:
  init      Run 'terraform init' with GitLab HTTP backend (state name = ENV)
  plan      Run 'terraform plan' using auto-discovered var-files
  apply     Run 'terraform apply' using auto-discovered var-files (no plan file required)
  destroy   Run 'terraform destroy' using auto-discovered var-files

Pass-through:
  Any args after "--" are forwarded to terraform commands, e.g.:
    tf.sh --env dev ... plan -- -lock-timeout=5m
    tf.sh --env dev ... apply -- -auto-approve
EOF
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --env)           ENV_NAME="${2:-}"; shift 2 ;;
      --address-base)  TF_ADDRESS_BASE="${2:-}"; shift 2 ;;
      --username)      TF_USERNAME="${2:-}"; shift 2 ;;
      --password)      TF_PASSWORD="${2:-}"; shift 2 ;;
      --global-dir)     GLOBAL_DIR="${2:-}"; shift 2 ;;
      --plugin-dir)    PLUGIN_DIR="${2:-}"; shift 2 ;;
      init|plan|apply|destroy)
        ACTION="$1"; shift 1 ;;
      --)
        shift
        PASS_THROUGH_ARGS=("$@")
        break ;;
      -h|--help)
        print_usage; exit 0 ;;
      *)
        die "Unknown arg: $1 (see --help)";;
    esac
  done
}

setup_paths() {
  ROOT_DIR="$(pwd)"
  GLOBAL_DIR="${ROOT_DIR}/global"
  ENV_DIR="${ROOT_DIR}/environments/${ENV_NAME}"
  COMMON_DIR="${ROOT_DIR}/environments/common"
  PLAN_FILE="${GLOBAL_DIR}/.terraform/tfplan-${ENV_NAME}.bin"
}

validate_inputs() {
  [[ -n "$ENV_NAME" ]]        || die "Missing --env"
  [[ -n "$TF_ADDRESS_BASE" ]] || die "Missing --address-base"
  [[ -n "$TF_USERNAME" ]]     || die "Missing --username"
  [[ -n "$TF_PASSWORD" ]]     || die "Missing --password"
  [[ -n "$ACTION" ]]          || die "Missing command (init|plan|apply|destroy)"

  command -v terraform >/dev/null 2>&1 || die "terraform CLI not found in PATH"
  [[ -d "$GLOBAL_DIR" ]]  || die "global dir not found: $GLOBAL_DIR"
  [[ -d "$ENV_DIR"   ]]  || die "Environment dir not found: $ENV_DIR"

  if [[ -n "$PLUGIN_DIR" && ! -d "$PLUGIN_DIR" ]]; then
    die "Plugin dir not found: $PLUGIN_DIR"
  fi
}

build_var_args() {
  local files=()
  if ls "${COMMON_DIR}"/*.tfvars >/dev/null 2>&1; then
    files+=($(find "${COMMON_DIR}" -maxdepth 1 -type f -name '*.tfvars' | sort))

  fi

  if ls "${ENV_DIR}"/*.tfvars >/dev/null 2>&1; then
    files+=($(find "${ENV_DIR}" -maxdepth 1 -type f -name '*.tfvars' | sort))

  fi

  VAR_ARGS=()
  if ((${#files[@]})); then
    for f in "${files[@]}"; do
      VAR_ARGS+=("-var-file=${f}")
    done
  else
    warn "No *.tfvars found in '${COMMON_DIR}' or '${ENV_DIR}'. Proceeding without -var-file."
  fi

  info "Var files:"
  for f in "${files[@]:-}"; do info "  - ${f}"; done
}

backend_urls() {
  BACKEND_ADDRESS="${TF_ADDRESS_BASE%/}/${ENV_NAME}"
  BACKEND_LOCK="${BACKEND_ADDRESS}/lock"
  BACKEND_UNLOCK="${BACKEND_ADDRESS}/lock" # DELETE method for unlock
}

tf_init() {
  backend_urls
  log "terraform init (env=${ENV_NAME})"
  local plugin_arg=()
  [[ -n "$PLUGIN_DIR" ]] && plugin_arg=("-plugin-dir=${PLUGIN_DIR}")

  ( cd "$GLOBAL_DIR" && \
    terraform init -reconfigure \
      "${plugin_arg[@]}" \
      -backend-config="address=${BACKEND_ADDRESS}" \
      -backend-config="lock_address=${BACKEND_LOCK}" \
      -backend-config="unlock_address=${BACKEND_UNLOCK}" \
      -backend-config="username=${TF_USERNAME}" \
      -backend-config="password=${TF_PASSWORD}" \
      -backend-config="lock_method=POST" \
      -backend-config="unlock_method=DELETE" \
      -backend-config="retry_wait_min=10"
  )
}

tf_plan() {
  build_var_args
  log "terraform plan"
  ( cd "$GLOBAL_DIR" && \
    terraform plan \
      -input=false \
      -out="${PLAN_FILE}" \
      -no-color \
      "${VAR_ARGS[@]}" \
      "${PASS_THROUGH_ARGS[@]}"
  )
}

tf_apply() {
  build_var_args
  log "terraform apply"
  ( cd "$GLOBAL_DIR" && \
    terraform apply \
      -input=false \
      -no-color \
      "${VAR_ARGS[@]}" \
      "${PASS_THROUGH_ARGS[@]}" \
      "${PLAN_FILE}"
  )
}

tf_destroy() {
  build_var_args
  log "terraform destroy"
  ( cd "$GLOBAL_DIR" && \
    terraform destroy \
      -input=false \
      -no-color \
      "${VAR_ARGS[@]}" \
      "${PASS_THROUGH_ARGS[@]}"
  )
}

main() {
  parse_args "$@"
  setup_paths
  validate_inputs

  log "global dir    : $GLOBAL_DIR"
  log "Environment  : $ENV_NAME"
  log "Backend base : $TF_ADDRESS_BASE"

  case "$ACTION" in
    init)    tf_init ;;
    plan)    tf_plan ;;
    apply)   tf_apply ;;
    destroy) tf_destroy ;;
    *)       die "Unknown action: $ACTION" ;;
  esac

  log "Done."
}

main "$@"
