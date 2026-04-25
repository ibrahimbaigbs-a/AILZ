#!/bin/bash
# ============================================================================
# Azure Resource Provider Registration Script
# ============================================================================
# Description: Idempotent script to register all required Azure resource 
#              providers for AI Landing Zone deployment phases.
#
# Usage: ./register-resource-providers.sh [OPTIONS]
#
# Options:
#   --phase-1       Register providers for Phase 1 (Core Infrastructure)
#   --phase-2       Register providers for Phase 2 (AI/Data Platform)
#   --phase-3       Register providers for Phase 3 (Management & Bastion)
#   --phase-4       Register providers for Phase 4 (Network Security)
#   --phase-5       Register providers for Phase 5 (Application Gateway)
#   --phase-6       Register providers for Phase 6 (Optional Services)
#   --all           Register providers for all phases
#   --check-only    Only check status, don't register
#   --wait          Wait for registration to complete (default: true)
#   --timeout       Timeout in seconds for registration wait (default: 600)
#   --help          Show this help message
#
# Best Practices Applied:
#   - Idempotent: Safe to run multiple times
#   - Parallel registration: Registers multiple providers concurrently
#   - Status checking: Skips already registered providers
#   - Wait for completion: Ensures providers are ready before deployment
#   - Phase-aware: Only registers providers needed for selected phases
#
# Microsoft Documentation:
#   https://learn.microsoft.com/en-us/azure/azure-resource-manager/management/resource-providers-and-types
# ============================================================================

set -euo pipefail

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default values
PHASE_1=false
PHASE_2=false
PHASE_3=false
PHASE_4=false
PHASE_5=false
PHASE_6=false
CHECK_ONLY=false
WAIT_FOR_REGISTRATION=true
TIMEOUT_SECONDS=600

# Global counters for provider status (avoids stdout pollution)
GLOBAL_REGISTERED=0
GLOBAL_REGISTERING=0
GLOBAL_NOT_REGISTERED=0
GLOBAL_NEEDS_REGISTRATION=0
GLOBAL_FAILED_PROVIDERS=()

# ============================================================================
# Resource Provider Definitions by Phase
# ============================================================================
# These are the Azure resource providers required for each deployment phase.
# Providers are grouped by phase to enable selective registration.

# Phase 1: Core Infrastructure
# - Virtual Network, Storage, Key Vault, Log Analytics, AI Search, Monitoring
PHASE_1_PROVIDERS=(
  "Microsoft.Network"
  "Microsoft.Storage"
  "Microsoft.KeyVault"
  "Microsoft.OperationalInsights"
  "Microsoft.Search"
  "Microsoft.Insights"
  "Microsoft.Security"
  "Microsoft.AlertsManagement"
  "Microsoft.Authorization"
  "Microsoft.Resources"
  "Microsoft.ManagedIdentity"
)

# Phase 2: AI/Data Platform
# - AI Foundry, Cognitive Services, Cosmos DB, Container Apps, Container Registry
PHASE_2_PROVIDERS=(
  "Microsoft.CognitiveServices"
  "Microsoft.MachineLearningServices"
  "Microsoft.DocumentDB"
  "Microsoft.ContainerRegistry"
  "Microsoft.App"
  "Microsoft.AppConfiguration"
  "Microsoft.Bing"
)

# Phase 3: Management & Bastion
# - Virtual Machines, VMSS, Bastion, Azure Update Manager
PHASE_3_PROVIDERS=(
  "Microsoft.Compute"
  "Microsoft.Maintenance"
  "Microsoft.GuestConfiguration"
  "Microsoft.HybridCompute"
)

# Phase 4: Network Security
# - Azure Firewall, Firewall Policy, Route Tables
# Note: Microsoft.Network already in Phase 1 - empty array is intentional
PHASE_4_PROVIDERS=()

# Phase 5: Application Gateway
# - Application Gateway, WAF Policy
# Note: Microsoft.Network already in Phase 1 - empty array is intentional
PHASE_5_PROVIDERS=()

# Phase 6: Optional Services
# - API Management, Bot Service, Logic Apps, Fabric
PHASE_6_PROVIDERS=(
  "Microsoft.ApiManagement"
  "Microsoft.BotService"
  "Microsoft.Web"
  "Microsoft.Logic"
  "Microsoft.Fabric"
  "Microsoft.PowerPlatform"
)

# ============================================================================
# Helper Functions
# ============================================================================

