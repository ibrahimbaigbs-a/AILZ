# Azure AI Foundry Developer Starter Kit Lab - Abstract

**Version:** 1.0  
**Last Updated:** December 1, 2025  
**Estimated Duration:** 90 minutes  
**Difficulty Level:** ⭐⭐ Intermediate

## Overview

The Azure AI Foundry Developer Starter Kit Lab delivers a focused, hands-on experience building and deploying production-ready AI agents using Microsoft Agent Framework and Azure AI infrastructure. In just 90 minutes, participants gain practical skills developing intelligent agents with function calling, implementing observability patterns, and deploying to Azure AI Foundry with automated GitHub Actions workflows.

This fast-paced lab guides developers through essential agent development—from scaffolding projects using pre-configured templates to deploying functional agents with real-world capabilities. Participants work with concrete scenarios including conversational AI with tool integration and document processing using Azure AI Search. The lab emphasizes rapid iteration using Foundry Local CLI for offline development, automated infrastructure provisioning via GitHub Actions, and immediate integration with Azure services including Application Insights, Blob Storage, and Cosmos DB.

Developers deploy a sample agent demonstrating Microsoft Agent Framework's core capabilities: multi-turn conversations, function calling for external API integration, and MCP server connectivity (Azure Pricing, GitHub). The lab includes pre-built infrastructure templates that automatically configure security baselines, private endpoints, and telemetry collection, enabling participants to focus on agent logic rather than infrastructure setup.

By completion, participants understand how to scaffold agent projects using starter kit templates, leverage automated deployment workflows for rapid provisioning, implement basic evaluation metrics, and integrate agents with Azure AI services. Developers leave with a working agent deployed to Azure AI Foundry, ready to extend with additional capabilities and production features.

## Lab Content

**Module 1: Environment Setup (15 min)**

- Fork GitHub repository and configure Azure credentials
- Run automated infrastructure deployment via GitHub Actions
- Verify Azure AI Foundry, AI Search, Storage, and Cosmos DB provisioning

**Module 2: Local Development (25 min)**

- Install Foundry Local CLI and configure VS Code devcontainer
- Scaffold agent project from starter kit template
- Build conversational agent with function calling (weather API example)
- Test locally using Foundry Local with lightweight models

**Module 3: MCP Integration (20 min)**

- Configure MCP servers (Azure Pricing, GitHub) for external tool access
- Implement agent function calling to MCP endpoints
- Add Azure AI Search integration for document retrieval

**Module 4: Deployment & Monitoring (20 min)**

- Deploy agent to Azure AI Foundry using GitHub Actions workflow
- Configure Application Insights telemetry and observability
- Run basic evaluation metrics (groundedness, relevance)
- Test deployed agent in Azure AI Foundry Studio

**Module 5: Validation & Next Steps (10 min)**

- Review security baseline assessment results
- Explore agent extension options (multi-modal, Teams integration)
- Access documentation for advanced patterns and production hardening

---

**Target Audience:** Python/TypeScript developers, AI/ML engineers seeking rapid agent development  
**Prerequisites:** Azure subscription, GitHub account, basic Python knowledge, VS Code installed
