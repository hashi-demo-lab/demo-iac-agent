# Implementation Plan: EC2 Web Server Infrastructure with ALB

**Branch**: `001-ec2-alb-nginx` | **Date**: 2025-12-17 | **Spec**: [spec.md](/workspace/specs/001-ec2-alb-nginx/spec.md)
**Input**: Feature specification from `/specs/001-ec2-alb-nginx/spec.md`

**Note**: This plan documents the architecture for deploying EC2 instances with Application Load Balancer and Nginx web servers using Terraform.

## Summary

Deploy a highly available web infrastructure with 2 EC2 instances running Nginx web servers behind an Application Load Balancer in AWS ap-southeast-2 region. The infrastructure uses the default VPC, implements security group isolation, HTTPS termination at ALB, and serves a static HTML page displaying instance metadata. All infrastructure is provisioned using approved modules from the hashi-demos-apj private Terraform registry.

## Technical Context

**Language/Version**: Terraform 1.5+ with AWS Provider 6.26.0
**Primary Dependencies**:
  - Private Module: app.terraform.io/hashi-demos-apj/alb/aws v10.1.0
  - Private Module: app.terraform.io/hashi-demos-apj/ec2-instance/aws v6.1.4
  - Private Module: app.terraform.io/hashi-demos-apj/security-group/aws v5.3.1
  - AWS Provider: hashicorp/aws v6.26.0
**Storage**: N/A (stateless web servers)
**Testing**: Terraform validate, HCP Terraform Sentinel policies, sandbox workspace validation
**Target Platform**: AWS ap-southeast-2 (Sydney) region, Amazon Linux 2023, t3.micro instances
**Project Type**: Terraform Infrastructure-as-Code
**Performance Goals**:
  - ALB health check response < 5 seconds
  - Instance provisioning < 10 minutes
  - Health check detection < 60 seconds (2 consecutive checks at 30s interval)
**Constraints**:
  - Must use default VPC (no VPC creation)
  - Fixed 2-instance deployment (no auto-scaling)
  - Must use t3.micro instance type
  - Must use Amazon Linux 2023 AMI
  - Must use private module registry for all resources
**Scale/Scope**:
  - 2 EC2 instances across 2 availability zones
  - 1 Application Load Balancer
  - 2 security groups (ALB + EC2)
  - 1 target group
  - Development/sandbox environment

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

### Module-First Architecture Compliance
**Status**: PASS
- ALB module: app.terraform.io/hashi-demos-apj/alb/aws v10.1.0 (verified available)
- EC2 module: app.terraform.io/hashi-demos-apj/ec2-instance/aws v6.1.4 (verified available)
- Security Group module: app.terraform.io/hashi-demos-apj/security-group/aws v5.3.1 (verified available)
- All modules sourced from private registry with correct app.terraform.io prefix
- No direct resource declarations planned

### Security-First Automation Compliance
**Status**: PASS
- No static credentials in configuration
- Dynamic AWS credentials via HCP Terraform workspace variable sets (pre-configured)
- Security groups implement least privilege (ALB accepts 443/80, EC2 accepts only from ALB)
- IMDSv2 enforced on EC2 instances (http_tokens=required)
- TLS termination with minimum TLSv1.2 (ELBSecurityPolicy-TLS13-1-2-2021-06)
- No public IPs assigned to EC2 instances

### HCP Terraform Prerequisites
**Status**: VALIDATED
- Organization: hashi-demos-apj (confirmed via MCP search)
- Project: sandbox (from specification)
- Workspace: sandbox_ec2demo-iac-agent (from specification)
- AWS Provider version: 6.26.0 (latest stable verified)

### File Organization Compliance
**Status**: PASS
- Planned structure follows constitution standards:
  - main.tf: Module instantiations
  - variables.tf: Input variable declarations
  - outputs.tf: Output declarations
  - locals.tf: Local values
  - providers.tf: Provider configuration
  - terraform.tf: Terraform and provider version constraints
  - override.tf: HCP Terraform backend for testing
  - sandbox.auto.tfvars: Variable values for sandbox testing
  - README.md: Documentation (auto-generated via terraform-docs)

## Project Structure

### Documentation (this feature)

```text
specs/001-ec2-alb-nginx/
├── plan.md              # This file (implementation architecture)
├── research.md          # Phase 0: Module capabilities and best practices
├── data-model.md        # Phase 1: Resource relationships and dependencies
├── quickstart.md        # Phase 1: Deployment instructions
└── tasks.md             # Phase 2: Implementation task breakdown (NOT created by this command)
```

### Source Code (repository root)

