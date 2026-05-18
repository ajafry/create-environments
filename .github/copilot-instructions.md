# Copilot Instructions – Azure Sandbox Provisioning Demo

## Overview
This repository implements a self-service Azure sandbox provisioning system using:
- Bicep (Infrastructure as Code)
- GitHub Actions (automation and orchestration)
- REST-triggered workflows (repository_dispatch)

The system allows an external portal (e.g., Backstage) to provision short-lived sandbox environments in Azure.

---

## Architecture Principles

### Deployment Scopes
- Use **subscription-scope deployments** for:
  - Resource group creation
  - RBAC assignments

- Use **resource group-scope deployments** for:
  - Infrastructure provisioning (VNET, storage, etc.)

---

## Bicep Guidelines

### General
- Always prefer **Bicep over ARM JSON**
- Keep modules simple and reusable
- Favor readability over clever constructs

### Resource Group Creation
- Must use:
  targetScope = 'subscription'

- Resource groups must:
  - Follow naming convention: `rg-<environmentName>`
  - Include required tags for lifecycle management

### Tagging Strategy (MANDATORY)
Every sandbox resource group must include:

- owner
- principalId
- costCenter
- createdOn
- expiresOn
- validityDays
- environmentType = sandbox
- managedBy = github-actions
- demoPurpose = contoso-sandbox-demo

Tags are the **source of truth for lifecycle automation**

---

## RBAC Rules

- NEVER attempt to resolve usernames (UPN/email) inside Bicep
- ALWAYS use:
  - `principalId` (Azure AD Object ID)

- Standard role:
  - Owner role
  - Role Definition ID:
    8e3af657-a8ff-443c-a75c-2fe8c4bcb635

- Role assignments must:
  - Be scoped to the resource group
  - Use deterministic GUID naming via `guid()`

---

## Infrastructure Deployment

- Infrastructure must be deployed **after RG creation**
- Use a separate Bicep file for demo resources

### Demo Resources Should Include
- Virtual Network
- Subnet
- Storage Account
- Blob Container

### Design Goals
- Simple and easy to understand
- Parameterized for reuse
- Based on environmentName

---

## GitHub Actions Guidelines

### Authentication
- Use **OIDC with azure/login**
- NEVER use stored secrets if avoidable

### Workflow Types

#### 1. Provisioning Workflow
- Trigger:
  - repository_dispatch (primary)
  - workflow_dispatch (optional)

- Responsibilities:
  - Validate inputs
  - Compute createdOn and expirationDate
  - Run:
    - `az deployment sub create`
    - `az deployment group create`

#### 2. Expiration Review Workflow
- Trigger:
  - Scheduled (daily)
  - Manual (workflow_dispatch)

- Responsibilities:
  - Query resource groups
  - Filter:
    - environmentType = sandbox
    - managedBy = github-actions
  - Identify environments expiring within threshold (default 10 days)
  - Output results clearly

---

## Date Handling

- DO NOT compute dates inside Bicep
- Dates must be:
  - Calculated in GitHub Actions or scripts
  - Passed as parameters

Standard format:
- ISO-like string (UTC)

---

## Naming Conventions

- Resource Group:
  rg-<environmentName>

- Storage Account:
  Lowercase, globally unique, derived from environmentName

- VNET:
  vnet-<environmentName>

---

## Scripting Guidance

- Prefer **bash scripts**
- Use:
  - Azure CLI
  - jq (for JSON parsing)

Scripts should:
- Validate inputs
- Be idempotent where possible
- Log clearly

---

## REST Integration

- Use `repository_dispatch` for external triggers
- Input parameters should always include:
  - environmentName
  - principalId
  - validityDays
  - costCenter
  - ownerEmail
  - location

---

## Cost & Lifecycle Management

- Budgets may be applied separately (not enforced here)
- Lifecycle is controlled via:
  - Tags
  - Scheduled workflows

Future extensibility:
- Notifications (email/Teams)
- Automated deletion of expired environments

---

## Anti-Patterns to Avoid

- ❌ Hardcoding secrets
- ❌ Using usernames instead of principalId
- ❌ Mixing RG creation and infra deployment in same scope incorrectly
- ❌ Embedding business logic inside Bicep
- ❌ Skipping tags (breaks lifecycle automation)

---

## Goal of This Repository

Provide a **clear, demo-ready reference implementation** for:
- Self-service environment provisioning
- Governance via tagging
- Lifecycle visibility via automation

Keep code:
- Simple
- Transparent
- Easily demoable to customers