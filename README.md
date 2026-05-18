# Azure Sandbox Provisioning – Proof of Concept

A self-service sandbox provisioning system using **Bicep** and **GitHub Actions**.  
An external portal (e.g. Backstage) or any REST client (curl, Postman) can trigger
the creation of a short-lived Azure sandbox environment, fully tagged for governance
and lifecycle management.

---

## What this demo does

| Capability | Details |
|---|---|
| **Self-service provisioning** | REST → `repository_dispatch` → GitHub Actions → Azure |
| **Resource group** | Created at subscription scope with full governance tags |
| **RBAC** | Owner role assigned to the requester via Azure AD Object ID |
| **Demo infrastructure** | Virtual Network, Storage Account, and Blob Container |
| **Expiration tracking** | `expiresOn` tag on every resource group |
| **Daily review** | Scheduled workflow flags sandboxes nearing expiration |

---

## Repository Structure

```
/
├── infra/
│   ├── subscription/
│   │   └── create-sandbox-rg.bicep      # RG creation + RBAC (subscription scope)
│   └── resourcegroup/
│       └── deploy-demo-infra.bicep      # Demo resources (resource group scope)
├── scripts/
│   ├── compute-dates.sh                 # Input validation helper
│   └── review-expiring-sandboxes.sh     # Expiration review script
├── docs/
│   └── rest-trigger-examples.md         # curl / PowerShell trigger examples
├── .github/
│   ├── copilot-instructions.md
│   ├── prompts/
│   │   └── create-environment.prompt.md
│   └── workflows/
│       ├── provision-sandbox.yml        # Workflow #1: provision
│       └── review-expiring-sandboxes.yml# Workflow #2: review expiring
└── README.md
```

---

## Required Inputs

| Input | Description | Example |
|---|---|---|
| `environmentName` | Short lowercase name for the sandbox | `contosodemo1` |
| `principalId` | Azure AD Object ID of the sandbox owner | `00000000-…` |
| `ownerEmail` | Owner email (used as a tag) | `user@contoso.com` |
| `costCenter` | Cost centre code | `CC123` |
| `validityDays` | Number of days the sandbox should live | `30` |
| `location` | Azure region | `eastus` |

---

## How Provisioning Works

```
External system
      │
      ▼  POST /repos/{org}/{repo}/dispatches  (repository_dispatch)
GitHub Actions – provision-sandbox.yml
      │
      ├─ 1. Validate inputs
      ├─ 2. Compute createdOn + expirationDate (UTC)
      ├─ 3. Derive storage account name
      ├─ 4. az deployment sub create  →  create-sandbox-rg.bicep
      │       Creates resource group rg-<environmentName>
      │       Assigns Owner role to principalId
      └─ 5. az deployment group create  →  deploy-demo-infra.bicep
              Deploys VNet, Storage Account, Blob Container
```

The resource group is tagged with `expiresOn` and `environmentType=sandbox` which
drive lifecycle automation.

---

## How Expiration Review Works

The `review-expiring-sandboxes.yml` workflow runs **daily at 06:00 UTC** and can
also be triggered manually.

1. Lists all resource groups tagged `environmentType=sandbox`.
2. Reads the `expiresOn` tag on each group.
3. Identifies groups expiring within the configured threshold (default: **10 days**).
4. Generates a Markdown and JSON report, uploaded as a workflow artifact.
5. Prints a summary table to the workflow log.

Future extensions (commented out in the workflow):
- Send Teams / email notifications.
- Automatically delete expired environments (with approval gate).

---

## How to Trigger the Workflows

### Via REST (curl)

```bash
export GITHUB_TOKEN="ghp_your_token_here"

curl -X POST \
  -H "Accept: application/vnd.github+json" \
  -H "Authorization: Bearer ${GITHUB_TOKEN}" \
  -H "X-GitHub-Api-Version: 2022-11-28" \
  "https://api.github.com/repos/{org}/{repo}/dispatches" \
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

See [docs/rest-trigger-examples.md](docs/rest-trigger-examples.md) for more examples.

### Via GitHub UI

Navigate to **Actions → Provision Sandbox Environment → Run workflow** and fill in
the form inputs.

---

## Azure Permissions Required

| Permission | Where |
|---|---|
| `Microsoft.Resources/subscriptions/resourceGroups/write` | Subscription |
| `Microsoft.Authorization/roleAssignments/write` | Subscription |
| All resource permissions for VNet, Storage | Resource group |

The simplest approach for the demo: assign the **Contributor** and **User Access Administrator**
roles (or **Owner**) to the GitHub Actions managed identity at the subscription level.

---

## GitHub Setup – OIDC Authentication

This demo uses **OpenID Connect (OIDC)** so no long-lived Azure credentials are stored
in GitHub Secrets.

### Step 1 – Create an Azure AD App Registration (or Managed Identity)

```bash
az ad app create --display-name "github-sandbox-provisioner"
```

Or use a User-Assigned Managed Identity via the Azure portal.

### Step 2 – Add a Federated Credential

```bash
az ad app federated-credential create \
  --id <appId> \
  --parameters '{
    "name":        "github-actions",
    "issuer":      "https://token.actions.githubusercontent.com",
    "subject":     "repo:{org}/{repo}:ref:refs/heads/main",
    "audiences":   ["api://AzureADTokenExchange"]
  }'
```

For `repository_dispatch` and scheduled runs, use the subject:
```
repo:{org}/{repo}:ref:refs/heads/main
```

### Step 3 – Assign Azure roles

```bash
az role assignment create \
  --assignee <appId or principalId> \
  --role "Owner" \
  --scope "/subscriptions/<subscriptionId>"
```

### Step 4 – Add GitHub Secrets

| Secret name | Value |
|---|---|
| `AZURE_CLIENT_ID` | App Registration (or Managed Identity) client ID |
| `AZURE_TENANT_ID` | Azure AD tenant ID |
| `AZURE_SUBSCRIPTION_ID` | Target Azure subscription ID |

---

## Tags Applied to Every Sandbox Resource Group

| Tag | Value |
|---|---|
| `owner` | Owner email address |
| `principalId` | Azure AD Object ID |
| `costCenter` | Cost centre code |
| `createdOn` | ISO-8601 UTC creation timestamp |
| `expiresOn` | ISO-8601 UTC expiration timestamp |
| `validityDays` | Sandbox lifetime in days |
| `environmentType` | `sandbox` |
| `managedBy` | `github-actions` |
| `demoPurpose` | `contoso-sandbox-demo` |

---

## License

This project is provided as a proof-of-concept demo. Use freely within your organisation.