```text
/workspace/
├── main.tf                      # Module instantiations (ALB, EC2, Security Groups)
├── variables.tf                 # Input variable declarations with validation
├── outputs.tf                   # Output values (ALB DNS, instance IDs, etc.)
├── locals.tf                    # Computed local values and common tags
├── providers.tf                 # AWS provider configuration
├── terraform.tf                 # Terraform version and provider constraints
├── override.tf                  # HCP Terraform cloud backend configuration
├── sandbox.auto.tfvars.example  # Example variable values template
├── sandbox.auto.tfvars          # Actual variable values for sandbox testing
├── README.md                    # Auto-generated documentation (terraform-docs)
├── .tflint.hcl                  # TFLint configuration
├── .pre-commit-config.yaml      # Pre-commit hooks configuration
└── .specify/                    # Speckit metadata and templates
    ├── memory/
    │   └── constitution.md      # Terraform development constitution
    └── scripts/
        └── bash/
            ├── setup-plan.sh
            └── validate-env.sh
```

**Structure Decision**: Terraform Infrastructure-as-Code project following HashiCorp recommended practices and organizational constitution. All infrastructure resources declared as module instantiations in main.tf. Configuration follows the standard Terraform file organization pattern with separated concerns for variables, outputs, providers, and local values.

## Complexity Tracking

> **Fill ONLY if Constitution Check has violations that must be justified**

No constitutional violations identified. All gates passed successfully.

## Phase 0: Research & Decision Documentation

### Module Capability Analysis

**ALB Module (app.terraform.io/hashi-demos-apj/alb/aws v10.1.0)**
- Supports both Application and Network Load Balancers (load_balancer_type = "application")
- Integrated security group creation (create_security_group = true)
- Multiple listeners with HTTPS, HTTP redirect, and authentication support
- Target group management with health check configuration
- SSL/TLS certificate integration via certificate_arn
- Supports multiple target group attachments
- Decision: Use this module for ALB provisioning with HTTPS listener and HTTP redirect

**EC2 Instance Module (app.terraform.io/hashi-demos-apj/ec2-instance/aws v6.1.4)**
- Supports Amazon Linux 2023 via ami_ssm_parameter
- IMDSv2 enforcement via metadata_options (http_tokens = "required")
- Integrated security group creation
- User data script support for Nginx installation
- Instance type and availability zone configuration
- Basic CloudWatch monitoring (monitoring = false for cost optimization)
- Decision: Use this module with for_each to create 2 instances across different AZs

**Security Group Module (app.terraform.io/hashi-demos-apj/security-group/aws v5.3.1)**
- Comprehensive ingress/egress rule management
- Named rule support (http-80-tcp, https-443-tcp)
- CIDR block and security group source references
- Decision: Use for EC2 instances to enable precise inter-module SG referencing
- Rationale: EC2 SG must reference ALB SG for ingress; using standalone module enables this dependency
- Pattern: ALB uses integrated SG (create_security_group=true), EC2 uses security-group module with source_security_group_id reference to module.alb.security_group_id

### Technology Decisions

**SSL/TLS Configuration**
- Decision: Self-signed certificate for development environment
- Rationale: Specification allows self-signed certs for dev; no custom domain required
- Implementation: Generate self-signed certificate using AWS ACM or openssl, reference via certificate_arn
- Alternative considered: AWS ACM with DNS validation rejected due to no domain requirement

**AMI Selection**
- Decision: Use SSM parameter /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64
- Rationale: Always fetches latest Amazon Linux 2023 AMI, no hardcoded AMI IDs
- Implementation: EC2 module default ami_ssm_parameter value

**User Data Script**
- Decision: Inline bash script to install Nginx and create HTML page
- Rationale: Simple, stateless configuration suitable for immutable infrastructure
- Script actions:
  1. Update system packages (dnf update -y)
  2. Install nginx (dnf install -y nginx)
  3. Enable and start nginx service
  4. Create /usr/share/nginx/html/index.html with instance metadata
  5. Use IMDSv2 to fetch instance ID and availability zone

**Subnet Discovery**
- Decision: Use data source to query default VPC subnets in 2 AZs
- Rationale: Default VPC requirement, need subnets across multiple AZs for HA
- Implementation: data "aws_subnets" with filters for default VPC and availability zones

### Best Practices Applied

**Security**
- No public IPs on EC2 instances (associate_public_ip_address = false)
- ALB security group allows 443/80 from internet (0.0.0.0/0)
- EC2 security group allows port 80 only from ALB security group
- EC2 outbound allows HTTPS (443) for package installation
- IMDSv2 enforced on instances (http_tokens = "required")
- Minimum TLS 1.2 for ALB (ssl_policy = "ELBSecurityPolicy-TLS13-1-2-2021-06")

**High Availability**
- 2 instances across 2 different availability zones
- ALB distributes traffic across both AZs
- Health checks ensure traffic routes only to healthy instances

**Cost Optimization**
- t3.micro instance type (development tier)
- Basic monitoring enabled (not detailed)
- No ALB access logs (development environment)
- Minimal resource configuration

**Operational Excellence**
- Health checks: interval 30s, timeout 5s, healthy/unhealthy threshold 2
- Deregistration delay: 30s (faster recovery during testing)
- HTTP to HTTPS redirect with 301 permanent redirect
- Descriptive resource names and tags for identification
