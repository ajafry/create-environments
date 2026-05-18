#!/usr/bin/env bash
# =============================================================================
# review-expiring-sandboxes.sh
#
# Usage:
#   bash scripts/review-expiring-sandboxes.sh [daysThreshold] [outputFormat]
#
# Arguments:
#   daysThreshold   Number of days before expiration to flag (default: 10)
#   outputFormat    'markdown' or 'json' (default: markdown)
#
# What it does:
#   1. Lists all resource groups in the current Azure subscription.
#   2. Filters to those tagged with environmentType=sandbox.
#   3. Reads the expiresOn tag and computes days remaining.
#   4. Reports groups expiring within the threshold.
#   5. Writes expiration-report.md and/or expiration-report.json.
#
# Prerequisites:
#   - Azure CLI (az) logged in
#   - jq installed
# =============================================================================

set -euo pipefail

# ─── Colours ────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info()  { echo -e "${GREEN}[INFO]${NC}  $*"; }
log_warn()  { echo -e "${YELLOW}[WARN]${NC}  $*"; }
log_error() { echo -e "${RED}[ERROR]${NC} $*" >&2; }
log_head()  { echo -e "${BLUE}[====]${NC}  $*"; }

# ─── Inputs ──────────────────────────────────────────────────────────────────
DAYS_THRESHOLD="${1:-10}"
OUTPUT_FORMAT="${2:-markdown}"

# ─── Validate inputs ─────────────────────────────────────────────────────────
if ! [[ "${DAYS_THRESHOLD}" =~ ^[0-9]+$ ]]; then
  log_error "daysThreshold must be a non-negative integer. Got: '${DAYS_THRESHOLD}'"
  exit 1
fi

if [[ "${OUTPUT_FORMAT}" != "markdown" && "${OUTPUT_FORMAT}" != "json" ]]; then
  log_error "outputFormat must be 'markdown' or 'json'. Got: '${OUTPUT_FORMAT}'"
  exit 1
fi

# ─── Verify dependencies ─────────────────────────────────────────────────────
for tool in az jq date; do
  if ! command -v "${tool}" &>/dev/null; then
    log_error "Required tool '${tool}' is not installed or not on PATH."
    exit 1
  fi
done

# ─── Current UTC time ────────────────────────────────────────────────────────
NOW_EPOCH=$(date -u +%s)
TODAY_STR=$(date -u +"%Y-%m-%d")

log_head "Sandbox Expiration Review"
log_info "Run date (UTC):   ${TODAY_STR}"
log_info "Alert threshold:  ${DAYS_THRESHOLD} days"
log_info ""

# ─── Fetch all resource groups tagged as sandbox ─────────────────────────────
log_info "Fetching sandbox resource groups..."

RG_JSON=$(az group list --query "[?tags.environmentType=='sandbox']" --output json 2>/dev/null)

RG_COUNT=$(echo "${RG_JSON}" | jq 'length')
log_info "Found ${RG_COUNT} resource group(s) tagged as sandbox."

if (( RG_COUNT == 0 )); then
  log_warn "No sandbox resource groups found. Nothing to report."
  echo "# Sandbox Expiration Report – ${TODAY_STR}" > expiration-report.md
  echo "" >> expiration-report.md
  echo "No sandbox resource groups found." >> expiration-report.md
  exit 0
fi

# ─── Process each resource group ─────────────────────────────────────────────
EXPIRING_JSON="[]"
EXPIRED_JSON="[]"

EXPIRING_COUNT=0
EXPIRED_COUNT=0

