#!/bin/bash
################################################################################
# Azure Cost Estimation Script (Direct API Integration)
# 
# Purpose: Estimate monthly Azure costs using real-time pricing from Azure 
#          Pricing API without maintaining hardcoded pricing tables
#
# Usage:
#   ./estimate-azure-cost.sh --mode <new-project|ailz> \
#     --region <azure-region> \
#     --environment <dev|staging|prod> \
#     [--project-name <name>] \
#     [--toggles <toggle-file>]
#
# Arguments:
#   --mode            : Estimation mode (new-project or ailz)
#   --region          : Azure region for deployment (e.g., eastus, westeurope)
#   --environment     : Deployment environment (dev, staging, prod)
#   --project-name    : Project name (required for new-project mode)
#   --toggles         : Path to file with deployment toggles (required for ailz mode)
#
# Examples:
#   # New project estimation
#   ./estimate-azure-cost.sh --mode new-project --region eastus \
#     --environment dev --project-name customer-support-agent
#
#   # AILZ estimation with toggles
#   ./estimate-azure-cost.sh --mode ailz --region eastus \
#     --environment prod --toggles /tmp/deployment-toggles.env
#
# Output: JSON with estimated costs
# {
#   "monthly_cost_min": 2603,
#   "monthly_cost_max": 3312,
#   "services": [
#     {"name": "Azure AI Foundry", "min": 800, "max": 1500},
#     {"name": "Azure Storage", "min": 200, "max": 400}
#   ],
#   "region": "eastus",
#   "environment": "dev"
# }
################################################################################

set -euo pipefail

# Error handler to output valid JSON on unexpected failures
error_json_output() {
    local exit_code=$?
    if [[ $exit_code -ne 0 ]]; then
        # Output minimal valid JSON to prevent jq parse errors downstream
        cat << EOF >&1
{
  "monthly_cost_min": 0,
  "monthly_cost_max": 0,
  "services": [],
  "services_enabled": 0,
  "region": "unknown",
  "environment": "unknown",
  "mode": "unknown",
  "error": "Script failed with exit code $exit_code"
}
EOF
    fi
}

# Register error handler (only triggers on unhandled errors)
trap error_json_output ERR

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Azure Pricing API endpoint
PRICING_API="https://prices.azure.com/api/retail/prices"

# Default usage multipliers by environment
# Supports various environment naming conventions (case-sensitive keys)
declare -A USAGE_MULTIPLIERS=(
    # Development environments (30% usage)
    ["dev"]="0.3"
    ["Dev"]="0.3"
    ["DEV"]="0.3"
    ["development"]="0.3"
    ["Development"]="0.3"
    ["int"]="0.3"
    ["Int"]="0.3"
    ["integration"]="0.3"
    ["Integration"]="0.3"
    ["test"]="0.3"
    ["Test"]="0.3"
    ["demo"]="0.3"
    ["Demo"]="0.3"
    ["DEMO"]="0.3"
    ["sandbox"]="0.3"
    ["Sandbox"]="0.3"
    # Staging environments (60% usage)
    ["staging"]="0.6"
    ["Staging"]="0.6"
    ["STAGING"]="0.6"
    ["uat"]="0.6"
    ["UAT"]="0.6"
    ["preprod"]="0.6"
    ["pre-prod"]="0.6"
    # Production environments (100% usage)
    ["prod"]="1.0"
    ["Prod"]="1.0"
    ["PROD"]="1.0"
    ["production"]="1.0"
    ["Production"]="1.0"
    ["prd"]="1.0"
)

################################################################################
# Functions
################################################################################

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1" >&2
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1" >&2
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1" >&2
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1" >&2
}

usage() {
    cat << EOF
Usage: $0 --mode <new-project|ailz> --region <region> --environment <env> [options]

Arguments:
  --mode            Estimation mode (new-project or ailz)
  --region          Azure region (e.g., eastus, westeurope)
  --environment     Environment (dev, staging, prod)
  --project-name    Project name (required for new-project mode)
  --toggles         Path to deployment toggles file (required for ailz mode)
  --help            Show this help message

Examples:
  $0 --mode new-project --region eastus --environment dev --project-name my-agent
  $0 --mode ailz --region eastus --environment prod --toggles toggles.env
EOF
    exit 1
}

