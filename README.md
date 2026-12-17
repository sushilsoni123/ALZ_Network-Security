Zero-Trust Azure AI Landing Zone, PTU Gateway & MCP Runtime

Reference infrastructure-as-code architecture for deploying an enterprise-grade, multi-tenant Azure AI Platform using Terraform, Python, and Azure DevOps. Designed around strict separation of duties between Platform/Security Infrastructure and GenAI Application Workloads.

Architecture Overview

[Enterprise Users / Agents]
        │
        ▼ (HTTPS / SSE Unbuffered)
[Azure Front Door Premium + WAF]
        │ (Private Link Origin)
        ▼
[Azure API Management (APIM AI Gateway)]
  ├── Entra ID JWT & On-Behalf-Of (OBO) Token Validation
  ├── Azure AI Content Safety (Prompt Shields & PII Filter)
  ├── Semantic Cache (Azure Managed Redis) & Per-Team TPM Quotas
  └── Priority Backend Pool:
        ├── Priority 1: Azure OpenAI Data Zone PTU (Primary)
        └── Priority 2: Azure OpenAI Pay-As-You-Go (Secondary Region Spillover on HTTP 429)
        │
        ├───────────────────────────────────────────┐
        ▼ (Private Endpoints / Split-Horizon DNS)   ▼ (Entra OBO Scoped Token)
[Azure AI Foundry (Dedicated /24 VNet Injected)]  [AKS / Container Apps Runtime]
  ├── BYO Azure Cosmos DB (Agent Thread State)      ├── MCP Gateway & Tool Filtering
  ├── BYO Azure Storage (Agent Files)               ├── GPU Node Pool (NVIDIA Operator + KEDA)
  ├── BYO Azure AI Search (Vector Index)            ├── Hyper-V Dynamic Sessions Sandbox
  └── Azure Key Vault (CMK Encryption)              └── UDR -> Azure Firewall (FQDN Egress Lock)
        │                                           │
        └─────────────────────┬─────────────────────┘
                              ▼ (OTLP / Diagnostics)
           [OpenTelemetry Collector -> Azure Monitor & Langfuse]


Key Infrastructure & Security Controls

1. Zero-Trust Network & Split-Horizon DNS (terraform/modules/network-security):
	• Public network access disabled (public_network_access_enabled = false) across AI Foundry, OpenAI, AI Search, Cosmos DB, Storage, and Key Vault.
	• Dedicated /24 subnet delegated to Microsoft.App/environments for Azure AI Foundry Agent VNet Injection to prevent IP exhaustion during concurrent agent scaling.
	• Outbound egress from AKS and agent subnets forced via User-Defined Routes (UDRs) through Azure Firewall with strict FQDN allowlists.
2. Bring-Your-Own (BYO) Enterprise State & ZDR (terraform/modules/ai-foundry-state):
	• Configures Foundry Capability Hosts backed by customer-owned Cosmos DB, Storage, and AI Search over Private Endpoints so zero conversation state leaves the customer tenant.
	• Enforces Customer-Managed Keys (CMK) and Zero Data Retention (ZDR) compliance policies.
3. PTU Capacity Resilience & Gateway Guardrails (policies/apim-ptu-failover-policy.xml):
	• Priority-based APIM backend pools route baseline traffic to Data Zone PTUs and automatically spill overflow traffic to Pay-As-You-Go in a secondary region upon HTTP 429 (Retry-After aware).
	• Disables response buffering (buffer-response="false") for low-latency Server-Sent Events (SSE) token streaming.
	• Enforces inline Azure AI Content Safety (Prompt Shields) and per-team Token-Per-Minute (TPM) chargeback logging.
4. MCP Identity Propagation & Runtime Hardening (terraform/modules/aks-mcp-runtime):
	• Eliminates static API keys using Microsoft Entra ID Managed Identities, AKS Workload Identity, and OAuth On-Behalf-Of (OBO) token exchange so MCP tool invocations execute strictly under the calling user's RBAC permissions.
	• Isolates untrusted agent-generated code inside Azure Container Apps Dynamic Sessions (Hyper-V sandboxes).
5. Preventive Governance & Secretless CI/CD (.azuredevops/pipelines/):
	• Azure Policy initiatives deny public endpoints and local key authentication (local_auth_enabled = false) at resource creation time.
	• Multi-stage Azure DevOps YAML pipelines authenticate via OIDC Workload Identity Federation (zero stored secrets) and enforce tfsec security scans prior to terraform apply.

Repository Structure
===================

• terraform/modules/governance-policy — Management Group & Azure Policy guardrails
• terraform/modules/network-security — Hub-Spoke VNets, Private DNS Zones, Firewall UDRs
• terraform/modules/ai-foundry-state — VNet-injected AI Foundry + BYO Cosmos DB, Storage & Search
• terraform/modules/apim-ai-gateway — APIM AI Gateway, Redis cache, Content Safety & Private Link
• terraform/modules/aks-mcp-runtime — Hardened AKS (GPU + KEDA), Workload ID & OpenTelemetry
• policies/apim-ptu-failover-policy.xml — APIM XML policy for 429 spillover, TPM limits & SSE
• runtime-hooks/ — Lightweight Python FastMCP server + OpenTelemetry instrumentation
