# 🏗️ Enterprise GCP Foundation & IaC Bootstrap Playbook

<p align="center">
  <img src="https://img.shields.io/badge/GoogleCloud-%234285F4.svg?style=for-the-badge&logo=google-cloud&logoColor=white" alt="Google Cloud"/>
  <img src="https://img.shields.io/badge/OpenTofu-%23FFDA18.svg?style=for-the-badge&logo=opentofu&logoColor=black" alt="OpenTofu"/>
  <img src="https://img.shields.io/badge/Terragrunt-%23844FBA.svg?style=for-the-badge&logo=terragrunt&logoColor=white" alt="Terragrunt"/>
  <img src="https://img.shields.io/badge/github%20actions-%232671E5.svg?style=for-the-badge&logo=githubactions&logoColor=white" alt="GitHub Actions"/>
</p>

> **The ultimate architectural blueprint and step-by-step implementation guide for bootstrapping a highly scalable, secure Google Cloud Platform (GCP) environment using OpenTofu and Terragrunt.**

---

## 📋 Table of Contents

1. [Prerequisites](#-prerequisites)
2. [Architecture Overview](#-architecture-overview)
3. [Phase 1: Identity, Organization, and Billing (Manual)](#-phase-1-identity-organization-and-billing-manual)
4. [Phase 2: Setting Up GitHub](#-phase-2-setting-up-github)
5. [Phase 3: The Bootstrap "Seed" Environment](#-phase-3-the-bootstrap-seed-environment-manualcli)
6. [Phase 4: Repository & Infrastructure Architecture (IaC)](#-phase-4-repository--infrastructure-architecture-iac)

---

## 📋 Prerequisites

Ensure you have the following ready before you begin:

- **Account:** A Google Workspace or Cloud Identity Account.
- **Organization:** A GitHub account to create an organization or an already configured GitHub organization.
- **Tools Installed:**
  - [gcloud CLI](https://docs.cloud.google.com/sdk/docs/install-sdk)
  - [jq](https://jqlang.org/download/)

---

## 🏛️ Architecture Overview

Our foundation utilizes **Workload Identity Federation (WIF)** to achieve a **keyless, zero-trust CI/CD pipeline**. This removes the need for long-lived, static JSON credentials.

```mermaid
sequenceDiagram
    participant GitHub as GitHub Actions
    participant GCP as GCP WIF Provider
    participant IAM as GCP IAM (Service Account)
    participant TF as Terraform State (GCS)

    GitHub->>GCP: 1. Send GitHub OIDC Token
    GCP-->>GitHub: 2. Validate Token & Return GCP Access Token
    GitHub->>IAM: 3. Impersonate Terraform Service Account
    IAM-->>GitHub: 4. Grant Temporary Credentials
    GitHub->>TF: 5. Execute Infrastructure Deployment (OpenTofu)
```

---

## 🏢 Phase 1: Identity, Organization, and Billing (Manual)

Before writing any code, we must establish the core identity and billing trust boundaries. **Do not skip these steps or try to automate them immediately.**

### 1. Establish Cloud Identity (The "Organization" Node)

You cannot simply "create" an Organization in GCP. An Organization is tied to a verified web domain via Google Workspace or Cloud Identity.

- **Action:** Go to [Google Cloud Identity](https://cloud.google.com/identity) and sign up using the primary company domain (e.g., `company.com`).
- **Gotcha:** You _must_ have access to the domain's DNS records to verify ownership (via TXT record).
- **Result:** Once verified, GCP automatically generates the **Organization Node** (`organizations/1234567890`).

### 2. Set Up the Super Admin Account

- **Action:** Create a dedicated Super Admin account (e.g., `gcp-superadmin@company.com`).
- **Action:** Go to **IAM & Admin > IAM** (_ensure the **Organization** is selected in the top left corner_)
  - Click **Grant access** and under **New principals** enter the email of the Super Admin account.
  - Under **Select a role** assign:
    - **Organization Administrator** (`roles/resourcemanager.organizationAdmin`) - Allows assigning IAM permissions to the Terraform Service Account.
    - **Project Creator** (`roles/resourcemanager.projectCreator`) - Specifically unlocks the `gcloud projects create` command.
- **Action:** Go to **Billing > Account Management**, select the active billing account.
  - Assign the following roles to the Super Admin:
    - **Billing Account User** (`roles/billing.user`) - Allows executing `gcloud billing projects link`.
    - **Billing Account Costs Manager** (`roles/billing.costsManager`) - Allows setting budget alerts.
- **Security Mandatory:** Enforce Multi-Factor Authentication (MFA/2FA) on this account immediately.

### 3. Configure Billing and the Credit Card

- **Action:** Log into the GCP Console with the Super Admin account. Navigate to **Billing**.
- **Action:** Create a new Billing Account and enter the credit card or invoice details.
- **Action:** Link the new Billing Account to your Organization.
- **Pro-Tip:** Immediately set up a **Billing Alert/Budget**. Set thresholds at 50%, 90%, and 100% to prevent unexpected charges.

---

## 🐙 Phase 2: Setting Up GitHub

### 1. Organization and Repository Creation

If your company does not already have a GitHub Organization, you will need to create one.

1. Go to [github.com/organizations/plan](https://github.com/organizations/plan).
2. Choose your plan, name your organization (e.g., `company-inc`).
3. Inside your Organization, click **New Repository**.
   - **Name:** `gcp-infrastructure`
   - **Visibility:** Set to **Private** (Crucial).
   - Do _not_ initialize with a README, `.gitignore`, or license.
   - Click **Create repository**.

### 2. Verify Repository Admin Access

1. Navigate to your repository's **Settings** tab.
2. Click on **Collaborators and teams** in the left sidebar.
3. Verify that your user account has the `Admin` role.

### 3. Configure GitHub Environments (The Approval Gate)

We use GitHub Environments to enforce a manual approval gate before any code touches Production.

1. **Create the Test Environment:**
   - Go to **Settings** > **Environments** > **New environment**.
   - Name it exactly: `test` and save protection rules.
2. **Create the Production Environment:**
   - Go to **Environments** > **New environment**.
   - Name it exactly: `prod`.
   - Check the box for **Required reviewers** and select appropriate reviewers.
   - Click **Save protection rules**.

---

## 🌱 Phase 3: The Bootstrap "Seed" Environment (Manual/CLI)

We need a place to store our Terraform state and manage our CI/CD service accounts before Terraform can manage _itself_. We call this the **Seed Project**.

👉 **Full instructions here:** [Bootstrap Guide](./bootstrap/README.md)

### Quick Start

1. **Authenticate:**
   ```bash
   gcloud auth login
   ```
2. **Execute Script:**
   ```bash
   bash ./bootstrap/main.sh
   ```
3. Follow the instructions. A `foundation-config-0000.json` config file will be generated for your CI/CD pipeline.

---

## 🚀 Phase 4: Repository & Infrastructure Architecture (IaC)

Once the bootstrap environment is established, all Infrastructure as Code relies on **OpenTofu** and **Terragrunt**. All logic is in the `/infrastructure` directory.

👉 **Continue here:** [Infrastructure Architecture Guide](./infrastructure/README.md)