# Query Azure Pricing API with filters
query_pricing_api() {
    local service_name="$1"
    local region="$2"
    local product_filter="${3:-}"
    local sku_filter="${4:-}"
    
    # Build filter query
    local filter="serviceName eq '$service_name' and armRegionName eq '$region' and priceType eq 'Consumption'"
    
    if [[ -n "$product_filter" ]]; then
        filter="$filter and contains(productName, '$product_filter')"
    fi
    
    if [[ -n "$sku_filter" ]]; then
        filter="$filter and contains(skuName, '$sku_filter')"
    fi
    
    # Query API with retry logic
    local max_retries=3
    local retry_count=0
    local response=""
    
    while [[ $retry_count -lt $max_retries ]]; do
        response=$(curl -s -w "\n%{http_code}" -G "$PRICING_API" \
            --data-urlencode "\$filter=$filter" \
            --data-urlencode "\$top=10" 2>&1) || true
        
        # Check if curl command itself failed (empty response or curl error message)
        if [[ -z "$response" ]] || [[ "$response" =~ ^curl:.*$ ]]; then
            retry_count=$((retry_count + 1))
            log_warning "Curl command failed (attempt $retry_count/$max_retries), retrying..."
            sleep $((retry_count * 2))
            continue
        fi
        
        # Extract HTTP status code from last line
        local http_code=$(echo "$response" | tail -n1)
        local body=$(echo "$response" | sed '$d')
        
        # Validate HTTP code is a number (not error text)
        if ! [[ "$http_code" =~ ^[0-9]+$ ]]; then
            retry_count=$((retry_count + 1))
            log_warning "Invalid HTTP response (attempt $retry_count/$max_retries), retrying..."
            sleep $((retry_count * 2))
            continue
        fi
        
        # Validate response is valid JSON and has Items array
        if [[ "$http_code" =~ ^[2][0-9][0-9]$ ]] && echo "$body" | jq -e '.Items' > /dev/null 2>&1; then
            echo "$body"
            return 0
        fi
        
        retry_count=$((retry_count + 1))
        log_warning "API query failed (HTTP $http_code, attempt $retry_count/$max_retries), retrying..."
        sleep $((retry_count * 2))
    done
    
    log_error "Failed to query pricing API after $max_retries attempts (Service: $service_name, Region: $region)"
    echo '{"Items":[]}'
    return 1
}

# Extract price from API response
extract_price() {
    local response="$1"
    local default_price="${2:-0}"
    
    # Validate response is valid JSON before parsing
    if ! echo "$response" | jq -e '.' > /dev/null 2>&1; then
        log_warning "Invalid JSON response, using default price: $default_price"
        echo "$default_price"
        return
    fi
    
    local price=$(echo "$response" | jq -r '.Items[0].retailPrice // empty' 2>/dev/null || echo "")
    
    if [[ -z "$price" ]] || [[ "$price" == "null" ]]; then
        echo "$default_price"
    else
        echo "$price"
    fi
}

# Calculate cost range with environment multiplier
calculate_cost_range() {
    local base_cost="$1"
    local environment="$2"
    
    # Get usage multiplier with fallback for unknown environments
    local usage_multiplier="${USAGE_MULTIPLIERS[$environment]:-}"
    
    # If environment not found, try lowercase version
    if [[ -z "$usage_multiplier" ]]; then
        local env_lower=$(echo "$environment" | tr '[:upper:]' '[:lower:]')
        usage_multiplier="${USAGE_MULTIPLIERS[$env_lower]:-}"
    fi
    
    # If still not found, default to dev (0.3) with warning
    if [[ -z "$usage_multiplier" ]]; then
        log_warning "Unknown environment '$environment', defaulting to dev multiplier (0.3)"
        usage_multiplier="0.3"
    fi
    
    # Apply usage multiplier
    local adjusted_cost=$(echo "$base_cost * $usage_multiplier" | bc -l)
    
    # Calculate range: -15% to +25% for uncertainty
    local min_cost=$(echo "$adjusted_cost * 0.85" | bc -l | xargs printf "%.0f")
    local max_cost=$(echo "$adjusted_cost * 1.25" | bc -l | xargs printf "%.0f")
    
    echo "$min_cost $max_cost"
}

################################################################################
# Service Cost Estimation Functions (Direct API Queries)
################################################################################

estimate_ai_foundry_cost() {
    local region="$1"
    local environment="$2"
    
    log_info "Estimating Azure AI Foundry cost..."
    
    # Query Azure OpenAI pricing (part of AI Foundry)
    # Note: Azure OpenAI is under "Cognitive Services" in the Pricing API
    local response=$(query_pricing_api "Cognitive Services" "$region" "GPT-4o" "")
    local price_per_1k_tokens=$(extract_price "$response" "0.005")
    
    # Estimate token usage based on environment
    # Dev: 5M tokens/month, Staging: 20M tokens/month, Prod: 50M tokens/month
    local tokens_k
    case "$environment" in
        dev) tokens_k="5000" ;;
        staging) tokens_k="20000" ;;
        prod) tokens_k="50000" ;;
        *) tokens_k="5000" ;;
    esac
    
    local monthly_cost=$(echo "$price_per_1k_tokens * $tokens_k" | bc -l | xargs printf "%.0f")
    
    # Add AI Foundry hub management cost (~$200/month base)
    monthly_cost=$(echo "$monthly_cost + 200" | bc -l | xargs printf "%.0f")
    
    read -r min_cost max_cost <<< $(calculate_cost_range "$monthly_cost" "$environment")
    
    echo "{\"name\":\"Azure AI Foundry\",\"min\":$min_cost,\"max\":$max_cost}"
}

