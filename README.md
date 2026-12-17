Zero-Trust Azure AI Landing Zone, PTU Gateway & MCP Runtime

Reference infrastructure-as-code architecture for deploying an enterprise-grade, multi-tenant Azure AI Platform using Terraform, Python, and Azure DevOps. Designed around strict separation of duties between Platform/Security Infrastructure and GenAI Application Workloads.

Architecture Overview

[Enterprise Users / Agents]
        │
        ▼ (HTTPS / SSE Unbuffered)
[Azure Front Door Premium + WAF]  (Optional Global Anycast Edge)
        │ (Private Link Origin)
        ▼
[Azure Application Gateway (WAF_v2 - OWASP 3.2 Prevention)]
  ├── TLS Termination & DDoS Protection (snet-appgw-waf)
  └── Unbuffered Request/Response Streaming (180s Timeout for Long Agent Loops)
        │ (Private VNet Traffic -> Internal APIM IP)
        ▼
[Azure API Management (Internal VNet Mode - snet-apim-gateway)]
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

1. Zero-Trust Edge Ingress & Unbuffered SSE (terraform/modules/appgw-waf):
	• Azure Application Gateway (WAF_v2) enforces OWASP 3.2 rules in Prevention mode in front of Internal-mode APIM, keeping APIM completely off the public internet.
	• Global request/response buffering is explicitly disabled (request_buffering_enabled = false, response_buffering_enabled = false) with a 180s backend timeout so Server-Sent Events (SSE) token streaming and long agentic reasoning steps never hit 502/504 timeouts.
2. Private Network & Split-Horizon DNS (terraform/modules/network-security):
	• Public network access disabled (public_network_access_enabled = false) across AI Foundry, OpenAI, AI Search, Cosmos DB, Storage, and Key Vault.
	• Dedicated /24 subnet delegated to Microsoft.App/environments for Azure AI Foundry Agent VNet Injection to prevent IP exhaustion during concurrent agent scaling.
	• Outbound egress from AKS and agent subnets forced via User-Defined Routes (UDRs) through Azure Firewall with strict FQDN allowlists.
3. Bring-Your-Own (BYO) Enterprise State & ZDR (terraform/modules/ai-foundry-state):
	• Configures Foundry Capability Hosts backed by customer-owned Cosmos DB, Storage, and AI Search over Private Endpoints so zero conversation state leaves the customer tenant.
	• Enforces Customer-Managed Keys (CMK) and Zero Data Retention (ZDR) compliance policies.
4. PTU Capacity Resilience & Gateway Guardrails (policies/apim-ptu-failover-policy.xml):
	• Priority-based APIM backend pools route baseline traffic to Data Zone PTUs and automatically spill overflow traffic to Pay-As-You-Go in a secondary region upon HTTP 429 (Retry-After aware).
	• Enforces inline Azure AI Content Safety (Prompt Shields) and per-team Token-Per-Minute (TPM) chargeback logging.
5. MCP Identity Propagation & Runtime Hardening (terraform/modules/aks-mcp-runtime):
	• Eliminates static API keys using Microsoft Entra ID Managed Identities, AKS Workload Identity, and OAuth On-Behalf-Of (OBO) token exchange so MCP tool invocations execute strictly under the calling user's RBAC permissions.
	• Isolates untrusted agent-generated code inside Azure Container Apps Dynamic Sessions (Hyper-V sandboxes).
6. Preventive Governance & Secretless CI/CD (.azuredevops/pipelines/):
	• Azure Policy initiatives deny public endpoints and local key authentication (local_auth_enabled = false) at resource creation time.
	• Multi-stage Azure DevOps YAML pipelines authenticate via OIDC Workload Identity Federation (zero stored secrets) and enforce tfsec security scans prior to terraform apply.


Repository Structure

ALZ_Network-Security/
├── README.md
├── .azuredevops/
│   └── pipelines/
│       └── deploy-ai-landing-zone.yml
├── terraform/
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   └── modules/
│       ├── governance-policy/        # Management groups & Azure Policy guardrails
│       ├── network-security/         # Hub-Spoke VNets, /24 Foundry subnet, AppGW subnet, Private DNS, Firewall UDRs
│       ├── appgw-waf/                # Application Gateway WAF_v2 (OWASP 3.2) + unbuffered SSE settings
│       ├── apim-ai-gateway/          # Internal VNet APIM, PTU->PayGo 429 spillover, Content Safety, Entra OBO
│       ├── ai-foundry-state/         # VNet-injected AI Foundry + BYO Cosmos DB, Storage, AI Search, Key Vault
│       └── aks-mcp-runtime/          # Hardened AKS (GPU + KEDA), Workload Identity & OTel Collector
├── policies/
│   └── apim-ptu-failover-policy.xml  # APIM XML policy for 429 Retry-After, TPM limits & SSE streaming
└── runtime-hooks/
    ├── mcp_gateway_server.py         # Minimal Python FastMCP server with OpenTelemetry tracing
    ├── requirements.txt
    └── Dockerfile                    # Hardened non-root slim container image



