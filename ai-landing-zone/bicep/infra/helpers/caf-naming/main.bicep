import {
  cafNamingConfigurationType
  cafTaggingConfigurationType
  tagsType
} from '../../common/types.bicep'

type cafNamingDescriptorType = {
  alias: string
  prefix: string?
  abbreviation: string?
  component: string?
  workload: string?
  environment: string?
  version: string?
  locationCode: string?
  instance: string?
  suffix: string?
  separator: string?
  fallback: string
}

@description('Generates CAF-compliant resource names and tags for downstream modules.')
param baseName string

@description('Azure region used to derive CAF location codes when not explicitly provided.')
param location string

@description('Optional CAF naming configuration allowing global and per-resource overrides.')
param namingConfiguration cafNamingConfigurationType = {}

@description('Optional CAF tagging configuration allowing global and per-resource overrides.')
param taggingConfiguration cafTaggingConfigurationType = {}

@description('Baseline tags to merge with CAF tagging configuration.')
param defaultTags tagsType = {}

@description('Descriptor list describing each resource alias that requires CAF naming.')
param resourceDescriptors cafNamingDescriptorType[]

var cafLocationCodeMap = {
  australiacentral: 'auc'
  australiacentral2: 'auc2'
  australiaeast: 'aue'
  australiasoutheast: 'ause'
  brazilsouth: 'brs'
  brazilsoutheast: 'brse'
  canadacentral: 'cac'
  canadaeast: 'cae'
  centralindia: 'inc'
  centralus: 'cus'
  eastasia: 'eas'
  eastus: 'eus'
  eastus2: 'eus2'
  francecentral: 'frc'
  francesouth: 'frs'
  germanynorth: 'den'
  germanywestcentral: 'gwc'
  japaneast: 'jpe'
  japanwest: 'jpw'
  koreacentral: 'krc'
  koreasouth: 'krs'
  northeurope: 'neu'
  northcentralus: 'ncus'
  norwayeast: 'noe'
  norwaywest: 'now'
  qatarcentral: 'qac'
  southafricanorth: 'san'
  southafricawest: 'saw'
  southcentralus: 'scus'
  southeastasia: 'sea'
  southindia: 'ins'
  swedencentral: 'sec'
  switzerlandnorth: 'swn'
  switzerlandwest: 'sww'
  uaecentral: 'uac'
  uaenorth: 'uan'
  uksouth: 'uks'
  ukwest: 'ukw'
  westcentralus: 'wcus'
  westeurope: 'weu'
  westindia: 'inw'
  westus: 'wus'
  westus2: 'wus2'
  westus3: 'wus3'
}

var namingGlobal = namingConfiguration.?global ?? {}
var namingForceLowercase = namingGlobal.?forceLowercase ?? true
var namingDefaultSeparator = !empty(namingGlobal.?separator ?? '') ? namingGlobal.?separator! : '-'
var namingGlobalPrefix = namingGlobal.?prefix ?? ''
var namingGlobalWorkload = !empty(namingGlobal.?workload ?? '') ? namingGlobal.?workload! : baseName
var namingGlobalEnvironment = namingGlobal.?environment ?? ''
var namingGlobalVersion = namingGlobal.?version ?? ''
var namingGlobalInstance = namingGlobal.?instance ?? ''
var namingGlobalSuffix = namingGlobal.?suffix ?? ''
var namingGlobalLocationInput = namingGlobal.?location ?? location
var namingGlobalLocationLower = toLower(namingGlobalLocationInput)
var namingGlobalLocationCodeCandidate = contains(cafLocationCodeMap, namingGlobalLocationLower)
  ? string(cafLocationCodeMap[namingGlobalLocationLower])
  : (length(namingGlobalLocationLower) >= 3 ? substring(namingGlobalLocationLower, 0, 3) : namingGlobalLocationLower)
var namingGlobalLocationCode = !empty(namingGlobal.?locationCode ?? '')
  ? namingGlobal.?locationCode!
  : namingGlobalLocationCodeCandidate

var namingResourceOverrides = union({}, namingConfiguration.?resources ?? {})
var taggingResourceOverrides = union({}, taggingConfiguration.?resources ?? {})

var taggingGlobalTags = taggingConfiguration.?global.?tags ?? {}
var globalTagBaseline = union(defaultTags, taggingGlobalTags)

var descriptorAliases = [for descriptor in resourceDescriptors: string(descriptor.alias)]

var resourceOverrideList = [
  for (descriptor, idx) in resourceDescriptors: namingResourceOverrides[?descriptorAliases[idx]] ?? {}
]

var overrideNameCandidates = [for override in resourceOverrideList: override.?name ?? '']

var prefixCandidates = [
  for (descriptor, idx) in resourceDescriptors: !empty(resourceOverrideList[idx].?prefix ?? '')
    ? string(resourceOverrideList[idx].?prefix)
    : (!empty(descriptor.?prefix ?? '') ? string(descriptor.?prefix) : namingGlobalPrefix)
]

var abbreviationCandidates = [
  for (descriptor, idx) in resourceDescriptors: !empty(resourceOverrideList[idx].?abbreviation ?? '')
    ? string(resourceOverrideList[idx].?abbreviation)
    : (descriptor.?abbreviation ?? '')
]

var componentCandidates = [
  for (descriptor, idx) in resourceDescriptors: !empty(resourceOverrideList[idx].?component ?? '')
    ? string(resourceOverrideList[idx].?component)
    : (descriptor.?component ?? '')
]

