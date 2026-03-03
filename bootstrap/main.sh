#!/bin/bash

# ==============================================================================
# GCP Enterprise Foundation Bootstrap Script (Idempotent & Resumable)
# Enforces GCP Best Practice Naming Conventions, WIF, and State-Driven Execution
# ==============================================================================

set -euo pipefail # Exit on errors, undefined variables, and pipe failures

# Ensure jq is installed for parsing the state file
command -v jq >/dev/null 2>&1 || { echo >&2 "❌ 'jq' is required but it's not installed. Please install it (e.g., brew install jq) and run again. Aborting."; exit 1; }

# ==============================================================================
# PHASE 1: STATE MANAGEMENT & INPUT GATHERING
# ==============================================================================

echo "🚀 Starting Enterprise GCP Foundation Bootstrap..."
echo "--------------------------------------------------"

# Magically find the directory where this script lives
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"

STATE_DIR="${SCRIPT_DIR}/states"
mkdir -p "$STATE_DIR"

shopt -s nullglob
EXISTING_STATES=("$STATE_DIR"/*.json)
shopt -u nullglob

STATE_FILE=""
if [[ ${#EXISTING_STATES[@]} -gt 0 ]]; then
    echo -e "\n📂 Found existing configuration states. Please select an option:"
    
    # Build a clean array of options showing only 'states/filename.json'
    OPTIONS=()
    for state_path in "${EXISTING_STATES[@]}"; do
        filename=$(basename "$state_path")
        OPTIONS+=("states/$filename")
    done
    OPTIONS+=("Start a New Deployment")

    # The native, bulletproof select menu
    select opt in "${OPTIONS[@]}"; do
        if [[ "$opt" == "Start a New Deployment" ]]; then
            echo -e "\n🆕 Proceeding with a new deployment."
            STATE_FILE=""
            break
        elif [[ -n "$opt" ]]; then
            # Extract just the filename and rebuild the absolute path for the script to read
            filename=$(basename "$opt")
            STATE_FILE="${STATE_DIR}/${filename}"
            echo -e "\n🔄 Loading state from $opt..."
            break
        else
            echo "❌ Invalid selection. Please enter a valid number."
        fi
    done
else
    echo -e "\n🆕 No existing state files found. Starting a new deployment."
fi

if [[ -n "$STATE_FILE" && -f "$STATE_FILE" ]]; then
    echo "🔄 Loading state from $STATE_FILE..."
    ORG_ID=$(jq -r '.organization_id' "$STATE_FILE")
    BILLING_ID=$(jq -r '.billing_account_id' "$STATE_FILE")
    REGION=$(jq -r '.region' "$STATE_FILE")
    GITHUB_REPO=$(jq -r '.github_repository' "$STATE_FILE")
    INSTANCE_SUFFIX=$(jq -r '.sequence_number' "$STATE_FILE")
    PROJECT_ID=$(jq -r '.resources.project_id' "$STATE_FILE")
    BUCKET_NAME=$(jq -r '.resources.state_bucket' "$STATE_FILE")
    SA_EMAIL=$(jq -r '.resources.service_account_email' "$STATE_FILE")
    SA_NAME=$(echo "$SA_EMAIL" | cut -d'@' -f1)
    WIF_POOL=$(jq -r '.resources.wif_pool' "$STATE_FILE")
    WIF_PROVIDER=$(jq -r '.resources.wif_provider' "$STATE_FILE")
    BUDGET_AMOUNT=$(jq -r '.budget_amount' "$STATE_FILE")
    UPDATE_TERRAGRUNT=$(jq -r '.update_terragrunt // "false"' "$STATE_FILE")
    CONFIG_FILE="$STATE_FILE"
    echo "✅ State loaded successfully. Resuming deployment for Project: $PROJECT_ID"
else
    echo "🆕 Starting a new deployment."
    read -p "🏢 Enter Company Name / Prefix (e.g., Company): " RAW_COMPANY_NAME
    read -p "🏢 Enter your GCP Organization ID (numeric): " ORG_ID
    read -p "💳 Enter your GCP Billing Account ID (e.g., 012345-6789AB-CDEF01): " BILLING_ID
    read -p "🌍 Enter the primary GCP Region [Default: europe-west3]: " REGION
    read -p "🐙 Enter your GitHub Repository (e.g., company-inc/gcp-infrastructure): " GITHUB_REPO
    read -p "🔢 Enter the deployment sequence number [Default: 0000]: " INSTANCE_SUFFIX
    read -p "💰 Enter the desired budget for alerting [Default: 300]: " BUDGET_AMOUNT
    read -p "🔄 Automatically update project IDs in infrastructure/test and prod? (Y/n): " RAW_UPDATE_TERRAGRUNT

    # Apply defaults
    REGION=${REGION:-europe-west3}
    INSTANCE_SUFFIX=${INSTANCE_SUFFIX:-0000}
    BUDGET_AMOUNT=${BUDGET_AMOUNT:-300}

    if [[ "$RAW_UPDATE_TERRAGRUNT" == [nN] || "$RAW_UPDATE_TERRAGRUNT" == [nN][oO] ]]; then
        UPDATE_TERRAGRUNT="false"
    else
        UPDATE_TERRAGRUNT="true"
    fi

    # Enforce Naming Conventions (GCP Cloud Foundation Toolkit Standard)
    # Lowercase, remove special characters, and truncate to 10 chars max
    COMPANY=$(echo "$RAW_COMPANY_NAME" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9' | cut -c 1-10)
    PROJECT_ID="prj-${COMPANY}-devops-${INSTANCE_SUFFIX}"
    BUCKET_NAME="bkt-${COMPANY}-devops-tfstate-${INSTANCE_SUFFIX}"
    SA_NAME="sa-cicd-tf-${INSTANCE_SUFFIX}"
    SA_EMAIL="${SA_NAME}@${PROJECT_ID}.iam.gserviceaccount.com"
    WIF_POOL="pool-${COMPANY}-gh-${INSTANCE_SUFFIX}"
    WIF_PROVIDER="prov-${COMPANY}-gh-${INSTANCE_SUFFIX}"
    CONFIG_FILE="foundation-config-${INSTANCE_SUFFIX}.json"

    # Confirmation
    echo -e "\n======================================================================"
    echo "📋 PROPOSED FOUNDATION CONFIGURATION"
    echo "======================================================================"
    echo "Inputs Received:"
    echo "  - Company:          $RAW_COMPANY_NAME"
    echo "  - Organization ID:  $ORG_ID"
    echo "  - Billing ID:       $BILLING_ID"
    echo "  - Region:           $REGION"
    echo "  - GitHub Repo:      $GITHUB_REPO"
    echo "  - Budget:           $BUDGET_AMOUNT"
    echo "  - Auto-update TG:   $UPDATE_TERRAGRUNT"
    echo "---------------------------------------------------------------------"
    echo "Resources to be Created:"
    echo "  - Project ID:       $PROJECT_ID"
    echo "  - TF State Bucket:  $BUCKET_NAME"
    echo "  - Service Account:  $SA_NAME"
    echo "  - WIF Pool:         $WIF_POOL"
    echo "  - WIF Provider:     $WIF_PROVIDER"
    echo "======================================================================"

    read -p "🤔 Proceed with generation and deployment? (y/N): " CONFIRM

    if [[ "$CONFIRM" != [yY] && "$CONFIRM" != [yY][eE][sS] ]]; then
        echo "❌ Deployment cancelled by user. Exiting."
        exit 1
    fi

    echo -e "\n💾 Saving state to $CONFIG_FILE..."
    # Get Project Number placeholder (will be real after project creation)
    cat <<EOF > "$CONFIG_FILE"
{
  "organization_id": "$ORG_ID",
  "billing_account_id": "$BILLING_ID",
  "region": "$REGION",
  "github_repository": "$GITHUB_REPO",
  "sequence_number": "$INSTANCE_SUFFIX",
  "budget_amount": "$BUDGET_AMOUNT",
  "update_terragrunt": $UPDATE_TERRAGRUNT,
  "resources": {
    "project_id": "$PROJECT_ID",
    "state_bucket": "$BUCKET_NAME",
    "service_account_email": "$SA_EMAIL",
    "wif_pool": "$WIF_POOL",
    "wif_provider": "$WIF_PROVIDER"
  }
}
EOF
fi

# ==============================================================================
# PHASE 2: IDEMPOTENT RESOURCE CREATION
# ==============================================================================

# 1. Project Creation
echo -e "\n🏗️  Checking Project: $PROJECT_ID..."
if gcloud projects describe "$PROJECT_ID" > /dev/null 2>&1; then
    echo "⏭️  Project already exists. Skipping creation."
else
    gcloud projects create "$PROJECT_ID" --organization="$ORG_ID" --name="${RAW_COMPANY_NAME} DevOps Seed ${INSTANCE_SUFFIX}"
fi
gcloud config set project "$PROJECT_ID" > /dev/null 2>&1

# Get Project Number for WIF provider string later
PROJECT_NUMBER=$(gcloud projects describe "$PROJECT_ID" --format="value(projectNumber)")

# 2. Billing Link
echo -e "\n🔗 Checking Billing Account linkage..."
# gcloud beta billing projects describe "prj-vector-devops-0000" --format="value(billingAccountName)"
CURRENT_BILLING=$(gcloud beta billing projects describe "$PROJECT_ID" --format="value(billingAccountName)" || echo "")
#CURRENT_BILLING=""
# TODO: improve
if [[ "$CURRENT_BILLING" == "billingAccounts/$BILLING_ID" ]]; then
    echo "⏭️  Billing Account is already linked. Skipping."
else
    gcloud billing projects link "$PROJECT_ID" --billing-account "$BILLING_ID" > /dev/null 2>&1
    # gcloud billing projects link "prj-vector-devops-0000" --billing-account "01CADB-4246B6-3BE8A8" > /dev/null 2>&1
    echo "✅ Billing Account successfully linked."
fi

echo -e "\n💸 Configuring $$BUDGET_AMOUNT Budget Alert for project: $PROJECT_ID..."
BUDGET_DISPLAY_NAME="budget-${PROJECT_ID}"
EXISTING_BUDGET=$(gcloud billing budgets list --billing-account="$BILLING_ID" --format="value(displayName)" --filter="displayName='${BUDGET_DISPLAY_NAME}'" || echo "")

if [[ "$EXISTING_BUDGET" == "$BUDGET_DISPLAY_NAME" ]]; then
    echo "⏭️  Budget '${BUDGET_DISPLAY_NAME}' already exists. Skipping."
else
    gcloud billing budgets create \
      --billing-account="$BILLING_ID" \
      --display-name="${BUDGET_DISPLAY_NAME}" \
      --budget-amount="$BUDGET_AMOUNT" \
      --filter-projects="projects/$PROJECT_ID" \
      --threshold-rule=percent=0.5 \
      --threshold-rule=percent=0.9 \
      --threshold-rule=percent=1.0 > /dev/null 2>&1
    echo "✅ $BUDGET_AMOUNT Budget created. Alerts set for 50%, 90%, and 100% threshold."
fi

# 3. Enable APIs
echo -e "\n🔌 Enabling required GCP APIs..."
gcloud services enable \
  cloudresourcemanager.googleapis.com \
  iam.googleapis.com \
  iamcredentials.googleapis.com \
  storage-api.googleapis.com \
  storage-component.googleapis.com \
  cloudbilling.googleapis.com \
  billingbudgets.googleapis.com \
  --project="$PROJECT_ID"

echo -e "\n======================================================================"
echo "⏳ VERIFY API PROPAGATION"
echo "======================================================================"
echo "Google's backend systems can take up to 5 minutes to fully propagate APIs."
echo "Verify they are active here: 👉 https://console.cloud.google.com/apis/dashboard?project=$PROJECT_ID"
echo "======================================================================"
read -p "Press [ENTER] only AFTER you confirm the APIs are active... "

# 4. GCS State Bucket
echo -e "\n🪣  Checking Terraform State Bucket: gs://$BUCKET_NAME..."
if gcloud storage buckets describe "gs://$BUCKET_NAME" > /dev/null 2>&1; then
    echo "⏭️  Bucket already exists. Skipping creation."
else
    gcloud storage buckets create "gs://$BUCKET_NAME" --project="$PROJECT_ID" --location="$REGION" --uniform-bucket-level-access
    gcloud storage buckets update "gs://$BUCKET_NAME" --versioning
    
    cat <<EOF > /tmp/lifecycle.json
{
  "rule": [
    {
      "action": { "type": "Delete" },
      "condition": { "daysSinceNoncurrentTime": 30 }
    }
  ]
}
EOF
    gcloud storage buckets update "gs://$BUCKET_NAME" --lifecycle-file=/tmp/lifecycle.json
    rm /tmp/lifecycle.json
    echo "✅ Bucket created with object versioning and 30-day lifecycle rule."
fi

# 5. Service Account
echo -e "\n🤖 Checking Service Account: $SA_EMAIL..."
if gcloud iam service-accounts describe "$SA_EMAIL" --project="$PROJECT_ID" > /dev/null 2>&1; then
    echo "⏭️  Service Account already exists. Skipping creation."
else
    gcloud iam service-accounts create "$SA_NAME" --description="Terraform CI/CD SA" --display-name="Terraform CI/CD SA" --project="$PROJECT_ID"
fi

# 6. IAM Binding (Idempotent by nature, but we re-apply to ensure state matches)
echo -e "\n🔐 Ensuring IAM roles at the Organization level..."
ROLES=(
  "roles/resourcemanager.projectCreator"
  "roles/resourcemanager.organizationAdmin"
  "roles/resourcemanager.folderAdmin"
  "roles/billing.user"
  "roles/compute.xpnAdmin"
  "roles/compute.networkAdmin"
  "roles/iam.securityAdmin"
)

for role in "${ROLES[@]}"; do
    echo "   -> Assigning $role..."
    gcloud organizations add-iam-policy-binding "$ORG_ID" \
      --member="serviceAccount:$SA_EMAIL" \
      --role="$role" \
      --condition=None \
      --quiet > /dev/null
done

echo "✅ IAM roles verified."

# 7. WIF Pool
echo -e "\n🛡️  Checking Workload Identity Pool: $WIF_POOL..."
if gcloud iam workload-identity-pools describe "$WIF_POOL" --project="$PROJECT_ID" --location="global" > /dev/null 2>&1; then
    echo "⏭️  WIF Pool already exists. Skipping."
else
    gcloud iam workload-identity-pools create "$WIF_POOL" --project="$PROJECT_ID" --location="global" --display-name="GitHub Actions Pool"
fi

# 8. WIF Provider
echo -e "\n🛡️  Checking Workload Identity Provider: $WIF_PROVIDER..."
if gcloud iam workload-identity-pools providers describe "$WIF_PROVIDER" --project="$PROJECT_ID" --location="global" --workload-identity-pool="$WIF_POOL" > /dev/null 2>&1; then
    echo "⏭️  WIF Provider already exists. Skipping."
else
    gcloud iam workload-identity-pools providers create-oidc "$WIF_PROVIDER" \
      --project="$PROJECT_ID" \
      --location="global" \
      --workload-identity-pool="$WIF_POOL" \
      --display-name="GitHub Provider" \
      --attribute-mapping="google.subject=assertion.sub,attribute.repository_owner=assertion.repository_owner,attribute.repository=assertion.repository" \
      --issuer-uri="https://token.actions.githubusercontent.com" \
      --attribute-condition="assertion.repository == '$GITHUB_REPO'"
fi

# 9. WIF Service Account Binding
echo "   -> Ensuring GitHub repository ($GITHUB_REPO) binding to Service Account..."
gcloud iam service-accounts add-iam-policy-binding "$SA_EMAIL" \
  --project="$PROJECT_ID" \
  --role="roles/iam.workloadIdentityUser" \
  --member="principalSet://iam.googleapis.com/projects/${PROJECT_NUMBER}/locations/global/workloadIdentityPools/${WIF_POOL}/attribute.repository/${GITHUB_REPO}" \
  --quiet > /dev/null

# Final Config Update with accurate full WIF Provider Name
WIF_FULL_PROVIDER_NAME="projects/${PROJECT_NUMBER}/locations/global/workloadIdentityPools/${WIF_POOL}/providers/${WIF_PROVIDER}"
jq --arg wif "$WIF_FULL_PROVIDER_NAME" '.resources.wif_full_provider_name = $wif' "$CONFIG_FILE" > tmp.$$.json && mv tmp.$$.json "$CONFIG_FILE"

# ==============================================================================
# PHASE 3: TERRAGRUNT CONFIGURATION UPDATE
# ==============================================================================
if [[ "$UPDATE_TERRAGRUNT" == "true" ]]; then
    echo -e "\n📝 Adjusting terragrunt.hcl files for test and prod environments..."
    
    TEST_PROJECT_ID="prj-${COMPANY}-test-${INSTANCE_SUFFIX}"
    PROD_PROJECT_ID="prj-${COMPANY}-prod-${INSTANCE_SUFFIX}"
    
    TG_TEST_FILE="${SCRIPT_DIR}/../infrastructure/test/terragrunt.hcl"
    TG_PROD_FILE="${SCRIPT_DIR}/../infrastructure/prod/terragrunt.hcl"
    
    if [[ -f "$TG_TEST_FILE" ]]; then
        sed -i.bak -e "s/project_id\\s*=\\s*\".*\"/project_id   = \"$TEST_PROJECT_ID\"/" "$TG_TEST_FILE"
        rm -f "${TG_TEST_FILE}.bak"
        echo "   -> Updated project_id in test/terragrunt.hcl to $TEST_PROJECT_ID"
    else
        echo "   -> Skipping test: $TG_TEST_FILE not found"
    fi
    
    if [[ -f "$TG_PROD_FILE" ]]; then
        sed -i.bak -e "s/project_id\\s*=\\s*\".*\"/project_id   = \"$PROD_PROJECT_ID\"/" "$TG_PROD_FILE"
        rm -f "${TG_PROD_FILE}.bak"
        echo "   -> Updated project_id in prod/terragrunt.hcl to $PROD_PROJECT_ID"
    else
        echo "   -> Skipping prod: $TG_PROD_FILE not found"
    fi
    echo "✅ Terragrunt configurations updated."
fi

# ==============================================================================
# PHASE 4: SUMMARY
# ==============================================================================
echo -e "\n🎉 ===================================================================="
echo "🎉 DEVOPS FOUNDATION BOOTSTRAP COMPLETE! "
echo "🎉 ===================================================================="
echo "All configurations have been saved locally to: $CONFIG_FILE"
echo ""
echo "🚀 NEXT STEPS:"
echo "Push your terraform code to GitHub. Your pipeline will automatically parse"
echo "the state file to authenticate and execute the Infrastructure as Code."
echo "========================================================================"
