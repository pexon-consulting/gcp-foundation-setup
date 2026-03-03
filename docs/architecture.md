# Architecture Blueprint

## 🏛️ High-Level Explanation

This repository defines a robust, enterprise-grade Foundation on Google Cloud Platform (GCP) orchestrated entirely through **OpenTofu** (as the infrastructure execution engine) and **Terragrunt** (for DRY configuration management and orchestration).

The infrastructure is broken down into modular components within `infrastructure/_modules/` and then consumed by environment-specific configuration files (`infrastructure/test/terragrunt.hcl` and `infrastructure/prod/terragrunt.hcl`). A `bootstrap` phase safely handles the "chicken and egg" problem by establishing a secure Seed Project, Service Accounts, a GCS backend for state management, and Workload Identity Federation (WIF) setup before any IaC is executed.

### Current Provisions

- **Bootstrap / Seed**: A dedicated GCP Project hosting the Terraform State bucket, the CI/CD Service Account, Workload Identity Pools/Providers, and billing alerts.
- **Networking**: A VPC module provisioning regional networks and subnets with Private Google Access enabled for zero-trust compliance.

---

## 🏗️ Architecture Diagrams

### 1. Infrastructure & State Management

```mermaid
graph TD
    subgraph GCP_Seed_Project["Seed Project (prj-company-devops)"]
        GCS[GCS State Bucket]
        SA[CI/CD Service Account]
        WIF[Workload Identity Federation]
    end

    subgraph GCP_Test_Project["Test Project"]
        VPC_Test[Test VPC Network]
        Subnets_Test[Test Subnets]
        VPC_Test --> Subnets_Test
    end

    subgraph GCP_Prod_Project["Prod Project"]
        VPC_Prod[Prod VPC Network]
        Subnets_Prod[Prod Subnets]
        VPC_Prod --> Subnets_Prod
    end

    SA -- "Manages State" --> GCS
    SA -- "Provisions resources in" --> GCP_Test_Project
    SA -- "Provisions resources in" --> GCP_Prod_Project
```

### 2. CI/CD Flow (GitHub Actions)

We utilize a GitOps methodology driven by GitHub Actions. Every Pull Request runs a validation and planning phase. Once merged to `main`, changes are applied to `test` automatically, followed by a manual approval gate for `prod`.

```mermaid
sequenceDiagram
    participant Dev as Developer
    participant GH as GitHub PR/Main
    participant WIF as GCP WIF
    participant GCS as GCP State Backend
    participant TG as Terragrunt / OpenTofu

    Dev->>GH: 1. Push Code / Open PR
    GH->>WIF: 2. OIDC Token Auth
    WIF-->>GH: 3. Short-lived Access Token
    GH->>TG: 4. `terragrunt plan` (Test & Prod)
    TG->>GCS: 5. Read State
    TG-->>GH: 6. Output Plan to PR

    Dev->>GH: 7. Merge to `main`
    GH->>TG: 8. `terragrunt apply` (Test)
    TG->>GCP: 9. Deploy Test Infrastructure

    GH-->>Dev: 10. Request Manual Approval (Prod env)
    Dev->>GH: 11. Approve Prod Deployment
    GH->>TG: 12. `terragrunt apply` (Prod)
    TG->>GCP: 13. Deploy Prod Infrastructure
```

---

## 🚀 Horizon-SDV Integration Plan

To seamlessly integrate Google's **Horizon-SDV** (Software Defined Vehicle) capabilities, we will leverage our existing modular architecture. Because Horizon-SDV contains a complex suite of modules (Fleet Management, Telemetry, OTA updates), we need a scalable strategy that wraps these external modules into our environment structure.

### Proposed Structural Plan

1. **Module Wrapper (`infrastructure/_modules/gcp/horizon-sdv`)**:
   We will create a specific internal module block that acts as a wrapper around the upstream `GoogleCloudPlatform/horizon-sdv` remote Terraform modules. This isolates version pinning to a single place and allows us to inject our predefined networking (VPC/Subnets) outputs directly into the SDV deployment.
2. **Environment Integration**:
   We will create new `terragrunt.hcl` files inside `test/horizon-sdv` and `prod/horizon-sdv` that depend on the VPC configurations.

### Directory Structure Addition

```text
infrastructure/
├── _modules/
│   └── gcp/
│       ├── vpc/
│       └── horizon-sdv/           # NEW: Wrapper for SDV modules
│           ├── main.tf
│           ├── variables.tf
│           └── outputs.tf
├── test/
│   ├── vpc/
│   │   └── terragrunt.hcl         # Renamed from test/terragrunt.hcl
│   └── horizon-sdv/               # NEW: Test SDV Deployment
│       └── terragrunt.hcl
└── prod/
    ├── vpc/
    │   └── terragrunt.hcl         # Renamed from prod/terragrunt.hcl
    └── horizon-sdv/               # NEW: Prod SDV Deployment
        └── terragrunt.hcl
```

### Horizon-SDV Architecture

```mermaid
graph TD
    subgraph TG_Orchestrator["Terragrunt Orchestration"]
        VPC_HCL[vpc/terragrunt.hcl]
        SDV_HCL[horizon-sdv/terragrunt.hcl]
        SDV_HCL -. "Dependency: mock_outputs / outputs" .-> VPC_HCL
    end

    subgraph Modules["Module Definitions"]
        VPC_Mod[_modules/gcp/vpc]
        SDV_Wrap[_modules/gcp/horizon-sdv]
        Upstream_SDV[github.com/GoogleCloudPlatform/horizon-sdv]
        SDV_Wrap -- "Consumes" --> Upstream_SDV
    end

    VPC_HCL --> VPC_Mod
    SDV_HCL --> SDV_Wrap
```

### Dependency Management

Using Terragrunt's `dependency` blocks, `horizon-sdv/terragrunt.hcl` will dynamically pull the `network_id` and `subnet_ids` produced by `vpc/terragrunt.hcl`. This guarantees the foundational network is strictly provisioned prior to any SDV components.
