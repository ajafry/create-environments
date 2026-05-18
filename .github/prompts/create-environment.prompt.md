---
description: "Create a new Azure sandbox environment"
name: "Create Environment"
---

You are building a proof-of-concept for a self-service Azure sandbox provisioning system using Bicep and GitHub Actions.

The goal is to allow an external system (such as Backstage or another REST client like POSTMAN or curl) to trigger sandbox creation in Azure. The sandbox should be short-lived and tagged for governance and expiration management.

Generate ALL required artifacts for a working demo, including:
- Bicep templates
- GitHub Actions workflows
- Supporting scripts (bash preferred, PowerShell acceptable if needed)
- Example REST trigger payloads
- A Copilot instructions file for the repository

============================================================
ARCHITECTURE OVERVIEW
============================================================

The demo should follow this flow:

1. External system sends a REST API request to GitHub using repository_dispatch
2. GitHub Actions workflow is triggered
3. Workflow parses parameters, computes dates, and deploys Azure infrastructure using Bicep
4. First Bicep template creates the resource group and assigns RBAC
5. Second Bicep template deploys example resources into that resource group
6. A second GitHub Actions workflow runs either:
   - on a daily schedule, and/or
   - manually via workflow_dispatch
   to review sandbox resource groups and identify which are within 10 days of expiration

============================================================
REQUIREMENTS
============================================================

------------------------------------------------------------
1. BICEP TEMPLATE #1 – RESOURCE GROUP + RBAC
------------------------------------------------------------

Create a Bicep template with the following requirements:

- Must use:
  targetScope = 'subscription'

- Must create:
  - Resource Group
  - Role Assignment (RBAC)

- Parameters:
  - environmentName (string)
  - location (string)
  - principalId (string)              // Azure AD object ID, not username
  - ownerEmail (string)
  - costCenter (string)
  - createdOn (string, ISO-like date string)
  - expirationDate (string, ISO-like date string)
  - validityDays (int)

- Resource Group naming convention:
  rg-${environmentName}

- Tags to apply to the Resource Group:
  owner
  principalId
  costCenter
  createdOn
  expiresOn
  validityDays
  environmentType = sandbox
  managedBy = github-actions
  demoPurpose = contoso-sandbox-demo

- Role Assignment:
  - Assign Owner role to principalId
  - Role Definition ID:
    8e3af657-a8ff-443c-a75c-2fe8c4bcb635

- Ensure:
  - Role assignment scope is the newly created resource group
  - Role assignment name is deterministic using guid()

------------------------------------------------------------
2. BICEP TEMPLATE #2 – DEMO INFRASTRUCTURE
------------------------------------------------------------

Create a second Bicep template that deploys resources into the sandbox resource group.

This template should deploy:
- Virtual Network
- At least one subnet
- Storage Account
- Blob Service
- Blob Container

Requirements:
- Must be resource-group scoped
- Must accept parameters such as:
  - location
  - environmentName
  - storageAccountName
  - containerName
  - vnetName
  - addressPrefix
  - subnetName
  - subnetPrefix
- Apply the same core tags where appropriate
- Keep the design intentionally simple and demo-friendly
- Use clean naming conventions based on environmentName
- Ensure the template is easy to extend later

------------------------------------------------------------
3. GITHUB ACTIONS WORKFLOW #1 – PROVISION SANDBOX
------------------------------------------------------------

Create a workflow file:

.github/workflows/provision-sandbox.yml

Workflow must:
- Trigger via repository_dispatch
- Optionally also support workflow_dispatch for manual testing

Expected payload inputs:
- environmentName
- principalId
- ownerEmail
- costCenter
- validityDays
- location

Workflow steps:
1. Checkout code
2. Login to Azure using OIDC (azure/login)
3. Validate required inputs
4. Compute:
   - createdOn = current UTC date
   - expirationDate = current UTC date + validityDays
5. Create a safe storage account name based on environmentName if needed
6. Run subscription-scope deployment for Bicep template #1
7. Run resource-group deployment for Bicep template #2
8. Output useful deployment information

Required command patterns:
- az deployment sub create
- az deployment group create

Important:
- Do NOT resolve usernames inside Bicep
- Always use principalId
- Do NOT hardcode secrets
- Use GitHub OIDC authentication
- Use clean logging and error handling

------------------------------------------------------------
4. GITHUB ACTIONS WORKFLOW #2 – REVIEW EXPIRING ENVIRONMENTS
------------------------------------------------------------

Create a second workflow file:

.github/workflows/review-expiring-sandboxes.yml

This workflow should:
- Run on a daily schedule
- Also support manual execution via workflow_dispatch

Purpose:
- Review all resource groups in the target subscription (or filtered scope)
- Identify resource groups tagged with:
  environmentType = sandbox
- Parse the expiresOn tag
- Identify resource groups that are within 10 days of expiration
- Output a clear report in the workflow logs

Bonus:
- Produce a JSON or markdown summary artifact of matching resource groups

Optional bonus:
- Include commented placeholder logic for future notification or deletion automation

Implementation guidance:
- Use Azure CLI and/or jq/bash
- Filter only sandbox resource groups
- Handle missing tags gracefully
- Make “days before expiration” configurable as a workflow input with default 10

------------------------------------------------------------
5. SUPPORTING SCRIPTS
------------------------------------------------------------

Provide supporting scripts as needed, preferably bash:

Suggested scripts:
- scripts/compute-dates.sh
- scripts/review-expiring-sandboxes.sh

Capabilities:
- Validate inputs
- Compute expiration dates
- Parse RG tags
- Detect nearing expiration
- Exit cleanly with readable logging

------------------------------------------------------------
6. REST API TRIGGER EXAMPLE
------------------------------------------------------------

Provide a sample REST API call using curl for repository_dispatch:

POST https://api.github.com/repos/{org}/{repo}/dispatches

Use payload like:

{
  "event_type": "create_sandbox",
  "client_payload": {
    "environmentName": "contosodemo1",
    "principalId": "00000000-0000-0000-0000-000000000000",
    "ownerEmail": "user@contoso.com",
    "costCenter": "CC123",
    "validityDays": 30,
    "location": "eastus"
  }
}

Also provide an example for manually testing the expiration review workflow if useful.

------------------------------------------------------------
7. REPOSITORY STRUCTURE
------------------------------------------------------------

Recommend and generate a clean repo structure, such as:

/infra
  /subscription
    create-sandbox-rg.bicep
  /resourcegroup
    deploy-demo-infra.bicep
/scripts
  compute-dates.sh
  review-expiring-sandboxes.sh
/.github
  /workflows
    provision-sandbox.yml
    review-expiring-sandboxes.yml
/.github
  copilot-instructions.md
README.md

------------------------------------------------------------
8. README
------------------------------------------------------------

Generate a concise README that explains:
- What the demo does
- Required inputs
- How provisioning works
- How expiration review works
- How to trigger the workflows
- What Azure permissions are required
- What GitHub setup is required for OIDC

------------------------------------------------------------
9. BEST PRACTICES
------------------------------------------------------------

Follow these rules:
- Production-quality code
- Clean parameterization
- Idempotent deployments where possible
- Deterministic RBAC assignment names
- Avoid unsupported assumptions
- Favor Azure CLI commands that are easy to run in GitHub Actions
- Keep the demo simple but realistic

============================================================
OUTPUT FORMAT
============================================================

Return:
1. Repository structure
2. Full Bicep template #1
3. Full Bicep template #2
4. Full GitHub Actions workflow #1
5. Full GitHub Actions workflow #2
6. Supporting scripts
7. README
8. Example REST trigger call

All code must be complete and ready to place into files.