estimate_storage_cost() {
    local region="$1"
    local environment="$2"
    local sku_name="${3:-Standard_LRS}"  # Standard_LRS, Standard_ZRS, Standard_GRS, Standard_GZRS, Premium_LRS, Premium_ZRS
    
    log_info "Estimating Azure Storage cost (SKU: ${sku_name})..."
    
    # Per-GB storage rate by SKU (approximate Hot tier East US 2 pricing).
    # Source: https://azure.microsoft.com/en-us/pricing/details/storage/blobs/
    local price_per_gb
    case "$sku_name" in
        Standard_LRS)   price_per_gb="0.018" ;;  # Locally redundant (cheapest)
        Standard_ZRS)   price_per_gb="0.023" ;;  # Zone redundant (~28% more than LRS)
        Standard_GRS)   price_per_gb="0.035" ;;  # Geo-redundant
        Standard_RAGRS) price_per_gb="0.040" ;;  # Read-access geo-redundant
        Standard_GZRS)  price_per_gb="0.045" ;;  # Geo-zone redundant (most durable)
        Premium_LRS)    price_per_gb="0.170" ;;  # Premium SSD, locally redundant
        Premium_ZRS)    price_per_gb="0.200" ;;  # Premium SSD, zone redundant
        *)              price_per_gb="0.018" ;;  # Fall back to LRS rate
    esac
    
    # Estimate storage usage: Dev: 100GB, Staging: 500GB, Prod: 2TB
    local storage_gb
    case "$environment" in
        dev)     storage_gb="100" ;;
        staging) storage_gb="500" ;;
        prod)    storage_gb="2000" ;;
        *)       storage_gb="100" ;;
    esac
    
    local monthly_cost=$(echo "$price_per_gb * $storage_gb" | bc -l | xargs printf "%.0f")
    
    # Add transaction costs (~$50-150/month)
    local transaction_cost
    case "$environment" in
        dev)     transaction_cost="50" ;;
        staging) transaction_cost="100" ;;
        prod)    transaction_cost="150" ;;
        *)       transaction_cost="50" ;;
    esac
    monthly_cost=$(echo "$monthly_cost + $transaction_cost" | bc -l | xargs printf "%.0f")
    
    read -r min_cost max_cost <<< $(calculate_cost_range "$monthly_cost" "$environment")
    
    echo "{\"name\":\"Azure Storage Account (${sku_name})\",\"min\":$min_cost,\"max\":$max_cost}"
}

estimate_cosmos_db_cost() {
    local region="$1"
    local environment="$2"
    
    log_info "Estimating Cosmos DB cost..."
    
    # Query Cosmos DB pricing (Standard RU/s provisioned throughput)
    local response=$(query_pricing_api "Azure Cosmos DB" "$region" "Standard" "")
    local price_per_100_ru=$(extract_price "$response" "0.008")
    
    # Estimate throughput: Dev: 400 RU/s, Staging: 1000 RU/s, Prod: 4000 RU/s
    local ru_per_second
    case "$environment" in
        dev) ru_per_second="400" ;;
        staging) ru_per_second="1000" ;;
        prod) ru_per_second="4000" ;;
        *) ru_per_second="400" ;;
    esac
    
    # Monthly cost = (RU/s / 100) * price_per_100_ru * 730 hours
    local monthly_cost=$(echo "($ru_per_second / 100) * $price_per_100_ru * 730" | bc -l | xargs printf "%.0f")
    
    # Add storage cost (~$100-500/month)
    local storage_cost
    case "$environment" in
        dev) storage_cost="100" ;;
        staging) storage_cost="200" ;;
        prod) storage_cost="500" ;;
        *) storage_cost="100" ;;
    esac
    monthly_cost=$(echo "$monthly_cost + $storage_cost" | bc -l | xargs printf "%.0f")
    
    read -r min_cost max_cost <<< $(calculate_cost_range "$monthly_cost" "$environment")
    
    echo "{\"name\":\"Cosmos DB Container\",\"min\":$min_cost,\"max\":$max_cost}"
}

estimate_ai_search_cost() {
    local region="$1"
    local environment="$2"
    local sku="${3:-standard}"         # free, basic, standard, standard2, standard3, storage_optimized_l1, storage_optimized_l2
    local replica_count="${4:-1}"      # Number of replicas (3+ required for 99.9% SLA)
    local partition_count="${5:-1}"    # Number of partitions (scales index capacity)
    
    log_info "Estimating Azure AI Search cost (SKU: ${sku}, replicas: ${replica_count}, partitions: ${partition_count})..."
    
    # Cost per Search Unit (SU) per month by SKU tier (approximate East US 2 pricing).
    # Total cost = SU_price × replica_count × partition_count
    # Source: https://azure.microsoft.com/en-us/pricing/details/search/
    local price_per_su
    case "$sku" in
        free)                   price_per_su="0" ;;     # Free tier (shared, limited)
        basic)                  price_per_su="75" ;;    # Basic ~$75/SU/month
        standard|standard1|s1)  price_per_su="250" ;;   # Standard S1 ~$250/SU/month
        standard2|s2)           price_per_su="1000" ;;  # Standard S2 ~$1,000/SU/month
        standard3|s3)           price_per_su="2000" ;;  # Standard S3 ~$2,000/SU/month
        storage_optimized_l1)   price_per_su="2500" ;;  # L1 ~$2,500/SU/month
        storage_optimized_l2)   price_per_su="5000" ;;  # L2 ~$5,000/SU/month
        *)                      price_per_su="250" ;;   # Fall back to S1 rate
    esac
    
    # Total Search Units = replicas × partitions
    local total_su=$(echo "$replica_count * $partition_count" | bc)
    local monthly_cost=$(echo "$price_per_su * $total_su" | bc -l | xargs printf "%.0f")
    
    read -r min_cost max_cost <<< $(calculate_cost_range "$monthly_cost" "$environment")
    
    echo "{\"name\":\"Azure AI Search (${sku}, ${replica_count}r×${partition_count}p)\",\"min\":$min_cost,\"max\":$max_cost}"
}