while IFS= read -r rg; do
  RG_NAME=$(echo "${rg}"     | jq -r '.name')
  EXPIRES_ON=$(echo "${rg}"  | jq -r '.tags.expiresOn // empty')
  OWNER=$(echo "${rg}"       | jq -r '.tags.owner // "unknown"')
  COST_CENTER=$(echo "${rg}" | jq -r '.tags.costCenter // "unknown"')
  CREATED_ON=$(echo "${rg}"  | jq -r '.tags.createdOn // "unknown"')
  LOCATION=$(echo "${rg}"    | jq -r '.location')

  # ── Handle missing expiresOn tag gracefully ──────────────────────────────
  if [[ -z "${EXPIRES_ON}" ]]; then
    log_warn "  ${RG_NAME}: missing 'expiresOn' tag – skipping."
    continue
  fi

  # ── Parse expiration date ────────────────────────────────────────────────
  # Support both full ISO-8601 (2025-06-01T00:00:00Z) and date-only (2025-06-01)
  EXPIRES_DATE_ONLY=$(echo "${EXPIRES_ON}" | cut -c1-10)
  EXPIRES_EPOCH=$(date -u -d "${EXPIRES_DATE_ONLY}" +%s 2>/dev/null || echo "")

  if [[ -z "${EXPIRES_EPOCH}" ]]; then
    log_warn "  ${RG_NAME}: could not parse expiresOn='${EXPIRES_ON}' – skipping."
    continue
  fi

  SECONDS_REMAINING=$(( EXPIRES_EPOCH - NOW_EPOCH ))
  DAYS_REMAINING=$(( SECONDS_REMAINING / 86400 ))

  # ── Classify ─────────────────────────────────────────────────────────────
  if (( DAYS_REMAINING < 0 )); then
    STATUS="EXPIRED"
    (( EXPIRED_COUNT++ )) || true
    EXPIRED_JSON=$(echo "${EXPIRED_JSON}" | jq \
      --arg name       "${RG_NAME}" \
      --arg owner      "${OWNER}" \
      --arg costCenter "${COST_CENTER}" \
      --arg createdOn  "${CREATED_ON}" \
      --arg expiresOn  "${EXPIRES_ON}" \
      --argjson days   "${DAYS_REMAINING}" \
      --arg location   "${LOCATION}" \
      '. += [{"name": $name, "status": "EXPIRED", "daysRemaining": $days, "owner": $owner, "costCenter": $costCenter, "createdOn": $createdOn, "expiresOn": $expiresOn, "location": $location}]')
    log_warn "  ${RG_NAME}: EXPIRED ${DAYS_REMAINING#-} day(s) ago (${EXPIRES_ON})"

  elif (( DAYS_REMAINING <= DAYS_THRESHOLD )); then
    STATUS="EXPIRING_SOON"
    (( EXPIRING_COUNT++ )) || true
    EXPIRING_JSON=$(echo "${EXPIRING_JSON}" | jq \
      --arg name       "${RG_NAME}" \
      --arg owner      "${OWNER}" \
      --arg costCenter "${COST_CENTER}" \
      --arg createdOn  "${CREATED_ON}" \
      --arg expiresOn  "${EXPIRES_ON}" \
      --argjson days   "${DAYS_REMAINING}" \
      --arg location   "${LOCATION}" \
      '. += [{"name": $name, "status": "EXPIRING_SOON", "daysRemaining": $days, "owner": $owner, "costCenter": $costCenter, "createdOn": $createdOn, "expiresOn": $expiresOn, "location": $location}]')
    log_warn "  ${RG_NAME}: expires in ${DAYS_REMAINING} day(s) (${EXPIRES_ON})"

  else
    log_info "  ${RG_NAME}: OK – expires in ${DAYS_REMAINING} day(s) (${EXPIRES_ON})"
  fi

done < <(echo "${RG_JSON}" | jq -c '.[]')

# ─── Build combined report ────────────────────────────────────────────────────
COMBINED_JSON=$(jq -n \
  --arg runDate      "${TODAY_STR}" \
  --argjson threshold "${DAYS_THRESHOLD}" \
  --argjson expiring  "${EXPIRING_JSON}" \
  --argjson expired   "${EXPIRED_JSON}" \
  '{
    runDate:        $runDate,
    threshold:      $threshold,
    expiringSoon:   $expiring,
    expired:        $expired
  }')

# ─── Write JSON report ───────────────────────────────────────────────────────
echo "${COMBINED_JSON}" | jq '.' > expiration-report.json
log_info "JSON report written to expiration-report.json"

# ─── Write Markdown report ────────────────────────────────────────────────────
{
  echo "# Sandbox Expiration Report – ${TODAY_STR}"
  echo ""
  echo "> **Alert threshold:** ${DAYS_THRESHOLD} days  "
  echo "> **Run date (UTC):** ${TODAY_STR}"
  echo ""

  if (( EXPIRED_COUNT > 0 )); then
    echo "## ❌ Expired Sandboxes (${EXPIRED_COUNT})"
    echo ""
    echo "| Resource Group | Owner | Cost Centre | Expired On | Location |"
    echo "|---|---|---|---|---|"
    echo "${EXPIRED_JSON}" | jq -r '.[] | "| \(.name) | \(.owner) | \(.costCenter) | \(.expiresOn) | \(.location) |"'
    echo ""
  fi

  if (( EXPIRING_COUNT > 0 )); then
    echo "## ⚠️ Expiring Soon (within ${DAYS_THRESHOLD} days) – ${EXPIRING_COUNT} sandbox(es)"
    echo ""
    echo "| Resource Group | Days Remaining | Owner | Cost Centre | Expires On | Location |"
    echo "|---|---|---|---|---|---|"
    echo "${EXPIRING_JSON}" | jq -r '.[] | "| \(.name) | \(.daysRemaining) | \(.owner) | \(.costCenter) | \(.expiresOn) | \(.location) |"'
    echo ""
  fi

  if (( EXPIRED_COUNT == 0 && EXPIRING_COUNT == 0 )); then
    echo "## ✅ All sandboxes are healthy"
    echo ""
    echo "No sandboxes are expired or expiring within the next ${DAYS_THRESHOLD} days."
    echo ""
  fi

  echo "---"
  echo "_Report generated by GitHub Actions – contoso-sandbox-demo_"
} > expiration-report.md

log_info "Markdown report written to expiration-report.md"

# ─── Final summary ────────────────────────────────────────────────────────────
log_head "Review complete."
log_info "  Expired:        ${EXPIRED_COUNT}"
log_info "  Expiring soon:  ${EXPIRING_COUNT}"

# Export counts for GitHub Actions outputs if running in that context
if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
  echo "expiring_count=${EXPIRING_COUNT}" >> "${GITHUB_OUTPUT}"
  echo "expired_count=${EXPIRED_COUNT}"   >> "${GITHUB_OUTPUT}"
fi

# Exit non-zero if there are expired or expiring sandboxes so the workflow
# can be configured to fail/notify on these cases. Comment out if you
# prefer the workflow to always succeed and rely on the report only.
if (( EXPIRED_COUNT > 0 || EXPIRING_COUNT > 0 )); then
  exit 2
fi

exit 0
