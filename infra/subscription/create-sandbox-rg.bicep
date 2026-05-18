targetScope = 'subscription'

// ============================================================
// Parameters
// ============================================================

@description('Short name used to derive resource names (e.g. contosodemo1)')
param environmentName string

@description('Azure region for the resource group (e.g. eastus)')
param location string

@description('Azure AD Object ID of the sandbox owner – NOT a username or UPN')
param principalId string

@description('Email address of the sandbox owner (used as a tag only)')
param ownerEmail string

@description('Cost centre code for chargeback reporting')
param costCenter string

@description('ISO-8601 UTC date the environment was created (computed in GitHub Actions)')
param createdOn string

@description('ISO-8601 UTC date the environment expires (computed in GitHub Actions)')
param expirationDate string

@description('Number of days the environment should remain active')
param validityDays int

// ============================================================
// Variables
// ============================================================

var resourceGroupName = 'rg-${environmentName}'

// Role Definition ID for the built-in "Owner" role
var ownerRoleDefinitionId = '8e3af657-a8ff-443c-a75c-2fe8c4bcb635'

// Deterministic GUID for the role assignment scoped to this RG + principal
var roleAssignmentName = guid(resourceGroupName, principalId, ownerRoleDefinitionId)

// ============================================================
// Resource Group
// ============================================================

resource sandboxRg 'Microsoft.Resources/resourceGroups@2023-07-01' = {
  name: resourceGroupName
  location: location
  tags: {
    owner: ownerEmail
    principalId: principalId
    costCenter: costCenter
    createdOn: createdOn
    expiresOn: expirationDate
    validityDays: string(validityDays)
    environmentType: 'sandbox'
    managedBy: 'github-actions'
    demoPurpose: 'contoso-sandbox-demo'
  }
}

// ============================================================
// RBAC – Owner role assignment scoped to the resource group
// ============================================================

resource ownerRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: roleAssignmentName
  scope: sandboxRg
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', ownerRoleDefinitionId)
    principalId: principalId
    principalType: 'User'
  }
}

// ============================================================
// Outputs
// ============================================================

output resourceGroupName string = sandboxRg.name
output resourceGroupId string = sandboxRg.id
output roleAssignmentId string = ownerRoleAssignment.id