estimate_application_insights_cost() {
    local region="$1"
    local environment="$2"
    
    log_info "Estimating Application Insights cost..."
    
    # Query Application Insights pricing (Pay-as-you-go)
    local response=$(query_pricing_api "Azure Monitor" "$region" "Application Insights" "")
    local price_per_gb=$(extract_price "$response" "2.30")
    
    # Estimate telemetry data: Dev: 10GB, Staging: 30GB, Prod: 100GB
    local data_gb
    case "$environment" in
        dev) data_gb="10" ;;
        staging) data_gb="30" ;;
        prod) data_gb="100" ;;
        *) data_gb="10" ;;
    esac
    
    local monthly_cost=$(echo "$price_per_gb * $data_gb" | bc -l | xargs printf "%.0f")
    
    read -r min_cost max_cost <<< $(calculate_cost_range "$monthly_cost" "$environment")
    
    echo "{\"name\":\"Application Insights\",\"min\":$min_cost,\"max\":$max_cost}"
}

estimate_container_apps_cost() {
    local region="$1"
    local environment="$2"
    local workload_profile_type="${3:-Consumption}"  # Dedicated-D4, Dedicated-D8, Dedicated-D16, Dedicated-D32, Dedicated-E4, Dedicated-E8, Dedicated-E16, Dedicated-E32, or Consumption
    
    log_info "Estimating Container Apps cost (profile: ${workload_profile_type})..."
    
    local monthly_cost
    
    # Dedicated workload profiles have fixed monthly costs (approximate, East US 2 pricing).
    # Source: Azure Portal > Container Apps > Workload Profiles > Add workload profile.
    # Consumption plan uses the dynamic vCPU-hour pricing model.
    case "$workload_profile_type" in
        Dedicated-D4|D4)   monthly_cost="225" ;;   # 4 vCPU,  16 GiB RAM  - $224.808/month
        Dedicated-D8|D8)   monthly_cost="450" ;;   # 8 vCPU,  32 GiB RAM  - $449.616/month
        Dedicated-D16|D16) monthly_cost="899" ;;   # 16 vCPU, 64 GiB RAM  - $899.232/month
        Dedicated-D32|D32) monthly_cost="1799" ;;  # 32 vCPU, 128 GiB RAM - $1798.463/month
        Dedicated-E4|E4)   monthly_cost="283" ;;   # 4 vCPU,  32 GiB RAM  - $282.951/month
        Dedicated-E8|E8)   monthly_cost="566" ;;   # 8 vCPU,  64 GiB RAM  - $565.902/month
        Dedicated-E16|E16) monthly_cost="1132" ;;  # 16 vCPU, 128 GiB RAM - $1131.804/month
        Dedicated-E32|E32) monthly_cost="2264" ;;  # 32 vCPU, 256 GiB RAM - $2263.607/month
        *)
            # Consumption plan: query Azure Pricing API for dynamic per-vCPU-hour rate
            local response=$(query_pricing_api "Azure Container Apps" "$region" "" "")
            local price_per_vcpu_hour=$(extract_price "$response" "0.043")  # Typical hourly rate
            local vcpu_hours
            case "$environment" in
                dev)     vcpu_hours="240" ;;   # 1 vCPU * 8h/day  * 30 days
                staging) vcpu_hours="960" ;;   # 2 vCPU * 16h/day * 30 days
                prod)    vcpu_hours="2880" ;;  # 4 vCPU * 24h/day * 30 days
                *)       vcpu_hours="240" ;;
            esac
            monthly_cost=$(echo "$price_per_vcpu_hour * $vcpu_hours" | bc -l | xargs printf "%.0f")
            # Add memory cost (~50% of vCPU cost)
            monthly_cost=$(echo "$monthly_cost * 1.5" | bc -l | xargs printf "%.0f")
            ;;
    esac
    
    read -r min_cost max_cost <<< $(calculate_cost_range "$monthly_cost" "$environment")
    
    echo "{\"name\":\"Container Apps Environment (${workload_profile_type})\",\"min\":$min_cost,\"max\":$max_cost}"
}

estimate_key_vault_cost() {
    local region="$1"
    local environment="$2"
    
    # Key Vault has minimal cost (~$3-10/month for secrets operations)
    local monthly_cost=5
    
    read -r min_cost max_cost <<< $(calculate_cost_range "$monthly_cost" "$environment")
    
    echo "{\"name\":\"Azure Key Vault\",\"min\":$min_cost,\"max\":$max_cost}"
}

estimate_log_analytics_cost() {
    local region="$1"
    local environment="$2"
    
    log_info "Estimating Log Analytics cost..."
    
    # Query Log Analytics pricing (Pay-as-you-go)
    local response=$(query_pricing_api "Azure Monitor" "$region" "Log Analytics" "")
    local price_per_gb=$(extract_price "$response" "2.30")
    
    # Estimate log data: Dev: 20GB, Staging: 50GB, Prod: 200GB
    local data_gb
    case "$environment" in
        dev) data_gb="20" ;;
        staging) data_gb="50" ;;
        prod) data_gb="200" ;;
        *) data_gb="20" ;;
    esac
    
    local monthly_cost=$(echo "$price_per_gb * $data_gb" | bc -l | xargs printf "%.0f")
    
    read -r min_cost max_cost <<< $(calculate_cost_range "$monthly_cost" "$environment")
    
    echo "{\"name\":\"Log Analytics Workspace\",\"min\":$min_cost,\"max\":$max_cost}"
}

