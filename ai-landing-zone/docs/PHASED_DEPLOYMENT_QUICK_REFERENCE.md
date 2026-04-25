# Phased Deployment Quick Reference

**Version**: 2.0  
**Last Updated**: February 4, 2026

**Quick Start Guide** | [Full Guide](./PHASED_DEPLOYMENT_USER_GUIDE.md) | [Feasibility Analysis](./PHASED_DEPLOYMENT_FEASIBILITY_ANALYSIS.md)

---

## 📁 Configuration Files

| File | Purpose |
|------|----------|
| [`dev-full-phased.bicepparam`](../bicep/infra/dev-full-phased.bicepparam) | Centralized parameter configuration for all 6 phases |
| [`deploy-ailz-bicep-phased.yml`](../../.github/workflows/deploy-ailz-bicep-phased.yml) | GitHub Actions workflow for phased deployment |

---

## 🚀 Quick Start (5 Minutes)

### 1. Run Phase 1 Deployment

**GitHub Actions → Deploy AI Landing Zone Bicep (Phased) → Run workflow**

```yaml
Environment: dev
Resource Group: rg-ai-lz-bicep-int-eastus2-v1_9_3
Location: eastus2

✅ Deploy Phase 1: CHECKED
❌ Deploy Phase 2-6: UNCHECKED
```

**Wait**: 30-40 minutes

---

### 2. Run Phase 2 Deployment (After Phase 1 Success)

**GitHub Actions → Deploy AI Landing Zone Bicep (Phased) → Run workflow**

```yaml
Environment: dev
Resource Group: rg-ai-lz-bicep-int-eastus2-v1_9_3 # SAME resource group
Location: eastus2 # SAME location

❌ Deploy Phase 1: UNCHECKED (already deployed)
✅ Deploy Phase 2: CHECKED
❌ Deploy Phase 3-6: UNCHECKED
```

**Wait**: 40-50 minutes

---

## 📊 What Gets Deployed

### Phase 1: Core Infrastructure (8 services, ~$75-150/month)

- Virtual Network (hub topology)
- AI Search (semantic + vector)
- Storage Account (Data Lake Gen2)
- Key Vault (RBAC-enabled)
- Log Analytics Workspace
- Application Insights (frontend + backend)
- Microsoft Defender for Cloud
- Network Security Groups

### Phase 2: AI/Data Platform (8 services, +$150-300/month)

- Azure AI Foundry Hub + Project
- AI Model Deployments (gpt-4.1, text-embedding-3-large)
- Bing Grounding
- Cosmos DB (serverless)
- Container Apps Environment
- Container Registry (Premium)
- App Configuration
- AI Foundry RBAC assignments

### Phase 3: Management & Bastion (5 services, +$200-400/month)

- JumpBox VMSS (Windows Server/Win11)
- Build VM VMSS (Ubuntu)
- Azure Bastion
- Azure Update Manager
- Bastion NSG

### Phase 4: Network Security (4 services, +$300-500/month)

- Azure Firewall (Premium)
- Firewall Policy (TLS inspection, IDPS)
- Network Rules
- Route Tables

### Phase 5: Application Gateway (4 services, +$150-300/month)

- Application Gateway v2 (WAF_v2)
- WAF Policy (OWASP 3.2)
- Application Gateway NSG
- Public IP (Standard)

### Phase 6: Optional Services (varies)

- API Management
- Azure Bot Service
- Logic Apps Workflow
- Microsoft Fabric Capacity

---

## ⚡ Key Rules

1. **Always deploy Phase 1 FIRST**
2. **Use SAME resource group for all phases**
3. **Deploy phases in sequential order**: 1 → 2 → 3 → 4 → 5 → 6
4. **Wait for previous phase to succeed** before deploying next

---

## 🔧 Common Commands

### Verify Phase 1 Resources

```bash
az network vnet list -g rg-ai-lz-bicep-int-eastus2-v1_9_3 --query "[].name" -o table
az search service list -g rg-ai-lz-bicep-int-eastus2-v1_9_3 --query "[].name" -o table
az storage account list -g rg-ai-lz-bicep-int-eastus2-v1_9_3 --query "[].name" -o table
```

### Verify Phase 2 Resources

```bash
az network nsg list -g rg-ai-lz-bicep-int-eastus2-v1_9_3 --query "[].name" -o table
az cosmosdb list -g rg-ai-lz-bicep-int-eastus2-v1_9_3 --query "[].name" -o table
az containerapp env list -g rg-ai-lz-bicep-int-eastus2-v1_9_3 --query "[].name" -o table
```

---

## ❌ Common Mistakes

| Mistake                                    | Fix                                  |
| ------------------------------------------ | ------------------------------------ |
| Deploying Phase 2 without Phase 1          | Deploy Phase 1 first                 |
| Using different resource group for Phase 2 | Use SAME resource group              |
| Deploying all phases at once (first time)  | Deploy Phase 1, verify, then Phase 2 |
| Template still too large                   | Verify only 1 phase selected         |

---

## 🆘 Troubleshooting

### "Request Entity Too Large"

- ✅ Verify only ONE phase is selected
- ✅ Check if Phase 1 is the only one with checkbox

### "Resource not found"

- ✅ Deploy Phase 1 first
- ✅ Follow sequential order

### "Permission denied"

- ✅ Check GitHub secrets (AZURE_CLIENT_ID, AZURE_TENANT_ID, AZURE_SUBSCRIPTION_ID)
- ✅ Verify service principal has Contributor role

---

## 📖 Full Documentation

| Document | Purpose |
|----------|----------|
| [User Guide](./PHASED_DEPLOYMENT_USER_GUIDE.md) | Complete phased deployment instructions |
| [Feasibility Analysis](./PHASED_DEPLOYMENT_FEASIBILITY_ANALYSIS.md) | Technical analysis and design decisions |
| [Workflow File](../../.github/workflows/deploy-ailz-bicep-phased.yml) | GitHub Actions phased deployment workflow |
| [Parameter File](../bicep/infra/dev-full-phased.bicepparam) | Centralized configuration for all phases |

---

## 🎯 Current Status

| Phase   | Status         | Services | Estimated Time | Monthly Cost |
| ------- | -------------- | -------- | -------------- | ------------ |
| Phase 1 | ✅ Implemented | 8        | 25-35 min      | ~$75-150     |
| Phase 2 | ✅ Implemented | 8        | 35-45 min      | +$150-300    |
| Phase 3 | ✅ Implemented | 5        | 25-35 min      | +$200-400    |
| Phase 4 | ✅ Implemented | 4        | 20-30 min      | +$300-500    |
| Phase 5 | ✅ Implemented | 4        | 25-35 min      | +$150-300    |
| Phase 6 | ✅ Implemented | 4        | 15-25 min      | Varies       |

**All 6 phases are fully implemented and production-ready.**

---

**Last Updated**: February 4, 2026