print_header() {
  echo ""
  echo -e "${BLUE}═══════════════════════════════════════════════════════════════${NC}"
  echo -e "${BLUE}  $1${NC}"
  echo -e "${BLUE}═══════════════════════════════════════════════════════════════${NC}"
  echo ""
}

print_success() {
  echo -e "  ${GREEN}✅${NC} $1"
}

print_warning() {
  echo -e "  ${YELLOW}⚠️${NC} $1"
}

print_error() {
  echo -e "  ${RED}❌${NC} $1"
}

print_info() {
  echo -e "  ${BLUE}ℹ️${NC} $1"
}

show_help() {
  head -40 "$0" | tail -35
  exit 0
}

# ============================================================================
# Parse Command Line Arguments
# ============================================================================

parse_arguments() {
  while [[ $# -gt 0 ]]; do
    case $1 in
      --phase-1)
        PHASE_1=true
        shift
        ;;
      --phase-2)
        PHASE_2=true
        shift
        ;;
      --phase-3)
        PHASE_3=true
        shift
        ;;
      --phase-4)
        PHASE_4=true
        shift
        ;;
      --phase-5)
        PHASE_5=true
        shift
        ;;
      --phase-6)
        PHASE_6=true
        shift
        ;;
      --all)
        PHASE_1=true
        PHASE_2=true
        PHASE_3=true
        PHASE_4=true
        PHASE_5=true
        PHASE_6=true
        shift
        ;;
      --check-only)
        CHECK_ONLY=true
        shift
        ;;
      --wait)
        WAIT_FOR_REGISTRATION=true
        shift
        ;;
      --no-wait)
        WAIT_FOR_REGISTRATION=false
        shift
        ;;
      --timeout)
        TIMEOUT_SECONDS="$2"
        shift 2
        ;;
      --help|-h)
        show_help
        ;;
      *)
        echo "Unknown option: $1"
        echo "Use --help for usage information"
        exit 1
        ;;
    esac
  done
}

# ============================================================================
# Build Provider List Based on Selected Phases
# ============================================================================