estimate_virtual_network_cost() {
    local region="$1"
    local environment="$2"
    
    # Virtual Network base cost is typically free, only data transfer costs
    # Estimate data transfer: Dev: 100GB, Staging: 500GB, Prod: 2TB outbound
    local data_gb
    case "$environment" in
        dev) data_gb="100" ;;
        staging) data_gb="500" ;;
        prod) data_gb="2000" ;;
        *) data_gb="100" ;;
    esac
    
    # First 5GB free, then ~$0.087/GB for outbound data transfer
    local billable_gb=$(echo "$data_gb - 5" | bc -l)
    if (( $(echo "$billable_gb < 0" | bc -l) )); then
        billable_gb="0"
    fi
    
    local monthly_cost=$(echo "$billable_gb * 0.087" | bc -l | xargs printf "%.0f")
    
    read -r min_cost max_cost <<< $(calculate_cost_range "$monthly_cost" "$environment")
    
    echo "{\"name\":\"Virtual Network\",\"min\":$min_cost,\"max\":$max_cost}"
}

estimate_jumpbox_vm_cost() {
    local region="$1"
    local environment="$2"
    
    log_info "Estimating JumpBox VM cost..."
    
    # Query VM pricing (Standard_D4s_v3 - 4 vCPU, 16GB RAM)
    local response=$(query_pricing_api "Virtual Machines" "$region" "D4s v3" "Windows")
    local hourly_cost=$(extract_price "$response" "0.192")
    
    # Calculate monthly cost (730 hours/month)
    local monthly_cost=$(echo "$hourly_cost * 730" | bc -l | xargs printf "%.0f")
    
    # Multiply by instance count: Dev: 1, Staging: 2, Prod: 2
    local instances
    case "$environment" in
        dev) instances="1" ;;
        staging) instances="2" ;;
        prod) instances="2" ;;
        *) instances="1" ;;
    esac
    monthly_cost=$(echo "$monthly_cost * $instances" | bc -l | xargs printf "%.0f")
    
    # Add managed disk cost (~$20-50/month per disk)
    local disk_cost=$(echo "$instances * 30" | bc -l | xargs printf "%.0f")
    monthly_cost=$(echo "$monthly_cost + $disk_cost" | bc -l | xargs printf "%.0f")
    
    read -r min_cost max_cost <<< $(calculate_cost_range "$monthly_cost" "$environment")
    
    echo "{\"name\":\"JumpBox VM (VMSS)\",\"min\":$min_cost,\"max\":$max_cost}"
}

estimate_buildvm_cost() {
    local region="$1"
    local environment="$2"
    
    log_info "Estimating Build VM (VMSS) cost..."
    
    # Query VM pricing (Standard_D4s_v3 - 4 vCPU, 16GB RAM, Ubuntu Linux)
    local response=$(query_pricing_api "Virtual Machines" "$region" "D4s v3" "Linux")
    local hourly_cost=$(extract_price "$response" "0.096")
    
    # Calculate monthly cost (730 hours/month)
    local monthly_cost=$(echo "$hourly_cost * 730" | bc -l | xargs printf "%.0f")
    
    # Multiply by instance count: Dev: 1, Staging: 2, Prod: 2
    local instances
    case "$environment" in
        dev) instances="1" ;;
        staging) instances="2" ;;
        prod) instances="2" ;;
        *) instances="1" ;;
    esac
    monthly_cost=$(echo "$monthly_cost * $instances" | bc -l | xargs printf "%.0f")
    
    # Add managed disk cost (~$20-50/month per disk)
    local disk_cost=$(echo "$instances * 30" | bc -l | xargs printf "%.0f")
    monthly_cost=$(echo "$monthly_cost + $disk_cost" | bc -l | xargs printf "%.0f")
    
    read -r min_cost max_cost <<< $(calculate_cost_range "$monthly_cost" "$environment")
    
    echo "{\"name\":\"Build VM (VMSS)\",\"min\":$min_cost,\"max\":$max_cost}"
}

estimate_fabric_capacity_cost() {
    local region="$1"
    local environment="$2"
    
    log_info "Estimating Microsoft Fabric Capacity cost..."
    
    # Fabric Capacity pricing (F2 SKU for dev/staging, F4 for prod)
    local monthly_cost
    case "$environment" in
        dev) monthly_cost="1000" ;;
        staging) monthly_cost="2000" ;;
        prod) monthly_cost="4000" ;;
        *) monthly_cost="1000" ;;
    esac
    
    read -r min_cost max_cost <<< $(calculate_cost_range "$monthly_cost" "$environment")
    
    echo "{\"name\":\"Microsoft Fabric Capacity\",\"min\":$min_cost,\"max\":$max_cost}"
}

estimate_bot_service_cost() {
    local region="$1"
    local environment="$2"
    
    # Bot Service pricing (Standard tier, minimal cost for low-traffic agents)
    local monthly_cost
    case "$environment" in
        dev) monthly_cost="50" ;;
        staging) monthly_cost="150" ;;
        prod) monthly_cost="500" ;;
        *) monthly_cost="50" ;;
    esac
    
    read -r min_cost max_cost <<< $(calculate_cost_range "$monthly_cost" "$environment")
    
    echo "{\"name\":\"Azure Bot Service\",\"min\":$min_cost,\"max\":$max_cost}"
}

