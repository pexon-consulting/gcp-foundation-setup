# 🏗️ Enterprise Infrastructure (Terragrunt & OpenTofu)

> **The directory governing the core Infrastructure as Code (IaC) for your Google Cloud Platform architecture.**

We utilize **OpenTofu** as the underlying execution engine, seamlessly orchestrated by **Terragrunt** to keep our configurations immaculately DRY (Don't Repeat Yourself) whilst dynamically managing remote states.

## 📂 Directory Structure

Our infrastructure logic strategically avoids boilerplate duplication by employing a standardized multi-environment architecture:

```text
infrastructure/
├── _modules/                # Reusable OpenTofu modules
│   └── gcp/                 # Cloud-specific submodules
│       └── vpc/             # VPC Networking Module
├── test/                    # Live Test Environment
│   └── vpc/
│       └── terragrunt.hcl   # Terragrunt Inputs for Test VPC
├── prod/                    # Live Prod Environment
│   └── vpc/
│       └── terragrunt.hcl   # Terragrunt Inputs for Prod VPC
└── root.hcl                 # The Root Configuration (Dynamically generates state & providers)
```

---

## 🛠️ Prerequisites for Local Execution

To run deployments or plans locally, install the following:

1. **[OpenTofu](https://opentofu.org/docs/intro/install/) (`1.11.5`)**
2. **[Terragrunt](https://terragrunt.gruntwork.io/docs/getting-started/install/) (`1.0.0`)**
3. **[gcloud CLI](https://cloud.google.com/sdk/docs/install)**

### Local Authentication

Terragrunt dynamically resolves the remote GCS state bucket via your environment variables. You **must** export the `STATE_BUCKET` variable locally prior to running commands (found inside `bootstrap/states/foundation-config-*.json`).

**Bash/Zsh Example:**

```bash
# 1. Authenticate with Google Cloud
gcloud auth application-default login

# 2. Export the State Bucket
export STATE_BUCKET="bkt-company-devops-tfstate-0000"
```

---

## 🚀 Execution Commands

Navigate into the environment layer you wish to process (e.g., `infrastructure/test/vpc`) and run:

- 🧹 **Format Code:** `terragrunt hcl fmt`
- 🔌 **Initialize:** `terragrunt init`
- 🔎 **Plan:** `terragrunt plan`
- 🚢 **Apply:** `terragrunt apply`

_Note: The CI/CD pipeline implicitly exports necessary `STATE_BUCKET` variables directly via GitHub Actions utilizing the initialization JSON outputs._