var workloadCandidates = [
  for (descriptor, idx) in resourceDescriptors: !empty(resourceOverrideList[idx].?workload ?? '')
    ? string(resourceOverrideList[idx].?workload)
    : (!empty(descriptor.?workload ?? '') ? string(descriptor.?workload) : namingGlobalWorkload)
]

var environmentCandidates = [
  for (descriptor, idx) in resourceDescriptors: !empty(resourceOverrideList[idx].?environment ?? '')
    ? string(resourceOverrideList[idx].?environment)
    : (!empty(descriptor.?environment ?? '') ? string(descriptor.?environment) : namingGlobalEnvironment)
]

var versionCandidates = [
  for (descriptor, idx) in resourceDescriptors: !empty(resourceOverrideList[idx].?version ?? '')
    ? string(resourceOverrideList[idx].?version)
    : (!empty(descriptor.?version ?? '') ? string(descriptor.?version) : namingGlobalVersion)
]

var locationCodeCandidates = [
  for (descriptor, idx) in resourceDescriptors: !empty(resourceOverrideList[idx].?locationCode ?? '')
    ? string(resourceOverrideList[idx].?locationCode)
    : (!empty(descriptor.?locationCode ?? '') ? string(descriptor.?locationCode) : namingGlobalLocationCode)
]

var instanceCandidates = [
  for (descriptor, idx) in resourceDescriptors: !empty(resourceOverrideList[idx].?instance ?? '')
    ? string(resourceOverrideList[idx].?instance)
    : (!empty(descriptor.?instance ?? '') ? string(descriptor.?instance) : namingGlobalInstance)
]

var suffixCandidates = [
  for (descriptor, idx) in resourceDescriptors: !empty(resourceOverrideList[idx].?suffix ?? '')
    ? string(resourceOverrideList[idx].?suffix)
    : (!empty(descriptor.?suffix ?? '') ? string(descriptor.?suffix) : namingGlobalSuffix)
]

var separatorList = [
  for (descriptor, idx) in resourceDescriptors: !empty(resourceOverrideList[idx].?separator ?? '')
    ? string(resourceOverrideList[idx].?separator)
    : (!empty(descriptor.?separator ?? '') ? string(descriptor.?separator) : namingDefaultSeparator)
]

var fallbackList = [for descriptor in resourceDescriptors: string(descriptor.fallback)]

var normalizedOverrideNames = [
  for item in overrideNameCandidates: empty(item) ? '' : (namingForceLowercase ? toLower(item) : item)
]

var normalizedPrefixes = [
  for item in prefixCandidates: empty(item) ? '' : (namingForceLowercase ? toLower(item) : item)
]

var normalizedAbbreviations = [
  for item in abbreviationCandidates: empty(item) ? '' : (namingForceLowercase ? toLower(item) : item)
]

var normalizedComponents = [
  for item in componentCandidates: empty(item) ? '' : (namingForceLowercase ? toLower(item) : item)
]

var normalizedWorkloads = [
  for item in workloadCandidates: empty(item) ? '' : (namingForceLowercase ? toLower(item) : item)
]

var normalizedEnvironments = [
  for item in environmentCandidates: empty(item) ? '' : (namingForceLowercase ? toLower(item) : item)
]

var normalizedVersions = [
  for item in versionCandidates: empty(item) ? '' : (namingForceLowercase ? toLower(item) : item)
]

var normalizedLocationCodes = [
  for item in locationCodeCandidates: empty(item) ? '' : (namingForceLowercase ? toLower(item) : item)
]

var normalizedInstances = [
  for item in instanceCandidates: empty(item) ? '' : (namingForceLowercase ? toLower(item) : item)
]

var normalizedSuffixes = [
  for item in suffixCandidates: empty(item) ? '' : (namingForceLowercase ? toLower(item) : item)
]

var segmentsList = [
  for (descriptor, idx) in resourceDescriptors: concat(
    empty(normalizedPrefixes[idx]) ? [] : [normalizedPrefixes[idx]],
    empty(normalizedAbbreviations[idx]) ? [] : [normalizedAbbreviations[idx]],
    empty(normalizedComponents[idx]) ? [] : [normalizedComponents[idx]],
    empty(normalizedWorkloads[idx]) ? [] : [normalizedWorkloads[idx]],
    empty(normalizedEnvironments[idx]) ? [] : [normalizedEnvironments[idx]],
    empty(normalizedVersions[idx]) ? [] : [normalizedVersions[idx]],
    empty(normalizedLocationCodes[idx]) ? [] : [normalizedLocationCodes[idx]],
    empty(normalizedInstances[idx]) ? [] : [normalizedInstances[idx]],
    empty(normalizedSuffixes[idx]) ? [] : [normalizedSuffixes[idx]]
  )
]

var resourceNameList = [
  for (descriptor, idx) in resourceDescriptors: !empty(normalizedOverrideNames[idx])
    ? normalizedOverrideNames[idx]
    : (length(segmentsList[idx]) == 0
        ? (namingForceLowercase ? toLower(fallbackList[idx]) : fallbackList[idx])
        : join(segmentsList[idx], separatorList[idx]))
]

var resourceTagOverrideList = [
  for (descriptor, idx) in resourceDescriptors: (taggingResourceOverrides[?descriptorAliases[idx]].?tags ?? {})
]

var resourceTagList = [
  for (descriptor, idx) in resourceDescriptors: union(globalTagBaseline, resourceTagOverrideList[idx])
]

output resourceAliases array = descriptorAliases

output resourceNames array = resourceNameList

output resourceTags array = resourceTagList
