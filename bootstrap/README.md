# 🌱 GCP Enterprise Foundation Bootstrap

> **An idempotent, state-driven initialization tool stringently designed to set up a secure, best-practice Google Cloud Platform (GCP) foundation for IaC and CI/CD pipelines.**

---

## 📋 Overview

The `main.sh` script automates the creation of the "Seed" environment. It handles:

- **Project Creation:** Provisions a dedicated DevOps/Seed project using GCP Cloud Foundation Toolkit naming conventions.
- **Billing Integration:** Seamlessly links your billing account.
- **API Management:** Automatically enables required APIs (`iam`, `storage`, `cloudresourcemanager`, etc.).
- **State Storage:** Creates a uniform-access GCS bucket for Terraform state, complete with object versioning and 30-day lifecycles.
- **Zero-Trust CI/CD:** Configures Workload Identity Federation (WIF) preventing the need for static JSON key downloads.
- **State Management:** Preserves settings in `foundation-config-XXXX.json` ensuring script resumes perfectly if interrupted.

⏳ **Estimated Time:** ~10 to 15 minutes.

---

## 🛠️ Prerequisites

Ensure you have the following installed and configured:

1. **Google Cloud SDK (`gcloud`)**
   - Authenticated as a Google Workspace / Cloud Identity Super Admin.
2. **Command-line JSON processor (`jq`)**

### Installing `jq`

- **Mac (Homebrew):**
  ```bash
  brew install jq
  ```
- **Linux (Debian/Ubuntu):**
  ```bash
  sudo apt-get install jq
  ```
- **Windows (Git Bash):**
  Download `jq-win64.exe` from [GitHub releases](https://github.com/jqlang/jq/releases), rename to `jq.exe`, and move to `C:\Program Files\Git\usr\bin\`.

---

## 🚀 Usage Instructions

### 1. Gather Required Information

- **Organization ID:** E.g., `123456789012`
- **Billing Account ID:** E.g., `012345-6789AB-CDEF01`
- **Company Prefix:** E.g., `Company`
- **GitHub Repository:** E.g., `company-inc/gcp-infrastructure`

### 2. Authenticate

```bash
gcloud auth login
# OR activate service account
gcloud auth activate-service-account --key-file=/path/to/super-admin-key.json
```

### 3. Execute

```bash
chmod +x main.sh
./main.sh
```

### 4. Execution Flow

1. **Resume Prompt:** Press `ENTER` for a new deployment, or select an existing state file to resume.
2. **Inputs:** Provide the gathered information.
3. **Confirmation:** Review the proposed resources.
4. **Billing/API Pauses:** Follow the automated prompts specifically pausing for Google backend API propagation.

---

## 💾 Outputs

The script generates a state file named `foundation-config-<SEQUENCE>.json`. **Do not delete this file!** It acts as the system of record.

Example payload:

```json
{
  "organization_id": "123456789012",
  "billing_account_id": "012345-6789AB-CDEF01",
  "region": "europe-west3",
  "github_repository": "company-inc/gcp-infrastructure",
  "sequence_number": "0000",
  "resources": {
    ...
    "wif_full_provider_name": "projects/9876543210/locations/global/workloadIdentityPools/..."
  }
}
```

---

## 🔒 Security & Best Practices

- **No Secrets Implicated:** The configuration JSON is completely safe to commit to Git. WIF relies strictly on validation of token origination at run-time, meaning these IDs grant zero privileges on their own.

## 🚑 Troubleshooting

| 🚨 **Issue**                    | 🛠️ **Solution**                                                                                                                 |
| :------------------------------ | :------------------------------------------------------------------------------------------------------------------------------ |
| `jq: command not found`         | Install `jq` following the prerequisites.                                                                                       |
| **Permission Denied (Billing)** | Ask the Admin to perform the billing link step manually via the UI link.                                                        |
| **IAM Policy Update Failed**    | Wait 5 minutes. Run the script again and provide the JSON state file to safely resume.                                          |
| **Domain Restricted Sharing**   | Temporarily disable `constraints/iam.allowedPolicyMemberDomains` Org Policy, or add the GitHub OIDC domain to the allowed list. |