estimate_logic_apps_cost() {
    local region="$1"
    local environment="$2"
    
    log_info "Estimating Logic Apps cost..."
    
    # Logic Apps Standard pricing (WS1 plan)
    local response=$(query_pricing_api "Logic Apps" "$region" "Standard" "")
    local monthly_cost=$(extract_price "$response" "200")
    
    # Adjust for environment
    local multiplier
    case "$environment" in
        dev) multiplier="0.5" ;;
        staging) multiplier="1.0" ;;
        prod) multiplier="2.0" ;;
        *) multiplier="0.5" ;;
    esac
    monthly_cost=$(echo "$monthly_cost * $multiplier" | bc -l | xargs printf "%.0f")
    
    read -r min_cost max_cost <<< $(calculate_cost_range "$monthly_cost" "$environment")
    
    echo "{\"name\":\"Logic Apps Standard\",\"min\":$min_cost,\"max\":$max_cost}"
}

estimate_container_registry_cost() {
    local region="$1"
    local environment="$2"
    
    # Container Registry pricing (Standard tier for dev/staging, Premium for prod)
    local monthly_cost
    case "$environment" in
        dev) monthly_cost="20" ;;
        staging) monthly_cost="20" ;;
        prod) monthly_cost="150" ;;
        *) monthly_cost="20" ;;
    esac
    
    read -r min_cost max_cost <<< $(calculate_cost_range "$monthly_cost" "$environment")
    
    echo "{\"name\":\"Container Registry\",\"min\":$min_cost,\"max\":$max_cost}"
}

estimate_api_management_cost() {
    local region="$1"
    local environment="$2"
    
    log_info "Estimating API Management cost..."
    
    # API Management pricing (Developer tier for dev, Standard for prod)
    local monthly_cost
    case "$environment" in
        dev) monthly_cost="50" ;;
        staging) monthly_cost="700" ;;
        prod) monthly_cost="700" ;;
        *) monthly_cost="50" ;;
    esac
    
    read -r min_cost max_cost <<< $(calculate_cost_range "$monthly_cost" "$environment")
    
    echo "{\"name\":\"API Management\",\"min\":$min_cost,\"max\":$max_cost}"
}

estimate_app_configuration_cost() {
    local region="$1"
    local environment="$2"
    
    # App Configuration pricing (Standard tier, minimal cost)
    local monthly_cost=30
    
    read -r min_cost max_cost <<< $(calculate_cost_range "$monthly_cost" "$environment")
    
    echo "{\"name\":\"App Configuration\",\"min\":$min_cost,\"max\":$max_cost}"
}

estimate_firewall_cost() {
    local region="$1"
    local environment="$2"
    
    log_info "Estimating Azure Firewall cost..."
    
    # Azure Firewall pricing (Standard tier)
    local response=$(query_pricing_api "Azure Firewall" "$region" "Standard" "")
    local hourly_cost=$(extract_price "$response" "1.25")
    
    local monthly_cost=$(echo "$hourly_cost * 730" | bc -l | xargs printf "%.0f")
    
    # Add data processing cost (~$200-500/month)
    local data_cost
    case "$environment" in
        dev) data_cost="200" ;;
        staging) data_cost="300" ;;
        prod) data_cost="500" ;;
        *) data_cost="200" ;;
    esac
    monthly_cost=$(echo "$monthly_cost + $data_cost" | bc -l | xargs printf "%.0f")
    
    read -r min_cost max_cost <<< $(calculate_cost_range "$monthly_cost" "$environment")
    
    echo "{\"name\":\"Azure Firewall\",\"min\":$min_cost,\"max\":$max_cost}"
}

estimate_app_gateway_cost() {
    local region="$1"
    local environment="$2"
    
    log_info "Estimating Application Gateway cost..."
    
    # Application Gateway pricing (Standard_v2 tier)
    local response=$(query_pricing_api "Application Gateway" "$region" "Standard" "v2")
    local hourly_cost=$(extract_price "$response" "0.246")
    
    local monthly_cost=$(echo "$hourly_cost * 730" | bc -l | xargs printf "%.0f")
    
    # Add capacity unit cost (~$200-800/month)
    local capacity_cost
    case "$environment" in
        dev) capacity_cost="200" ;;
        staging) capacity_cost="400" ;;
        prod) capacity_cost="800" ;;
        *) capacity_cost="200" ;;
    esac
    monthly_cost=$(echo "$monthly_cost + $capacity_cost" | bc -l | xargs printf "%.0f")
    
    read -r min_cost max_cost <<< $(calculate_cost_range "$monthly_cost" "$environment")
    
    echo "{\"name\":\"Application Gateway\",\"min\":$min_cost,\"max\":$max_cost}"
}

################################################################################
# Main Estimation Logic
################################################################################

