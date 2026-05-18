# REST API Trigger Examples

This file contains example `curl` commands for triggering the GitHub Actions workflows
via the GitHub REST API (`repository_dispatch`).

---

## Prerequisites

- A GitHub Personal Access Token (PAT) or GitHub App token with `repo` scope.
- Store the token in an environment variable: `GITHUB_TOKEN`.
- Replace `{org}` and `{repo}` with your actual GitHub organisation and repository name.

```bash
export GITHUB_TOKEN="ghp_your_token_here"
export GITHUB_ORG="your-org"
export GITHUB_REPO="EnvironmentCreationPOC"
```

---

## 1. Provision a New Sandbox Environment

### Using `curl`

```bash
curl -X POST \
  -H "Accept: application/vnd.github+json" \
  -H "Authorization: Bearer ${GITHUB_TOKEN}" \
  -H "X-GitHub-Api-Version: 2022-11-28" \
  "https://api.github.com/repos/${GITHUB_ORG}/${GITHUB_REPO}/dispatches" \
  -d '{
    "event_type": "create_sandbox",
    "client_payload": {
      "environmentName": "contosodemo1",
      "principalId":     "00000000-0000-0000-0000-000000000000",
      "ownerEmail":      "user@contoso.com",
      "costCenter":      "CC123",
      "validityDays":    30,
      "location":        "eastus"
    }
  }'
```

### Expected response
- HTTP `204 No Content` = workflow triggered successfully.
- Navigate to **Actions → Provision Sandbox Environment** to monitor progress.

---

## 2. Trigger a Sandbox with a Different Validity Period

```bash
curl -X POST \
  -H "Accept: application/vnd.github+json" \
  -H "Authorization: Bearer ${GITHUB_TOKEN}" \
  -H "X-GitHub-Api-Version: 2022-11-28" \
  "https://api.github.com/repos/${GITHUB_ORG}/${GITHUB_REPO}/dispatches" \
  -d '{
    "event_type": "create_sandbox",
    "client_payload": {
      "environmentName": "devtest-sprint42",
      "principalId":     "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee",
      "ownerEmail":      "devlead@contoso.com",
      "costCenter":      "CC456",
      "validityDays":    7,
      "location":        "westeurope"
    }
  }'
```

---

## 3. Manually Trigger the Expiration Review Workflow

The expiration review runs automatically every day at 06:00 UTC.  
To trigger it manually via the API:

```bash
curl -X POST \
  -H "Accept: application/vnd.github+json" \
  -H "Authorization: Bearer ${GITHUB_TOKEN}" \
  -H "X-GitHub-Api-Version: 2022-11-28" \
  "https://api.github.com/repos/${GITHUB_ORG}/${GITHUB_REPO}/actions/workflows/review-expiring-sandboxes.yml/dispatches" \
  -d '{
    "ref": "main",
    "inputs": {
      "daysThreshold": "10",
      "outputFormat":  "markdown"
    }
  }'
```

> **Note:** `workflow_dispatch` uses a different endpoint (`/actions/workflows/{workflow}/dispatches`)
> and requires a `ref` (branch or tag name).

---

## 4. Using PowerShell (alternative)

```powershell
$token    = $env:GITHUB_TOKEN
$org      = "your-org"
$repo     = "EnvironmentCreationPOC"

$body = @{
  event_type     = "create_sandbox"
  client_payload = @{
    environmentName = "contosodemo1"
    principalId     = "00000000-0000-0000-0000-000000000000"
    ownerEmail      = "user@contoso.com"
    costCenter      = "CC123"
    validityDays    = 30
    location        = "eastus"
  }
} | ConvertTo-Json -Depth 5

Invoke-RestMethod `
  -Method POST `
  -Uri "https://api.github.com/repos/$org/$repo/dispatches" `
  -Headers @{
    "Accept"               = "application/vnd.github+json"
    "Authorization"        = "Bearer $token"
    "X-GitHub-Api-Version" = "2022-11-28"
  } `
  -Body $body `
  -ContentType "application/json"
```

---

## Client Payload Reference

| Field           | Type    | Required | Description                                      |
|-----------------|---------|----------|--------------------------------------------------|
| environmentName | string  | Yes      | Short lowercase name (e.g. `contosodemo1`)       |
| principalId     | string  | Yes      | Azure AD Object ID of the sandbox owner (GUID)  |
| ownerEmail      | string  | Yes      | Email for tagging/notification purposes          |
| costCenter      | string  | Yes      | Cost centre code for chargeback (e.g. `CC123`)  |
| validityDays    | integer | Yes      | Sandbox lifetime in days (e.g. `30`)             |
| location        | string  | Yes      | Azure region (e.g. `eastus`, `westeurope`)       |
