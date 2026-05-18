targetScope = 'resourceGroup'

// ============================================================
// Parameters
// ============================================================

@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Short environment name used to derive resource names')
param environmentName string

@description('Globally unique storage account name (max 24 chars, lowercase alphanumeric)')
@maxLength(24)
param storageAccountName string

@description('Name of the blob container to create')
param containerName string = 'sandbox-data'

@description('Name of the virtual network')
param vnetName string = 'vnet-${environmentName}'

@description('Address prefix for the virtual network (CIDR)')
param addressPrefix string = '10.0.0.0/16'

@description('Name of the default subnet')
param subnetName string = 'snet-default'

@description('Address prefix for the default subnet (CIDR)')
param subnetPrefix string = '10.0.0.0/24'

// ============================================================
// Variables
// ============================================================

var commonTags = {
  environmentType: 'sandbox'
  managedBy: 'github-actions'
  demoPurpose: 'contoso-sandbox-demo'
  environmentName: environmentName
}

// ============================================================
// Virtual Network
// ============================================================

resource vnet 'Microsoft.Network/virtualNetworks@2023-09-01' = {
  name: vnetName
  location: location
  tags: commonTags
  properties: {
    addressSpace: {
      addressPrefixes: [
        addressPrefix
      ]
    }
    subnets: [
      {
        name: subnetName
        properties: {
          addressPrefix: subnetPrefix
          // Service endpoints can be added here in future iterations
          serviceEndpoints: []
          privateEndpointNetworkPolicies: 'Disabled'
          privateLinkServiceNetworkPolicies: 'Enabled'
        }
      }
    ]
  }
}

// ============================================================
// Storage Account
// ============================================================

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-04-01' = {
  name: storageAccountName
  location: location
  tags: commonTags
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS'
  }
  properties: {
    accessTier: 'Hot'
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
    allowSharedKeyAccess: true
    networkAcls: {
      bypass: 'AzureServices'
      defaultAction: 'Allow'
    }
  }
}

// ============================================================
// Blob Service
// ============================================================

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-04-01' = {
  parent: storageAccount
  name: 'default'
  properties: {
    deleteRetentionPolicy: {
      enabled: true
      days: 7
    }
  }
}

// ============================================================
// Blob Container
// ============================================================

resource blobContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-04-01' = {
  parent: blobService
  name: containerName
  properties: {
    publicAccess: 'None'
  }
}

// ============================================================
// Outputs
// ============================================================

output vnetId string = vnet.id
output vnetName string = vnet.name
output subnetId string = vnet.properties.subnets[0].id
output storageAccountId string = storageAccount.id
output storageAccountName string = storageAccount.name
output blobContainerName string = blobContainer.name