estimate_new_project_cost() {
    local region="$1"
    local environment="$2"
    local project_name="$3"
    
    log_info "Estimating costs for new project: $project_name (Region: $region, Environment: $environment)"
    
    local services=()
    
    # Core services for new projects
    services+=("$(estimate_ai_foundry_cost "$region" "$environment")")
    services+=("$(estimate_storage_cost "$region" "$environment")")
    services+=("$(estimate_cosmos_db_cost "$region" "$environment")")
    services+=("$(estimate_application_insights_cost "$region" "$environment")")
    services+=("$(estimate_container_apps_cost "$region" "$environment")")
    services+=("$(estimate_key_vault_cost "$region" "$environment")")
    services+=("$(estimate_virtual_network_cost "$region" "$environment")")
    
    # Calculate total
    local total_min=0
    local total_max=0
    
    for service in "${services[@]}"; do
        local min=$(echo "$service" | jq -r '.min')
        local max=$(echo "$service" | jq -r '.max')
        total_min=$((total_min + min))
        total_max=$((total_max + max))
    done
    
    # Build JSON output
    # Handle empty services array to prevent jq parse errors
    local services_json
    if [[ ${#services[@]} -eq 0 ]]; then
        services_json="[]"
    else
        services_json=$(printf '%s\n' "${services[@]}" | jq -s '.')
    fi
    
    cat << EOF
{
  "monthly_cost_min": $total_min,
  "monthly_cost_max": $total_max,
  "services": $services_json,
  "region": "$region",
  "environment": "$environment",
  "mode": "new-project",
  "project_name": "$project_name"
}
EOF
}

estimate_ailz_cost() {
    local region="$1"
    local environment="$2"
    local toggles_file="$3"
    
    log_info "Estimating costs for AI Landing Zone (Region: $region, Environment: $environment)"
    
    # Load deployment toggles
    if [[ ! -f "$toggles_file" ]]; then
        log_error "Deployment toggles file not found: $toggles_file"
        # Return valid JSON with zero costs instead of failing
        cat << EOF
{
  "monthly_cost_min": 0,
  "monthly_cost_max": 0,
  "services": [],
  "services_enabled": 0,
  "region": "$region",
  "environment": "$environment",
  "mode": "ailz",
  "error": "Deployment toggles file not found"
}
EOF
        return 1
    fi
    
    source "$toggles_file"
    
    local services=()
    local enabled_count=0
    
    # Check each toggle and estimate cost for enabled services
    if [[ "${TOGGLE_AI_FOUNDRY:-false}" == "true" ]]; then
        services+=("$(estimate_ai_foundry_cost "$region" "$environment")")
        enabled_count=$((enabled_count + 1))
    fi
    
    if [[ "${TOGGLE_STORAGE:-false}" == "true" ]]; then
        services+=("$(estimate_storage_cost "$region" "$environment" "${STORAGE_SKU_NAME:-Standard_LRS}")")
        enabled_count=$((enabled_count + 1))
    fi
    
    if [[ "${TOGGLE_COSMOS_DB:-false}" == "true" ]]; then
        services+=("$(estimate_cosmos_db_cost "$region" "$environment")")
        enabled_count=$((enabled_count + 1))
    fi
    
    if [[ "${TOGGLE_AI_SEARCH:-false}" == "true" ]]; then
        services+=("$(estimate_ai_search_cost "$region" "$environment" "${AI_SEARCH_SKU:-standard}" "${AI_SEARCH_REPLICA_COUNT:-1}" "${AI_SEARCH_PARTITION_COUNT:-1}")")
        enabled_count=$((enabled_count + 1))
    fi
    
    if [[ "${TOGGLE_APP_INSIGHTS:-false}" == "true" ]]; then
        services+=("$(estimate_application_insights_cost "$region" "$environment")")
        enabled_count=$((enabled_count + 1))
    fi
    
    if [[ "${TOGGLE_CONTAINER_APPS:-false}" == "true" ]]; then
        services+=("$(estimate_container_apps_cost "$region" "$environment" "${CONTAINER_APPS_WORKLOAD_PROFILE_TYPE:-Consumption}")")
        enabled_count=$((enabled_count + 1))
    fi
    
    if [[ "${TOGGLE_KEYVAULT:-false}" == "true" ]]; then
        services+=("$(estimate_key_vault_cost "$region" "$environment")")
        enabled_count=$((enabled_count + 1))
    fi
    
    if [[ "${TOGGLE_LOG_ANALYTICS:-false}" == "true" ]]; then
        services+=("$(estimate_log_analytics_cost "$region" "$environment")")
        enabled_count=$((enabled_count + 1))
    fi
    
    if [[ "${TOGGLE_VM:-false}" == "true" ]]; then
        services+=("$(estimate_jumpbox_vm_cost "$region" "$environment")")
        enabled_count=$((enabled_count + 1))
    fi
    
    if [[ "${TOGGLE_BUILD_VM:-false}" == "true" ]]; then
        services+=("$(estimate_buildvm_cost "$region" "$environment")")
        enabled_count=$((enabled_count + 1))
    fi
    
    if [[ "${TOGGLE_FABRIC:-false}" == "true" ]]; then
        services+=("$(estimate_fabric_capacity_cost "$region" "$environment")")
        enabled_count=$((enabled_count + 1))
    fi
    
    if [[ "${TOGGLE_BOT_SERVICE:-false}" == "true" ]]; then
        services+=("$(estimate_bot_service_cost "$region" "$environment")")
        enabled_count=$((enabled_count + 1))
    fi
    
    if [[ "${TOGGLE_LOGIC_APPS:-false}" == "true" ]]; then
        services+=("$(estimate_logic_apps_cost "$region" "$environment")")
        enabled_count=$((enabled_count + 1))
    fi
    
    if [[ "${TOGGLE_CONTAINER_REGISTRY:-false}" == "true" ]]; then
        services+=("$(estimate_container_registry_cost "$region" "$environment")")
        enabled_count=$((enabled_count + 1))
    fi
    
    if [[ "${TOGGLE_API_MANAGEMENT:-false}" == "true" ]]; then
        services+=("$(estimate_api_management_cost "$region" "$environment")")
        enabled_count=$((enabled_count + 1))
    fi
    
    if [[ "${TOGGLE_APP_CONFIG:-false}" == "true" ]]; then
        services+=("$(estimate_app_configuration_cost "$region" "$environment")")
        enabled_count=$((enabled_count + 1))
    fi
    
    if [[ "${TOGGLE_FIREWALL:-false}" == "true" ]]; then
        services+=("$(estimate_firewall_cost "$region" "$environment")")
        enabled_count=$((enabled_count + 1))
    fi
    
    if [[ "${TOGGLE_APP_GATEWAY:-false}" == "true" ]]; then
        services+=("$(estimate_app_gateway_cost "$region" "$environment")")
        enabled_count=$((enabled_count + 1))
    fi
    
    # Always include Virtual Network (required for private endpoints)
    services+=("$(estimate_virtual_network_cost "$region" "$environment")")
    enabled_count=$((enabled_count + 1))
    
    # Calculate total
    local total_min=0
    local total_max=0
    
    for service in "${services[@]}"; do
        local min=$(echo "$service" | jq -r '.min')
        local max=$(echo "$service" | jq -r '.max')
        total_min=$((total_min + min))
        total_max=$((total_max + max))
    done
    
    # Build JSON output
    # Handle empty services array to prevent jq parse errors
    local services_json
    if [[ ${#services[@]} -eq 0 ]]; then
        services_json="[]"
    else
        services_json=$(printf '%s\n' "${services[@]}" | jq -s '.')
    fi
    
    cat << EOF
{
  "monthly_cost_min": $total_min,
  "monthly_cost_max": $total_max,
  "services": $services_json,
  "services_enabled": $enabled_count,
  "region": "$region",
  "environment": "$environment",
  "mode": "ailz"
}
EOF
}

################################################################################
# Main Script
################################################################################

main() {
    local mode=""
    local region=""
    local environment=""
    local project_name=""
    local toggles_file=""
    
    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --mode)
                mode="$2"
                shift 2
                ;;
            --region)
                region="$2"
                shift 2
                ;;
            --environment)
                environment="$2"
                shift 2
                ;;
            --project-name)
                project_name="$2"
                shift 2
                ;;
            --toggles)
                toggles_file="$2"
                shift 2
                ;;
            --help)
                usage
                ;;
            *)
                log_error "Unknown argument: $1"
                usage
                ;;
        esac
    done
    
    # Validate required arguments
    if [[ -z "$mode" ]] || [[ -z "$region" ]] || [[ -z "$environment" ]]; then
        log_error "Missing required arguments"
        usage
    fi
    
    # Validate mode-specific arguments
    if [[ "$mode" == "new-project" ]] && [[ -z "$project_name" ]]; then
        log_error "Project name is required for new-project mode"
        usage
    fi
    
    if [[ "$mode" == "ailz" ]] && [[ -z "$toggles_file" ]]; then
        log_error "Toggles file is required for ailz mode"
        usage
    fi
    
    # Check for required tools
    if ! command -v curl &> /dev/null; then
        log_error "curl is required but not installed"
        # Output valid JSON error instead of exiting without output
        cat << EOF
{
  "monthly_cost_min": 0,
  "monthly_cost_max": 0,
  "services": [],
  "services_enabled": 0,
  "region": "${region:-unknown}",
  "environment": "${environment:-unknown}",
  "mode": "${mode:-unknown}",
  "error": "curl is required but not installed"
}
EOF
        exit 1
    fi
    
    if ! command -v jq &> /dev/null; then
        log_error "jq is required but not installed"
        # Output valid JSON error (without using jq since it's not available)
        echo '{"monthly_cost_min":0,"monthly_cost_max":0,"services":[],"services_enabled":0,"error":"jq is required but not installed"}'
        exit 1
    fi
    
    if ! command -v bc &> /dev/null; then
        log_error "bc is required but not installed"
        cat << EOF
{
  "monthly_cost_min": 0,
  "monthly_cost_max": 0,
  "services": [],
  "services_enabled": 0,
  "region": "${region:-unknown}",
  "environment": "${environment:-unknown}",
  "mode": "${mode:-unknown}",
  "error": "bc is required but not installed"
}
EOF
        exit 1
    fi
    
    # Execute estimation based on mode
    case "$mode" in
        new-project)
            estimate_new_project_cost "$region" "$environment" "$project_name"
            ;;
        ailz)
            estimate_ailz_cost "$region" "$environment" "$toggles_file"
            ;;
        *)
            log_error "Invalid mode: $mode (must be 'new-project' or 'ailz')"
            usage
            ;;
    esac
    
    log_success "Cost estimation completed successfully"
}

# Run main function
main "$@"
