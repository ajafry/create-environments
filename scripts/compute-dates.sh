#!/usr/bin/env bash
# =============================================================================
# compute-dates.sh
#
# Usage:
#   bash scripts/compute-dates.sh validate <environmentName> <principalId> \
#         <ownerEmail> <costCenter> <validityDays> <location>
#
# Called by the GitHub Actions provisioning workflow to:
#   1. Validate that all required inputs are present and well-formed.
#
# Dates themselves are computed directly in the workflow step so the
# outputs can be captured cleanly via $GITHUB_OUTPUT.
# =============================================================================

set -euo pipefail

# ─── Colours for readable log output ────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Colour

log_info()    { echo -e "${GREEN}[INFO]${NC}  $*"; }
log_warn()    { echo -e "${YELLOW}[WARN]${NC}  $*"; }
log_error()   { echo -e "${RED}[ERROR]${NC} $*" >&2; }

# ─── Helper: assert a variable is non-empty ──────────────────────────────────
require_var() {
  local name="$1"
  local value="$2"
  if [[ -z "${value}" ]]; then
    log_error "Required parameter '${name}' is missing or empty."
    return 1
  fi
}

# ─── Command: validate ───────────────────────────────────────────────────────
cmd_validate() {
  local environment_name="${1:-}"
  local principal_id="${2:-}"
  local owner_email="${3:-}"
  local cost_center="${4:-}"
  local validity_days="${5:-}"
  local location="${6:-}"

  local errors=0

  log_info "Validating inputs..."

  require_var "environmentName" "${environment_name}" || (( errors++ )) || true
  require_var "principalId"     "${principal_id}"     || (( errors++ )) || true
  require_var "ownerEmail"      "${owner_email}"       || (( errors++ )) || true
  require_var "costCenter"      "${cost_center}"       || (( errors++ )) || true
  require_var "validityDays"    "${validity_days}"     || (( errors++ )) || true
  require_var "location"        "${location}"          || (( errors++ )) || true

  # Validate environmentName: lowercase alphanumeric + hyphens only
  if [[ -n "${environment_name}" ]] && ! [[ "${environment_name}" =~ ^[a-z0-9][a-z0-9-]{0,61}[a-z0-9]$|^[a-z0-9]$ ]]; then
    log_error "environmentName '${environment_name}' must be lowercase alphanumeric with optional hyphens (no leading/trailing hyphens)."
    (( errors++ )) || true
  fi

  # Validate principalId: must be a valid GUID
  if [[ -n "${principal_id}" ]] && ! [[ "${principal_id}" =~ ^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$ ]]; then
    log_error "principalId '${principal_id}' does not look like a valid Azure AD Object ID (GUID)."
    (( errors++ )) || true
  fi

  # Validate ownerEmail: basic format check
  if [[ -n "${owner_email}" ]] && ! [[ "${owner_email}" =~ ^[^@]+@[^@]+\.[^@]+$ ]]; then
    log_error "ownerEmail '${owner_email}' does not look like a valid email address."
    (( errors++ )) || true
  fi

  # Validate validityDays: must be a positive integer
  if [[ -n "${validity_days}" ]] && ! [[ "${validity_days}" =~ ^[1-9][0-9]*$ ]]; then
    log_error "validityDays '${validity_days}' must be a positive integer (e.g. 30)."
    (( errors++ )) || true
  fi

  if (( errors > 0 )); then
    log_error "Validation failed with ${errors} error(s). Aborting."
    exit 1
  fi

  log_info "All inputs validated successfully."
  log_info "  environmentName : ${environment_name}"
  log_info "  principalId     : ${principal_id}"
  log_info "  ownerEmail      : ${owner_email}"
  log_info "  costCenter      : ${cost_center}"
  log_info "  validityDays    : ${validity_days}"
  log_info "  location        : ${location}"
}

# ─── Entry point ─────────────────────────────────────────────────────────────
COMMAND="${1:-}"

case "${COMMAND}" in
  validate)
    shift
    cmd_validate "$@"
    ;;
  *)
    echo "Usage: $0 validate <environmentName> <principalId> <ownerEmail> <costCenter> <validityDays> <location>"
    exit 1
    ;;
esac