build_provider_list() {
  local providers=()
  
  if [ "$PHASE_1" = true ]; then
    if [ ${#PHASE_1_PROVIDERS[@]} -gt 0 ]; then
      providers+=("${PHASE_1_PROVIDERS[@]}")
    fi
    print_info "Phase 1 (Core Infrastructure): ${#PHASE_1_PROVIDERS[@]} providers"
  fi
  
  if [ "$PHASE_2" = true ]; then
    if [ ${#PHASE_2_PROVIDERS[@]} -gt 0 ]; then
      providers+=("${PHASE_2_PROVIDERS[@]}")
    fi
    print_info "Phase 2 (AI/Data Platform): ${#PHASE_2_PROVIDERS[@]} providers"
  fi
  
  if [ "$PHASE_3" = true ]; then
    if [ ${#PHASE_3_PROVIDERS[@]} -gt 0 ]; then
      providers+=("${PHASE_3_PROVIDERS[@]}")
    fi
    print_info "Phase 3 (Management & Bastion): ${#PHASE_3_PROVIDERS[@]} providers"
  fi
  
  if [ "$PHASE_4" = true ]; then
    # Phase 4 uses Microsoft.Network from Phase 1 - no additional providers
    print_info "Phase 4 (Network Security): Uses providers from Phase 1"
  fi
  
  if [ "$PHASE_5" = true ]; then
    # Phase 5 uses Microsoft.Network from Phase 1 - no additional providers
    print_info "Phase 5 (Application Gateway): Uses providers from Phase 1"
  fi
  
  if [ "$PHASE_6" = true ]; then
    if [ ${#PHASE_6_PROVIDERS[@]} -gt 0 ]; then
      providers+=("${PHASE_6_PROVIDERS[@]}")
    fi
    print_info "Phase 6 (Optional Services): ${#PHASE_6_PROVIDERS[@]} providers"
  fi
  
  # Remove duplicates and sort - handle empty array case
  if [ ${#providers[@]} -gt 0 ]; then
    printf '%s\n' "${providers[@]}" | sort -u
  fi
}

# ============================================================================
# Check Provider Registration Status
# ============================================================================

get_provider_status() {
  local provider="$1"
  az provider show --namespace "$provider" --query "registrationState" -o tsv 2>/dev/null || echo "NotRegistered"
}

check_all_providers() {
  local providers=("$@")
  
  # Reset global counters
  GLOBAL_REGISTERED=0
  GLOBAL_REGISTERING=0
  GLOBAL_NOT_REGISTERED=0
  
  echo ""
  echo "Provider Registration Status:"
  echo "─────────────────────────────────────────────────────────────────"
  printf "%-45s %s\n" "Provider" "Status"
  echo "─────────────────────────────────────────────────────────────────"
  
  for provider in "${providers[@]}"; do
    local status
    status=$(get_provider_status "$provider")
    
    case "$status" in
      "Registered")
        printf "%-45s ${GREEN}%s${NC}\n" "$provider" "$status"
        ((GLOBAL_REGISTERED++)) || true
        ;;
      "Registering")
        printf "%-45s ${YELLOW}%s${NC}\n" "$provider" "$status"
        ((GLOBAL_REGISTERING++)) || true
        ;;
      *)
        printf "%-45s ${RED}%s${NC}\n" "$provider" "$status"
        ((GLOBAL_NOT_REGISTERED++)) || true
        ;;
    esac
  done
  
  echo "─────────────────────────────────────────────────────────────────"
  echo ""
  echo "Summary:"
  print_success "Registered: $GLOBAL_REGISTERED"
  if [ "$GLOBAL_REGISTERING" -gt 0 ]; then
    print_warning "Registering: $GLOBAL_REGISTERING"
  fi
  if [ "$GLOBAL_NOT_REGISTERED" -gt 0 ]; then
    print_warning "Not Registered: $GLOBAL_NOT_REGISTERED"
  fi
  
  # Set global counter for callers (avoids stdout pollution)
  GLOBAL_NEEDS_REGISTRATION=$((GLOBAL_REGISTERING + GLOBAL_NOT_REGISTERED))
}

# ============================================================================
# Register Resource Providers
# ============================================================================

register_provider() {
  local provider="$1"
  local status
  status=$(get_provider_status "$provider")
  
  if [ "$status" = "Registered" ]; then
    print_success "$provider (already registered)"
    return 0
  fi
  
  if [ "$status" = "Registering" ]; then
    print_warning "$provider (registration in progress)"
    return 0
  fi
  
  print_info "Registering $provider..."
  if az provider register --namespace "$provider" --wait 2>/dev/null; then
    print_success "$provider (registered)"
    return 0
  else
    print_error "$provider (registration failed)"
    return 1
  fi
}

register_providers_parallel() {
  local providers=("$@")
  local pids=()
  local pid_to_provider=()
  local failed=0
  
  # Reset failed providers list
  GLOBAL_FAILED_PROVIDERS=()
  
  print_header "Registering Resource Providers"
  
  # Start registration for all providers in parallel
  for provider in "${providers[@]}"; do
    local status
    status=$(get_provider_status "$provider")
    
    if [ "$status" = "Registered" ]; then
      print_success "$provider (already registered)"
      continue
    fi
    
    if [ "$status" = "Registering" ]; then
      print_warning "$provider (registration in progress)"
      continue
    fi
    
    # Register without --wait flag for parallel execution
    print_info "Starting registration: $provider"
    az provider register --namespace "$provider" 2>/dev/null &
    local pid=$!
    pids+=($pid)
    pid_to_provider+=($provider)
  done
  
  # Wait for all background registration commands to complete
  if [ ${#pids[@]} -gt 0 ]; then
    echo ""
    print_info "Waiting for ${#pids[@]} registration command(s) to complete..."
    local idx=0
    for pid in "${pids[@]}"; do
      local provider_name="${pid_to_provider[$idx]}"
      if ! wait "$pid" 2>/dev/null; then
        ((failed++)) || true
        GLOBAL_FAILED_PROVIDERS+=("$provider_name")
        print_error "Failed to register: $provider_name"
      fi
      ((idx++)) || true
    done
    
    if [ $failed -gt 0 ]; then
      echo ""
      print_warning "$failed provider(s) failed to register:"
      for fp in "${GLOBAL_FAILED_PROVIDERS[@]}"; do
        echo "    - $fp"
      done
    fi
  else
    print_success "All providers already registered or registering - no action needed"
  fi
  
  return $failed
}

# ============================================================================
# Wait for Provider Registration to Complete
# ============================================================================

wait_for_registration() {
  local providers=("$@")
  local start_time
  start_time=$(date +%s)
  local all_registered=false
  
  print_header "Waiting for Provider Registration"
  print_info "Timeout: ${TIMEOUT_SECONDS} seconds"
  echo ""
  
  while [ "$all_registered" = false ]; do
    local current_time
    current_time=$(date +%s)
    local elapsed=$((current_time - start_time))
    
    if [ $elapsed -ge "$TIMEOUT_SECONDS" ]; then
      print_error "Timeout reached after ${TIMEOUT_SECONDS} seconds"
      return 1
    fi
    
    all_registered=true
    local pending=0
    
    for provider in "${providers[@]}"; do
      local status
      status=$(get_provider_status "$provider")
      
      if [ "$status" != "Registered" ]; then
        all_registered=false
        ((pending++))
      fi
    done
    
    if [ "$all_registered" = false ]; then
      echo -ne "\r  ⏳ Waiting for $pending provider(s) to complete registration... (${elapsed}s elapsed)    "
      sleep 10
    fi
  done
  
  echo ""
  print_success "All providers registered successfully!"
  return 0
}

# ============================================================================
# Main Execution
# ============================================================================

main() {
  parse_arguments "$@"
  
  # Check if at least one phase is selected
  if [ "$PHASE_1" = false ] && [ "$PHASE_2" = false ] && [ "$PHASE_3" = false ] && \
     [ "$PHASE_4" = false ] && [ "$PHASE_5" = false ] && [ "$PHASE_6" = false ]; then
    echo "Error: No phases selected. Use --phase-1, --phase-2, etc., or --all"
    echo "Use --help for usage information"
    exit 1
  fi
  
  print_header "Azure Resource Provider Registration"
  
  # Verify Azure CLI is logged in
  print_info "Verifying Azure CLI authentication..."
  if ! az account show &>/dev/null; then
    print_error "Not logged in to Azure CLI. Please run 'az login' first."
    exit 1
  fi
  
  local subscription_name
  subscription_name=$(az account show --query "name" -o tsv)
  local subscription_id
  subscription_id=$(az account show --query "id" -o tsv)
  print_success "Subscription: $subscription_name (${subscription_id:0:8}...)"
  echo ""
  
  # Build provider list based on selected phases
  print_info "Building provider list for selected phases..."
  mapfile -t PROVIDERS < <(build_provider_list)
  
  # Handle case where no providers are needed (e.g., only Phase 4/5 selected)
  if [ ${#PROVIDERS[@]} -eq 0 ]; then
    echo ""
    print_warning "No providers to register for selected phases"
    print_info "Phase 4 and Phase 5 use providers from Phase 1 (Microsoft.Network)"
    print_info "Please also select Phase 1 to ensure required providers are registered"
    exit 0
  fi
  
  echo ""
  print_info "Total unique providers to check: ${#PROVIDERS[@]}"
  
  # Check current status (populates GLOBAL_NEEDS_REGISTRATION)
  print_header "Checking Provider Registration Status"
  check_all_providers "${PROVIDERS[@]}"
  
  if [ "$CHECK_ONLY" = true ]; then
    echo ""
    print_info "Check-only mode: No registration attempted"
    if [ "$GLOBAL_NEEDS_REGISTRATION" -gt 0 ]; then
      print_warning "$GLOBAL_NEEDS_REGISTRATION provider(s) need registration"
      exit 1
    else
      print_success "All providers already registered"
      exit 0
    fi
  fi
  
  # Register providers if needed
  if [ "$GLOBAL_NEEDS_REGISTRATION" -gt 0 ]; then
    print_info "$GLOBAL_NEEDS_REGISTRATION provider(s) need registration..."
    
    if ! register_providers_parallel "${PROVIDERS[@]}"; then
      print_warning "Some providers failed to register - deployment may still succeed"
      # Don't exit here - let wait_for_registration handle the final check
    fi
    
    # Wait for registration to complete if requested
    if [ "$WAIT_FOR_REGISTRATION" = true ]; then
      if ! wait_for_registration "${PROVIDERS[@]}"; then
        print_warning "Registration wait timed out - some providers may still be registering"
        # Don't exit with error - Azure will continue registration in background
      fi
    fi
  else
    print_success "All providers already registered - no action needed"
  fi
  
  # Final status check
  print_header "Final Provider Status"
  check_all_providers "${PROVIDERS[@]}"
  
  echo ""
  if [ "$GLOBAL_NOT_REGISTERED" -gt 0 ]; then
    print_warning "$GLOBAL_NOT_REGISTERED provider(s) still not registered"
    print_info "Azure will continue registration in background. Deployment will proceed."
  else
    print_success "Resource provider registration complete!"
  fi
  echo ""
}

# Run main function
main "$@"
