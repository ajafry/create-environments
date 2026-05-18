targetScope = 'resourceGroup'

@description('Azure AD Object ID of the sandbox owner')
param principalId string

@description('Deterministic GUID for the role assignment')
param roleAssignmentName string

@description('Role Definition ID for the built-in Owner role')
param ownerRoleDefinitionId string

resource ownerRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: roleAssignmentName
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', ownerRoleDefinitionId)
    principalId: principalId
    principalType: 'User'
  }
}

output roleAssignmentId string = ownerRoleAssignment.id
