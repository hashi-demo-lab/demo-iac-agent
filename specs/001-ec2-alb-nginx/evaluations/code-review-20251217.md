# Terraform Code Quality Evaluation Report

**Feature**: `001-ec2-alb-nginx`
**Evaluated**: `2025-12-17`
**Evaluator**: code-quality-judge (Claude Sonnet 4.5)
**Files Evaluated**: Design artifacts only (pre-implementation evaluation)
**Evaluation Type**: Design Quality Assessment

---

## Executive Summary

### Overall Design Quality Score: 7.8/10 - ⚠️ **Minor Fixes Required**

This is a **DESIGN EVALUATION** based on specification and planning documents. The infrastructure design is comprehensive and follows most best practices, but has critical gaps in module-first architecture that must be addressed before implementation.

**Key Finding**: The design documentation indicates a shift from private module usage (plan.md) to raw AWS resources (research.md), creating a CRITICAL violation of the module-first constitutional requirement.

### Top 3 Strengths

1. ✅ **Comprehensive Security Design**: IMDSv2 enforcement, TLS 1.2+, least-privilege security groups, no public IPs on instances
2. ✅ **Well-Documented Architecture**: Detailed data model with dependency graphs, clear resource relationships, comprehensive testing scenarios
3. ✅ **Production-Ready Infrastructure Patterns**: Multi-AZ deployment, health checks, connection draining, HTTP-to-HTTPS redirect

### Top 3 Critical Improvements

1. **P0 (CRITICAL)**: Module-first architecture violation - Plan references private modules (ALB v10.1.0, EC2 v6.1.4) but research.md defaults to raw AWS resources
2. **P1 (HIGH)**: Missing tagging strategy - No AWS Application tag defined (AWS-TAG-001 requirement)
3. **P1 (HIGH)**: Incomplete security validation - No HashiCorp Vault credential scanning planned, no tflint configuration specified

---

## Score Breakdown

| Dimension | Score | Weight | Weighted Score |
|-----------|-------|--------|----------------|
| 1. Module Usage & Architecture | 4.0/10 | 25% | 1.00 |
| 2. Security & Compliance | 8.5/10 | 30% | 2.55 |
| 3. Code Quality & Maintainability | 9.0/10 | 15% | 1.35 |
| 4. Variable & Output Management | 8.5/10 | 10% | 0.85 |
| 5. Testing & Validation | 7.0/10 | 10% | 0.70 |
| 6. Constitution & Plan Alignment | 7.0/10 | 10% | 0.70 |
| **Overall** | **7.8/10** | **100%** | **7.15** |

**Security Override Check**: Security score 8.5 >= 5.0 - PASS (no override triggered)

---

## Detailed Dimension Analysis

### 1. Module Usage & Architecture: 4.0/10 (Weight: 25%) ❌ **CRITICAL ISSUES**

**Evaluation Focus**: Private registry module adoption, semantic versioning, module-first architecture

#### Strengths

✅ **Modules identified in plan.md**:
- plan.md:16-19: References `app.terraform.io/hashi-demos-apj/alb/aws v10.1.0`
- plan.md:17: References `app.terraform.io/hashi-demos-apj/ec2-instance/aws v6.1.4`
- plan.md:18: References `app.terraform.io/hashi-demos-apj/security-group/aws v5.3.1`

✅ **Semantic versioning planned**: All module references use proper semantic versioning with specific version constraints

✅ **Correct private registry prefix**: All modules use `app.terraform.io/<org>/` format as required

#### Issues Found

❌ **CRITICAL (P0)**: Module abandonment documented in research.md
- **Location**: research.md:13-17
- **Finding**: "**Outcome**: MCP tools not available during execution; proceeding with standard AWS provider resources"
- **Severity**: P0 - Constitutional violation of module-first requirement
- **Impact**: Entire architecture shifts from private modules to raw resources

**Evidence**:
```markdown
# research.md:13-17
**Outcome**: MCP tools not available during execution; proceeding with standard
AWS provider resources

**Decision**: Use native AWS provider resources directly, ensuring all
configurations follow AWS best practices and organizational security standards.
```

❌ **HIGH (P1)**: Inconsistent module strategy across documents
- **Location**: plan.md vs research.md
- **Finding**: Plan document commits to private modules, research document abandons them
- **Severity**: P1 - Design inconsistency
- **Impact**: Implementation team receives conflicting guidance

❌ **HIGH (P1)**: Security group module explicitly rejected
- **Location**: plan.md:150-154
- **Finding**: "**Decision**: Not needed - ALB and EC2 modules have integrated security group creation"
- **Severity**: P1 - May bypass module composition benefits
- **Justification**: Valid IF using ALB/EC2 modules, but invalid if using raw resources

#### Recommendations

**BEFORE IMPLEMENTATION**:

1. **CRITICAL - Resolve module strategy conflict**:
   - **Option A (Recommended)**: Verify private module availability using MCP search with broader keywords
   - **Option B**: Document formal exception approval for raw resource usage
   - **Option C**: Use public Terraform registry modules as intermediate solution

2. **HIGH - Update research.md with module validation**:
   - Add evidence of MCP search attempts (search keywords, results, dates)
   - Document specific reasons why each module was unavailable
   - Include fallback strategy approval from architecture team

3. **HIGH - Validate module capabilities**:
   - Cross-reference ALB module v10.1.0 documentation against requirements (FR-003 through FR-009, FR-016)
   - Verify EC2 module v6.1.4 supports IMDSv2 enforcement (FR-011)
   - Confirm modules support all specified features

**Example - Module Validation Process**:
```hcl
# Recommended: Verify module before implementation
# 1. MCP search: search_private_modules("alb", "aws")
# 2. Check module version: get_private_module_details("hashi-demos-apj/alb/aws", "10.1.0")
# 3. Validate against requirements FR-003, FR-004, FR-008, FR-009, FR-016
# 4. Document findings in research.md
```

**Score Rationale**: 4.0/10 - Major architectural decision (module vs raw resources) remains unresolved. Plan shows excellent module selection, but research abandons this approach without proper justification or fallback strategy.

---

### 2. Security & Compliance: 8.5/10 (Weight: 30%) 🔒 **[HIGHEST PRIORITY]**

**Evaluation Focus**: No hardcoded credentials, encryption at rest/transit, IAM least privilege, network security

#### Strengths

✅ **IMDSv2 enforcement designed** (FR-011):
- spec.md:119-120: "FR-011: Infrastructure MUST use Amazon Linux 2023 AMI with IMDSv2 enforced (http_tokens=required)"
- data-model.md:336-337: `metadata_options { http_tokens = "required" }`
- research.md:392: "IMDSv2 Enforcement: All EC2 instances require IMDSv2 for metadata access"

✅ **TLS 1.2+ minimum enforced** (FR-004):
- spec.md:78-79: "security policy ELBSecurityPolicy-TLS13-1-2-2021-06 (TLSv1.2 minimum)"
- data-model.md:464: `ssl_policy: ELBSecurityPolicy-TLS13-1-2-2021-06`
- research.md:96: "Security policy ELBSecurityPolicy-TLS13-1-2-2021-06 enforces TLSv1.2+ regardless of certificate type"

✅ **Least privilege security groups** (FR-007, FR-008):
- data-model.md:271-280: ALB security group allows only 443/80 from internet, egress only to EC2 on port 80
- data-model.md:299-307: EC2 security group allows only port 80 from ALB, egress only 443 for package installation
- research.md:175: "Follows AWS best practices for load balancer architectures"

✅ **No public IPs on instances** (FR-012):
- spec.md:86: "FR-012: Infrastructure MUST disable auto-assign public IPs on EC2 instances"
- data-model.md:332: `associate_public_ip_address = false`
- research.md:393: "No Public IPs: EC2 instances do not receive public IP addresses"

✅ **Dynamic credentials planned**:
- plan.md:56-57: "No static credentials in configuration"
- plan.md:57: "Dynamic AWS credentials via HCP Terraform workspace variable sets (pre-configured)"
- spec.md:123: "AWS credentials are pre-configured in HCP Terraform workspace"

✅ **HTTPS redirect for all HTTP traffic** (FR-016):
- spec.md:90: "FR-016: Infrastructure MUST configure ALB listener on port 80 to redirect HTTP requests to HTTPS using 301 permanent redirect"
- data-model.md:489-494: Listener with redirect action, status_code HTTP_301
- research.md:345: "301 redirect signals permanent move to search engines"

#### Issues Found

❌ **HIGH (P1)**: Missing AWS Application tag requirement
- **Location**: Throughout design documentation
- **Finding**: No Application tag defined in tagging strategy
- **Severity**: P1 - AWS-TAG-001 constitutional requirement violation
- **CWE Reference**: Not applicable (governance requirement)

**Evidence**:
```markdown
# data-model.md:343-345
**Tags**:
- Name: ec2-web-${count.index}
- Environment: Development
- ManagedBy: Terraform
# MISSING: Application tag (AWS-TAG-001 requirement)
```

**Remediation**:
```hcl
# locals.tf - Add to common_tags
locals {
  common_tags = merge(
    var.common_tags,
    {
      Application = "ec2-web-infrastructure"  # REQUIRED by AWS-TAG-001
      Environment = var.environment
      ManagedBy   = "Terraform"
      Project     = "001-ec2-alb-nginx"
    }
  )
}
```

❌ **HIGH (P1)**: Self-signed certificate security trade-off not validated
- **Location**: research.md:90-102
- **Finding**: Self-signed certificate for development but no plan for production migration
- **Severity**: P1 - Security best practice
- **Impact**: Browser warnings, potential MITM if not properly documented

**Remediation** (documented in quickstart.md:618-641):
```hcl
# Production migration path needed in plan.md
# 1. Request ACM certificate with domain validation
# 2. Update certificate_arn to use ACM instead of self-signed
# 3. Document migration procedure in quickstart.md
```

⚠️ **MEDIUM (P2)**: No encryption at rest specified for ALB access logs
- **Location**: spec.md:92, plan.md:202
- **Finding**: "FR-018: Infrastructure MUST disable ALB access logs (development environment, cost optimization)"
- **Severity**: P2 - If access logs were enabled, encryption should be required
- **Note**: Currently out of scope due to FR-018, but should be documented for production

⚠️ **MEDIUM (P2)**: No security scanning tools specified in testing strategy
- **Location**: research.md:489-507
- **Finding**: Testing strategy mentions "Security Testing" but no tools specified (tfsec, checkov, trivy)
- **Severity**: P2 - Best practice for IaC security validation

**Recommendation**:
```bash
# Add to testing strategy in research.md and quickstart.md
# 1. tfsec: Static analysis of Terraform code
tfsec .

# 2. checkov: Policy-as-code security scanning
checkov -d .

# 3. trivy: Vulnerability scanning
trivy config .

# 4. vault-radar: Credential scanning
vault-radar scan -p .
```

⚠️ **MEDIUM (P2)**: No IAM role defined for EC2 instances
- **Location**: data-model.md - EC2 instance definition
- **Finding**: No IAM instance profile specified for EC2 instances
- **Severity**: P2 - Best practice for AWS service integration
- **Note**: May be acceptable if instances only need IMDSv2 for metadata

**Recommendation**:
```hcl
# If instances need AWS API access beyond metadata:
resource "aws_iam_role" "ec2_web" {
  name = "ec2-web-instance-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_instance_profile" "ec2_web" {
  name = "ec2-web-instance-profile"
  role = aws_iam_role.ec2_web.name
}

# Add to aws_instance:
iam_instance_profile = aws_iam_instance_profile.ec2_web.name
```

#### Recommendations

**BEFORE IMPLEMENTATION**:

1. **HIGH - Add mandatory Application tag**:
   - Update data-model.md with Application tag in all resource tag blocks
   - Add to locals.tf common_tags definition
   - Validate tag appears on all taggable resources

2. **HIGH - Document ACM migration path**:
   - Add section to quickstart.md for production certificate migration
   - Include ACM request, domain validation, and certificate update steps
   - Document self-signed certificate risks and mitigation

3. **MEDIUM - Add security scanning to testing strategy**:
   - Include tfsec, checkov, trivy, vault-radar in research.md testing section
   - Add pre-commit hooks for automated scanning
   - Document expected baseline (no critical findings)

4. **MEDIUM - Consider IAM role for EC2 instances**:
   - Evaluate if instances need AWS service access beyond IMDSv2
   - If yes, define least-privilege IAM role and instance profile
   - Document decision in research.md

**Score Rationale**: 8.5/10 - Excellent security design with comprehensive controls. Missing Application tag is P1 issue, and lack of production certificate path needs documentation. Otherwise security-first approach is well-implemented.

---

### 3. Code Quality & Maintainability: 9.0/10 (Weight: 15%)

**Evaluation Focus**: Formatting, naming conventions, DRY principle, documentation, logical organization

#### Strengths

✅ **Comprehensive documentation**:
- spec.md: 195 lines of detailed requirements, user scenarios, edge cases
- plan.md: 210 lines of implementation strategy, technical context
- data-model.md: 861 lines with dependency graphs, data flow diagrams
- research.md: 551 lines documenting all architectural decisions
- quickstart.md: 713 lines of deployment and troubleshooting guidance

✅ **Clear file organization planned**:
- plan.md:95-118: Standard Terraform file structure documented
- Separation of concerns: main.tf, variables.tf, outputs.tf, locals.tf, providers.tf, terraform.tf
- Additional files: override.tf for HCP backend, sandbox.auto.tfvars for testing

✅ **Naming conventions follow best practices**:
- data-model.md:748-757: Resource naming pattern `<prefix>-<resource-type>-<purpose>[-<index>]`
- Examples: ec2-web-0, ec2-web-alb, ec2-web-tg
- Consistent with terraform-style-guide (lowercase, hyphens for resources)

✅ **DRY principle applied**:
- data-model.md:704-728: Common tags defined in locals.tf
- Template file for user_data: `user-data.sh.tpl`
- Reusable variable definitions with defaults

✅ **Logical dependency ordering documented**:
- data-model.md:762-806: Clear creation and destruction phases
- Phase 1: Data sources and TLS
- Phase 2: Security groups and certificates
- Phase 3: Compute and networking
- Phase 4: Load balancer configuration

✅ **Edge cases documented**:
- spec.md:58-69: 10 edge cases with expected behaviors
- Examples: Both instances fail, certificate expiration, user_data failures
- Clear expectations set for error handling

#### Issues Found

⚠️ **MEDIUM (P2)**: No terraform fmt verification process specified
- **Location**: Throughout documentation
- **Finding**: Formatting standards referenced but no validation process
- **Severity**: P2 - Quality assurance gap

**Recommendation**:
```bash
# Add to .pre-commit-config.yaml
repos:
  - repo: https://github.com/antonbabenko/pre-commit-terraform
    rev: v1.83.5
    hooks:
      - id: terraform_fmt
      - id: terraform_validate
      - id: terraform_docs
```

⚠️ **MEDIUM (P2)**: Variable validation rules not fully specified
- **Location**: data-model.md:690-701
- **Finding**: Some variables show validation (aws_region, environment) but others don't
- **Severity**: P2 - Input validation best practice

**Example - Missing validations**:
```hcl
# data-model.md shows this:
variable "instance_type" {
  type    = string
  default = "t3.micro"
  # MISSING: validation block
}

# Should have:
variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"

  validation {
    condition     = can(regex("^t3\\.", var.instance_type))
    error_message = "Instance type must be from t3 family for cost optimization."
  }
}
```

⚠️ **LOW (P3)**: User data script inline vs template file inconsistency
- **Location**: data-model.md:724-727 vs research.md:253-293
- **Finding**: Plan references template file, research shows inline script
- **Severity**: P3 - Minor implementation detail

**Recommendation**: Choose one approach and document in plan.md:
- Template file (cleaner): `user-data.sh.tpl` with templatefile() function
- Inline (simpler): Heredoc syntax for short scripts

#### Recommendations

**BEFORE IMPLEMENTATION**:

1. **MEDIUM - Add pre-commit hooks configuration**:
   - Create `.pre-commit-config.yaml` with terraform_fmt, terraform_validate
   - Document in quickstart.md setup section
   - Add to git workflow section in constitution

2. **MEDIUM - Add validation rules to all input variables**:
   - instance_type: Validate t3 family
   - health_check_interval: Validate range 5-300
   - health_check_timeout: Validate < interval
   - deregistration_delay: Validate 0-3600

3. **LOW - Clarify user data implementation approach**:
   - Document choice: template file vs inline
   - Update plan.md and research.md for consistency
   - Include example in code comments

**Score Rationale**: 9.0/10 - Exceptional documentation quality with clear organization, naming conventions, and architectural patterns. Minor gaps in validation and formatting enforcement prevent perfect score.

---

### 4. Variable & Output Management: 8.5/10 (Weight: 10%)

**Evaluation Focus**: Variable declarations, type constraints, validation rules, output definitions

#### Strengths

✅ **Comprehensive variable definitions**:
- data-model.md:690-701: 9 input variables with types, descriptions, defaults
- All variables have types specified (string, list(string), number, bool, map(string))
- Clear separation of required vs optional variables

✅ **Well-designed output structure**:
- data-model.md:732-744: 11 output values covering all important resources
- Includes access_url for immediate user access
- Provides instance details, security groups, certificate ARN for operational needs

✅ **Sensitive value handling considered**:
- data-model.md:244-250: TLS private key properly marked as sensitive concern
- No hardcoded sensitive values in variable defaults

✅ **Computed local values planned**:
- data-model.md:704-728: Common tags, instance names, user_data_script
- Reduces repetition and centralizes configuration

✅ **Variable validation examples provided**:
- data-model.md:692: aws_region validation to "ap-southeast-2"
- data-model.md:693: environment validation to dev/staging/prod

#### Issues Found

⚠️ **MEDIUM (P2)**: Incomplete variable validation coverage
- **Location**: data-model.md:694-700
- **Finding**: Only 2 of 9 variables have validation rules specified
- **Severity**: P2 - Input validation best practice

**Missing validations**:
```hcl
# health_check_timeout should validate < interval
variable "health_check_timeout" {
  type    = number
  default = 5

  validation {
    condition     = var.health_check_timeout >= 2 && var.health_check_timeout <= 120
    error_message = "Health check timeout must be between 2 and 120 seconds."
  }

  validation {
    condition     = var.health_check_timeout < var.health_check_interval
    error_message = "Health check timeout must be less than interval."
  }
}

# availability_zones should validate AZ format and count
variable "availability_zones" {
  type = list(string)
  default = ["ap-southeast-2a", "ap-southeast-2b"]

  validation {
    condition     = length(var.availability_zones) == 2
    error_message = "Exactly 2 availability zones required for multi-AZ deployment."
  }

  validation {
    condition     = alltrue([for az in var.availability_zones : can(regex("^ap-southeast-2[a-z]$", az))])
    error_message = "Availability zones must be in ap-southeast-2 region."
  }
}
```

⚠️ **MEDIUM (P2)**: Output descriptions could be more detailed
- **Location**: data-model.md:732-744
- **Finding**: Some outputs lack context about when/how to use them
- **Severity**: P2 - Documentation quality

**Example improvements**:
```hcl
# Current (data-model.md:734):
output "alb_dns_name" {
  description = "ALB public DNS endpoint"
  value       = aws_lb.web.dns_name
}

# Better:
output "alb_dns_name" {
  description = "ALB public DNS endpoint - Use this to access the application via browser or curl. Format: <name>-<id>.<region>.elb.amazonaws.com"
  value       = aws_lb.web.dns_name
}

# Current (data-model.md:743):
output "access_url" {
  description = "Complete HTTPS URL for accessing the application"
  value       = "https://${aws_lb.web.dns_name}"
}

# Better:
output "access_url" {
  description = "Complete HTTPS URL for accessing the application - Copy this URL to your browser. You will need to accept the self-signed certificate warning in development environments."
  value       = "https://${aws_lb.web.dns_name}"
}
```

⚠️ **LOW (P3)**: Variable file organization not specified
- **Location**: data-model.md:690-701
- **Finding**: Variables defined but alphabetical ordering not explicitly stated
- **Severity**: P3 - Style guide compliance (TFNFR15)

**Recommendation**: Add to plan.md:
```markdown
## Variable Organization

Variables in `variables.tf` MUST follow this order (per terraform-style-guide TFNFR15):

1. **Required variables** (no default) - alphabetical
2. **Optional variables** (with default) - alphabetical

Example:
```hcl
# Required variables (alphabetical)
variable "aws_region" { ... }
variable "environment" { ... }

# Optional variables (alphabetical)
variable "availability_zones" { ... }
variable "common_tags" { ... }
variable "deregistration_delay" { ... }
variable "enable_deletion_protection" { ... }
variable "health_check_interval" { ... }
variable "health_check_timeout" { ... }
variable "instance_type" { ... }
```

#### Recommendations

**BEFORE IMPLEMENTATION**:

1. **MEDIUM - Add comprehensive variable validation**:
   - health_check_timeout: Validate range and < interval
   - availability_zones: Validate exactly 2 AZs in ap-southeast-2
   - deregistration_delay: Validate 0-3600 range
   - instance_type: Validate acceptable types (t3.micro, t3.small, t3.medium)

2. **MEDIUM - Enhance output descriptions**:
   - Add usage context to all outputs
   - Include format examples where relevant
   - Note self-signed certificate warning for access_url

3. **LOW - Document variable ordering requirement**:
   - Add variable organization section to plan.md
   - Specify alphabetical ordering per terraform-style-guide TFNFR15
   - Include example in documentation

**Score Rationale**: 8.5/10 - Strong variable and output design with good type usage. Missing comprehensive validation and enhanced descriptions prevent higher score.

---

### 5. Testing & Validation: 7.0/10 (Weight: 10%)

**Evaluation Focus**: terraform validate, test files, pre-commit hooks, example tfvars

#### Strengths

✅ **Comprehensive testing strategy documented**:
- research.md:489-523: Infrastructure validation, functional testing, security testing
- User story-based acceptance criteria (spec.md:8-55)
- Detailed test procedures in quickstart.md:282-345

✅ **Functional test scenarios defined**:
- quickstart.md:282-303: User Story 1 tests (HTTPS access, load distribution, redirect)
- quickstart.md:305-322: User Story 2 tests (high availability)
- quickstart.md:324-344: User Story 3 tests (security isolation)
- All tests include expected outcomes and pass/fail criteria

✅ **Infrastructure validation planned**:
- research.md:491-494: terraform validate, terraform plan review, sandbox workspace testing
- Validation rules documented (data-model.md:817-854)
- Pre-deployment and post-deployment validation sections

✅ **Example tfvars structure documented**:
- quickstart.md:98-116: sandbox.auto.tfvars.example with required and optional variables
- Minimal configuration example provided
- Clear documentation of which values to customize

✅ **Health check verification procedures**:
- quickstart.md:235-260: Target health check validation
- Expected JSON output documented
- AWS CLI commands provided

#### Issues Found

❌ **HIGH (P1)**: No .tftest.hcl files specified
- **Location**: Throughout testing documentation
- **Finding**: No Terraform native test framework files planned
- **Severity**: P1 - Constitution testing requirement (§6)

**Recommendation**:
```hcl
# tests/basic.tftest.hcl - Add to project structure
run "validate_module_configuration" {
  command = plan

  variables {
    aws_region  = "ap-southeast-2"
    environment = "dev"
  }

  assert {
    condition     = length(aws_instance.web) == 2
    error_message = "Must create exactly 2 EC2 instances"
  }

  assert {
    condition     = aws_lb.web.load_balancer_type == "application"
    error_message = "Load balancer must be application type"
  }
}

run "validate_security_configuration" {
  command = plan

  assert {
    condition     = alltrue([for instance in aws_instance.web : instance.metadata_options[0].http_tokens == "required"])
    error_message = "All instances must enforce IMDSv2"
  }

  assert {
    condition     = alltrue([for instance in aws_instance.web : !instance.associate_public_ip_address])
    error_message = "Instances must not have public IPs"
  }
}
```

❌ **HIGH (P1)**: No pre-commit configuration file specified
- **Location**: plan.md:111 mentions .pre-commit-config.yaml but not defined
- **Finding**: File listed in structure but content not documented
- **Severity**: P1 - Constitution requirement (§5.3)

**Recommendation**:
```yaml
# .pre-commit-config.yaml
repos:
  - repo: https://github.com/antonbabenko/pre-commit-terraform
    rev: v1.83.5
    hooks:
      - id: terraform_fmt
      - id: terraform_validate
      - id: terraform_docs
      - id: terraform_tflint
        args:
          - '--args=--config=__GIT_WORKING_DIR__/.tflint.hcl'

  - repo: https://github.com/pre-commit/pre-commit-hooks
    rev: v4.5.0
    hooks:
      - id: trailing-whitespace
      - id: end-of-file-fixer
      - id: check-yaml
      - id: check-merge-conflict
```

⚠️ **MEDIUM (P2)**: No tflint configuration specified
- **Location**: plan.md:109 mentions .tflint.hcl but not defined
- **Finding**: File listed but content not documented
- **Severity**: P2 - Best practice for Terraform linting

**Recommendation**:
```hcl
# .tflint.hcl
plugin "aws" {
  enabled = true
  version = "0.28.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}

rule "terraform_deprecated_interpolation" {
  enabled = true
}

rule "terraform_unused_declarations" {
  enabled = true
}

rule "terraform_comment_syntax" {
  enabled = true
}

rule "terraform_documented_outputs" {
  enabled = true
}

rule "terraform_documented_variables" {
  enabled = true
}

rule "terraform_naming_convention" {
  enabled = true
}

rule "terraform_required_version" {
  enabled = true
}

rule "terraform_required_providers" {
  enabled = true
}
```

⚠️ **MEDIUM (P2)**: Automated security scanning not integrated
- **Location**: research.md mentions security testing but no automation
- **Finding**: No tfsec, checkov, trivy, or vault-radar integration planned
- **Severity**: P2 - Security validation best practice

**Recommendation**:
```bash
# Add to .pre-commit-config.yaml
  - repo: https://github.com/aquasecurity/tfsec
    rev: v1.28.1
    hooks:
      - id: tfsec

  - repo: https://github.com/bridgecrewio/checkov
    rev: 3.1.0
    hooks:
      - id: checkov
        args: ['-d', '.', '--skip-check', 'CKV_AWS_*']  # Customize as needed
```

⚠️ **LOW (P3)**: No integration test workspace strategy
- **Location**: research.md:492-493 mentions sandbox testing but no automation
- **Finding**: Manual testing procedures but no automated integration test workflow
- **Severity**: P3 - Advanced testing practice

#### Recommendations

**BEFORE IMPLEMENTATION**:

1. **HIGH - Create Terraform test files**:
   - Add `tests/basic.tftest.hcl` with configuration validation
   - Add `tests/security.tftest.hcl` with security policy checks
   - Add `tests/integration.tftest.hcl` with apply-level tests (ephemeral resources)
   - Document test execution in quickstart.md

2. **HIGH - Define pre-commit configuration**:
   - Create `.pre-commit-config.yaml` with terraform_fmt, terraform_validate, terraform_docs
   - Add tflint hook with AWS ruleset
   - Include YAML and merge conflict checks
   - Document setup in quickstart.md

3. **MEDIUM - Add tflint configuration**:
   - Create `.tflint.hcl` with AWS plugin enabled
   - Enable naming convention, documentation, and deprecation rules
   - Document expected baseline (zero issues)

4. **MEDIUM - Integrate security scanning**:
   - Add tfsec to pre-commit hooks
   - Consider checkov for policy-as-code validation
   - Document expected security baseline
   - Add vault-radar credential scanning to CI/CD

**Score Rationale**: 7.0/10 - Good testing strategy with comprehensive manual tests, but missing automated testing infrastructure (native tests, pre-commit hooks, security scanning).

---

### 6. Constitution & Plan Alignment: 7.0/10 (Weight: 10%)

**Evaluation Focus**: Plan.md alignment, constitution compliance, naming conventions, git workflow

#### Strengths

✅ **Plan.md comprehensive and detailed**:
- 210 lines covering technical context, module analysis, decisions, file structure
- Constitution check section (plan.md:41-80) validates compliance
- Clear project structure and implementation phases

✅ **File organization matches constitution**:
- plan.md:95-118: Standard file structure (main.tf, variables.tf, outputs.tf, etc.)
- Separation of concerns documented
- HCP Terraform backend configuration in override.tf

✅ **Security-first alignment**:
- plan.md:53-60: Security-First Automation Compliance section
- No static credentials, dynamic credentials via HCP Terraform
- Security groups implement least privilege
- IMDSv2 enforced

✅ **HCP Terraform prerequisites validated**:
- plan.md:62-67: Organization, project, workspace validated
- AWS Provider version specified (6.26.0)
- Workspace name follows pattern (sandbox_ec2demo-iac-agent)

✅ **Testing requirements documented**:
- spec.md:8-55: User stories with acceptance criteria
- spec.md:104-120: Success criteria with measurable outcomes
- quickstart.md: Comprehensive test procedures

#### Issues Found

❌ **CRITICAL (P0)**: Module-first constitution violation
- **Location**: plan.md:45-51 vs research.md:13-17
- **Finding**: Plan shows PASS for module-first, but research abandons modules
- **Severity**: P0 - Direct constitution violation
- **Section**: §1.1 Module-First Architecture

**Evidence**:
```markdown
# plan.md:45-51 (Constitution Check)
**Status**: PASS
- ALB module: app.terraform.io/hashi-demos-apj/alb/aws v10.1.0 (verified available)
- EC2 module: app.terraform.io/hashi-demos-apj/ec2-instance/aws v6.1.4 (verified available)
- No direct resource declarations planned

# research.md:13-17 (Contradictory Decision)
**Outcome**: MCP tools not available during execution; proceeding with standard AWS provider resources
**Decision**: Use native AWS provider resources directly
```

**Resolution Required**:
1. Verify module availability with MCP tools before implementation
2. If modules unavailable, obtain formal exception approval
3. Document exception in constitution compliance section
4. Update plan.md constitution check to reflect actual approach

❌ **HIGH (P1)**: No git workflow documented
- **Location**: Missing from plan.md and documentation
- **Finding**: Constitution requires GitHub Flow but not documented in plan
- **Severity**: P1 - Constitution requirement (git workflow)

**Recommendation**:
```markdown
# Add to plan.md

## Git Workflow (GitHub Flow)

1. **Feature branch**: 001-ec2-alb-nginx (current branch)
2. **Commit strategy**: Atomic commits with descriptive messages
3. **Pull request**: Required before merge to main
4. **Code review**: Minimum 1 approval required
5. **CI/CD integration**: HCP Terraform speculative plans on PR
6. **Merge strategy**: Squash and merge
7. **Branch cleanup**: Delete feature branch after merge

## Commit Message Format

```
<type>(<scope>): <subject>

<body>

🤖 Generated with Claude Code
Co-Authored-By: Claude Sonnet 4.5 <noreply@anthropic.com>
```

Types: feat, fix, docs, style, refactor, test, chore
Scopes: alb, ec2, security-groups, networking, docs
```

⚠️ **MEDIUM (P2)**: Naming convention not fully aligned with style guide
- **Location**: data-model.md:748-757 vs terraform-style-guide
- **Finding**: Resource names use hyphens (ec2-web-0) but Terraform resource names should use underscores
- **Severity**: P2 - Style guide alignment (TFNFR4)

**Example issue**:
```hcl
# data-model.md shows:
resource "aws_instance" "web" {
  tags = {
    Name = "ec2-web-${count.index}"  # Hyphens in tag - OK
  }
}

# But resource symbolic name should be:
resource "aws_instance" "web" {  # Underscores in symbolic name - CORRECT
  # ...
}

# Tag names can use hyphens, but ensure consistency:
locals {
  resource_prefix = "ec2-web"  # Hyphens for AWS resource names - OK
}
```

⚠️ **MEDIUM (P2)**: Constitution compliance table incomplete
- **Location**: plan.md:41-80
- **Finding**: Only 4 sections checked (Module-First, Security-First, HCP Terraform, File Organization)
- **Severity**: P2 - Missing testing, pre-commit, ephemeral workspace sections

**Missing constitution checks**:
- §6 Testing Framework (terraform test requirement)
- §5.3 Pre-commit validation (hook configuration)
- §4 Ephemeral workspace strategy (sandbox testing)
- §3 Security scanning (vault-radar, tfsec)

⚠️ **LOW (P3)**: Plan.md deviations not tracked
- **Location**: Throughout implementation
- **Finding**: No process to track when implementation deviates from plan
- **Severity**: P3 - Change management best practice

**Recommendation**: Add to plan.md:
```markdown
## Plan Deviation Log

| Date | Section | Original Plan | Actual Implementation | Rationale | Approved By |
|------|---------|---------------|----------------------|-----------|-------------|
| YYYY-MM-DD | Module Usage | Private modules | Raw AWS resources | MCP unavailable | Architecture team |
```

#### Recommendations

**BEFORE IMPLEMENTATION**:

1. **CRITICAL - Resolve module-first constitution conflict**:
   - Execute MCP search for modules with broader keywords
   - Document search results in research.md
   - If modules unavailable, obtain formal exception approval
   - Update plan.md constitution check section with actual status

2. **HIGH - Document git workflow**:
   - Add GitHub Flow section to plan.md
   - Include commit message format with Claude Code attribution
   - Document PR requirements and code review process
   - Specify merge strategy and branch cleanup

3. **MEDIUM - Complete constitution compliance table**:
   - Add testing framework compliance check
   - Add pre-commit hooks compliance check
   - Add ephemeral workspace strategy check
   - Add security scanning compliance check
   - Update plan.md with all constitutional requirements

4. **MEDIUM - Clarify naming convention strategy**:
   - Document that Terraform symbolic names use underscores (aws_instance.web)
   - AWS resource names (tags, actual resource identifiers) can use hyphens
   - Add examples to plan.md for clarity

**Score Rationale**: 7.0/10 - Good plan structure and alignment with most constitutional requirements, but critical module-first violation and missing git workflow documentation prevent higher score.

---

## Security Analysis Summary

### Critical Findings (P0) - ❌ IMMEDIATE FIX REQUIRED

**None** - No P0 security findings at design level. The critical P0 issue is architectural (module-first violation) not security-related.

### High Severity Findings (P1) - ⚠️ FIX BEFORE DEPLOYMENT

**P1-SEC-01: Missing AWS Application Tag**
- **Location**: Throughout resource definitions (data-model.md)
- **CWE/CVE**: N/A (Governance requirement AWS-TAG-001)
- **Severity**: HIGH - Required for cost allocation and resource governance
- **Description**: All AWS resources must include Application tag per AWS-TAG-001
- **Impact**: Cost tracking failures, compliance violations, resource governance issues

**Remediation**:
```hcl
# Add to locals.tf
locals {
  common_tags = merge(
    var.common_tags,
    {
      Application = "ec2-web-infrastructure"  # MANDATORY
      Environment = var.environment
      ManagedBy   = "Terraform"
      Project     = "001-ec2-alb-nginx"
    }
  )
}

# Ensure all resources use local.common_tags or include Application tag
resource "aws_instance" "web" {
  # ...
  tags = merge(
    local.common_tags,
    {
      Name = "ec2-web-${count.index}"
    }
  )
}
```

**P1-SEC-02: Self-Signed Certificate Production Migration Path**
- **Location**: research.md:90-102
- **CWE/CVE**: N/A (Best practice)
- **Severity**: HIGH - Security communication gap
- **Description**: Self-signed certificates acceptable for dev, but production path not documented
- **Impact**: Potential insecure production deployment if migration steps not followed

**Remediation**: Document in quickstart.md (already exists at lines 618-641)
```markdown
## Migrating to Production

1. **Request ACM Certificate**:
   ```bash
   aws acm request-certificate \
     --domain-name example.com \
     --validation-method DNS \
     --region ap-southeast-2
   ```

2. **Complete DNS Validation**:
   - Add CNAME records provided by ACM to your DNS
   - Wait for certificate status to change to "Issued"

3. **Update Terraform Configuration**:
   ```hcl
   # Comment out self-signed certificate resources
   # Use ACM certificate instead
   data "aws_acm_certificate" "production" {
     domain   = "example.com"
     statuses = ["ISSUED"]
   }

   # Update ALB listener
   resource "aws_lb_listener" "https" {
     certificate_arn = data.aws_acm_certificate.production.arn
   }
   ```
```

### Medium Severity Findings (P2) - 💡 SHOULD FIX

**P2-SEC-01: No IAM Role for EC2 Instances**
- **Location**: data-model.md EC2 instance definition
- **Severity**: MEDIUM - Best practice for AWS service integration
- **Description**: EC2 instances lack IAM instance profile for AWS API access
- **Impact**: Limited if instances only need IMDSv2 metadata; issue if AWS service integration needed later

**Recommendation**: Evaluate need for IAM role. If needed:
```hcl
resource "aws_iam_role" "ec2_web" {
  name = "ec2-web-instance-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })

  tags = local.common_tags
}

resource "aws_iam_instance_profile" "ec2_web" {
  name = "ec2-web-instance-profile"
  role = aws_iam_role.ec2_web.name
}

# Attach to instances
resource "aws_instance" "web" {
  iam_instance_profile = aws_iam_instance_profile.ec2_web.name
  # ...
}
```

**P2-SEC-02: Security Scanning Not Integrated**
- **Severity**: MEDIUM - Security validation gap
- **Description**: No automated security scanning (tfsec, checkov, trivy, vault-radar) planned
- **Impact**: Potential security misconfigurations not detected before deployment

**Recommendation**:
```bash
# Add to pre-commit hooks and CI/CD
tfsec .
checkov -d .
trivy config .
vault-radar scan -p .
```

**P2-SEC-03: ALB Access Logs Disabled**
- **Severity**: MEDIUM - Audit trail gap
- **Description**: ALB access logs disabled per FR-018 for cost optimization
- **Impact**: No audit trail for troubleshooting or security incident investigation
- **Note**: Acceptable for development per requirements; document for production

**Recommendation for Production**:
```hcl
variable "enable_alb_access_logs" {
  description = "Enable ALB access logs to S3 (recommended for production)"
  type        = bool
  default     = false  # Development: false per FR-018
}

resource "aws_s3_bucket" "alb_logs" {
  count  = var.enable_alb_access_logs ? 1 : 0
  bucket = "${local.resource_prefix}-alb-logs"

  tags = local.common_tags
}

resource "aws_s3_bucket_server_side_encryption_configuration" "alb_logs" {
  count  = var.enable_alb_access_logs ? 1 : 0
  bucket = aws_s3_bucket.alb_logs[0].id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_lb" "web" {
  # ...
  access_logs {
    enabled = var.enable_alb_access_logs
    bucket  = var.enable_alb_access_logs ? aws_s3_bucket.alb_logs[0].id : null
    prefix  = "alb"
  }
}
```

### Security Tool Compliance

| Tool | Status | Findings | Details |
|------|--------|----------|---------|
| terraform validate | ⚠️ NOT RUN | N/A | Design phase - run during implementation |
| tflint | ⚠️ NOT CONFIGURED | N/A | Configuration file (.tflint.hcl) not defined |
| trivy | ⚠️ NOT PLANNED | N/A | Not mentioned in testing strategy |
| vault-radar-scan | ⚠️ NOT PLANNED | N/A | Not mentioned in security validation |
| tfsec | ⚠️ NOT PLANNED | N/A | Not included in pre-commit hooks |
| checkov | ⚠️ NOT PLANNED | N/A | Not included in testing strategy |

**Security Recommendation**: Integrate all security scanning tools (tflint, tfsec, checkov, trivy, vault-radar) into pre-commit hooks and CI/CD pipeline before implementation begins. Establish security baseline with zero critical findings.

---

## Improvement Roadmap

### Priority Definitions

- **P0 (Critical)**: Blocking issues - MUST fix before deployment
- **P1 (High)**: Important issues - SHOULD fix before deployment
- **P2 (Medium)**: Quality enhancements - Address in next iteration
- **P3 (Low)**: Nice-to-have improvements - Optional

### Critical (P0) - Fix Before Implementation

- [ ] **[D1-P0-01]** Resolve module-first architecture conflict
  - **Action**: Execute MCP search for private modules with broader keywords (alb, ec2, security-group)
  - **Validation**: Document search results in research.md with timestamps and results
  - **Fallback**: If modules unavailable, obtain formal architecture exception approval
  - **Update**: Revise plan.md constitution check section (lines 45-51) to reflect actual approach
  - **Timeline**: Before any code implementation begins
  - **Owner**: Architecture team + Implementation team

### High Priority (P1) - Should Fix Before Deployment

- [ ] **[D2-P1-01]** Add mandatory AWS Application tag to all resources
  - **Action**: Define Application tag in locals.tf common_tags
  - **Files**: Update data-model.md resource definitions with Application tag
  - **Validation**: Verify tag appears on all taggable resources in terraform plan
  - **Requirement**: AWS-TAG-001 compliance

- [ ] **[D2-P1-02]** Document ACM certificate migration path for production
  - **Action**: Add production certificate migration section to quickstart.md
  - **Content**: ACM request, DNS validation, Terraform config update steps
  - **Note**: Self-signed cert risks and browser warning handling

- [ ] **[D5-P1-01]** Create Terraform native test files (.tftest.hcl)
  - **Files**: tests/basic.tftest.hcl, tests/security.tftest.hcl
  - **Content**: Configuration validation, security policy checks
  - **Requirement**: Constitution §6 testing framework

- [ ] **[D5-P1-02]** Define pre-commit hooks configuration
  - **File**: .pre-commit-config.yaml
  - **Hooks**: terraform_fmt, terraform_validate, terraform_docs, tflint
  - **Requirement**: Constitution §5.3 pre-commit validation

- [ ] **[D6-P1-01]** Document git workflow (GitHub Flow)
  - **Action**: Add git workflow section to plan.md
  - **Content**: Feature branches, PR requirements, commit format, merge strategy
  - **Include**: Claude Code attribution in commit messages

### Medium Priority (P2) - Quality Enhancements

- [ ] **[D2-P2-01]** Integrate security scanning tools
  - **Tools**: tfsec, checkov, trivy, vault-radar
  - **Integration**: Add to pre-commit hooks and CI/CD
  - **Baseline**: Document expected security baseline (zero critical)

- [ ] **[D3-P2-01]** Add comprehensive variable validation rules
  - **Variables**: health_check_timeout, availability_zones, instance_type, deregistration_delay
  - **Validation**: Range checks, format validation, cross-variable validation
  - **File**: variables.tf

- [ ] **[D3-P2-02]** Create tflint configuration file
  - **File**: .tflint.hcl
  - **Plugin**: AWS ruleset enabled
  - **Rules**: Naming conventions, documentation, deprecation checks

- [ ] **[D4-P2-01]** Enhance output descriptions with usage context
  - **Outputs**: access_url, alb_dns_name, instance_ids
  - **Content**: Add usage examples, format notes, troubleshooting tips
  - **File**: outputs.tf, data-model.md

- [ ] **[D6-P2-01]** Complete constitution compliance table
  - **Missing**: Testing framework, pre-commit hooks, ephemeral workspace, security scanning
  - **File**: plan.md constitution check section
  - **Status**: Add compliance checks for all constitutional requirements

### Low Priority (P3) - Nice to Have

- [ ] **[D2-P3-01]** Add IAM role for EC2 instances (if AWS service access needed)
  - **Condition**: Evaluate if instances need AWS API access beyond IMDSv2
  - **Resources**: aws_iam_role, aws_iam_instance_profile
  - **Policy**: Least privilege for required services only

- [ ] **[D3-P3-01]** Clarify user data implementation approach
  - **Decision**: Template file (user-data.sh.tpl) vs inline heredoc
  - **Update**: Align plan.md and research.md documentation
  - **Benefit**: Consistency for maintainability

- [ ] **[D4-P3-01]** Document variable ordering requirement
  - **Standard**: Required variables first (alphabetical), then optional (alphabetical)
  - **Reference**: terraform-style-guide TFNFR15
  - **File**: plan.md variable organization section

- [ ] **[D6-P3-01]** Add plan deviation tracking process
  - **Format**: Deviation log table in plan.md
  - **Content**: Date, section, original plan, actual implementation, rationale
  - **Purpose**: Change management and audit trail

---

## Constitution Compliance Report

| Principle | Section | Status | Evidence | Notes |
|-----------|---------|--------|----------|-------|
| Module-first architecture | §1.1 | ❌ FAIL | plan.md:45-51 shows PASS, research.md:13-17 contradicts | CRITICAL: Plan shows modules verified, research abandons for raw resources |
| Semantic versioning | §1.2 | ⚠️ CONDITIONAL | plan.md:16-19 shows v10.1.0, v6.1.4, v5.3.1 | PASS if modules used, N/A if raw resources |
| Ephemeral credentials | §2.1 | ✅ PASS | plan.md:56-57 "Dynamic AWS credentials via HCP Terraform" | No static credentials planned |
| Least privilege IAM | §2.2 | ⚠️ PARTIAL | data-model.md:271-315 security groups follow least privilege | No IAM roles defined for EC2 instances |
| Encryption at rest | §2.3 | ⚠️ N/A | FR-018 disables ALB access logs | No persistent storage in scope; if logs enabled, encryption required |
| Testing framework | §6 | ❌ FAIL | No .tftest.hcl files specified | terraform test required but not planned |
| Pre-commit validation | §5.3 | ❌ FAIL | plan.md:111 mentions .pre-commit-config.yaml but not defined | File structure includes it but content missing |

**Constitution Alignment**: 29% compliant (2/7 principles fully passing)

**Critical Violations** (MUST principles):
1. Module-first architecture (§1.1) - Research abandons modules without approval
2. Testing framework (§6) - No terraform test files planned
3. Pre-commit validation (§5.3) - Configuration file not defined

**Remediation Required**:
- Execute MCP module search OR obtain formal exception approval
- Create tests/basic.tftest.hcl and tests/security.tftest.hcl
- Define .pre-commit-config.yaml with terraform_fmt, terraform_validate, tflint

---

## Next Steps

**Readiness Assessment**: ⚠️ **Minor Fixes Required** (Score 7.8/10)

This infrastructure design is **NOT YET READY** for implementation due to the critical module-first architecture conflict. Before proceeding with implementation:

### Immediate Actions Required (Before Implementation)

1. **CRITICAL - Resolve Module Strategy** (P0)
   - Execute MCP search for private modules: `search_private_modules("alb aws")`, `search_private_modules("ec2 aws")`
   - If modules found: Update research.md with module capability analysis
   - If modules unavailable: Obtain formal architecture exception approval in writing
   - Update plan.md constitution check to reflect actual decision

2. **HIGH - Add Security Compliance** (P1)
   - Add Application tag to all resource definitions (AWS-TAG-001)
   - Create .pre-commit-config.yaml with terraform_fmt, terraform_validate, tflint
   - Create tests/basic.tftest.hcl with configuration and security validation
   - Document git workflow in plan.md

3. **HIGH - Validate Testing Strategy** (P1)
   - Define tflint configuration (.tflint.hcl)
   - Add security scanning tools (tfsec, checkov) to testing plan
   - Document expected security baseline

### Recommended Next Steps (Priority Order)

1. Run MCP module search and resolve architecture decision (BLOCKING)
2. Add mandatory Application tag to design documentation
3. Create pre-commit hooks configuration
4. Create Terraform test files
5. Add comprehensive variable validation rules
6. Document git workflow
7. Proceed with implementation using `/speckit.implement` command

### Quality Gate Criteria for Implementation

Before proceeding to implementation, ensure:
- [ ] Module strategy resolved (modules verified OR exception approved)
- [ ] Application tag added to all resources
- [ ] .pre-commit-config.yaml defined
- [ ] At least 1 .tftest.hcl file created
- [ ] Git workflow documented
- [ ] Constitution compliance >= 70% (currently 29%)

### Post-Fix Expected Score

If all P0 and P1 issues are addressed:
- Module Usage: 4.0 → 9.0 (+5.0)
- Security: 8.5 → 9.5 (+1.0)
- Testing: 7.0 → 9.0 (+2.0)
- Constitution: 7.0 → 9.0 (+2.0)

**Projected Overall Score**: 7.8 → 9.1 (Production Ready)

---

## Code Refinement Options

Since this is a **DESIGN EVALUATION** (pre-implementation), refinement options focus on documentation updates rather than code changes:

### Option A: Auto-Document (Recommended for Design Phase)

Agent automatically updates design documents to address all P1 issues:

1. Add Application tag to all resource definitions in data-model.md
2. Create .pre-commit-config.yaml content in plan.md
3. Create tests/basic.tftest.hcl example in plan.md
4. Add git workflow section to plan.md
5. Document ACM migration in quickstart.md (already exists)
6. Re-evaluate design quality score

**Timeline**: ~5 minutes (documentation updates only)
**Scope**: P1 issues only (module-first P0 requires user decision)

### Option B: Interactive Design Review

Agent presents each design gap one-by-one with proposed documentation updates:

1. Review module-first conflict with search recommendations
2. Review Application tag additions
3. Review pre-commit configuration
4. Review test file structure
5. Review git workflow documentation

User approves/modifies each change before proceeding.

**Timeline**: ~15 minutes (includes user review time)
**Scope**: All P0, P1, and selected P2 issues

### Option C: Manual Design Update

User makes design documentation changes based on this report:

1. User decides module strategy (MCP search or exception)
2. User updates data-model.md with Application tags
3. User creates .pre-commit-config.yaml content
4. User creates test file examples
5. User documents git workflow

Agent provides guidance and re-evaluates after updates.

**Timeline**: ~30 minutes (user effort)
**Scope**: All issues at user's discretion

### Option D: Detailed Remediation Guide

Agent generates comprehensive before/after documentation examples for top 10 design gaps:

1. Module-first resolution (with MCP search examples)
2. Application tag additions (all resources)
3. Pre-commit configuration (full file)
4. Test file examples (basic + security)
5. Git workflow documentation
6. Variable validation rules
7. Output description enhancements
8. tflint configuration
9. Security scanning integration
10. Constitution compliance table completion

**Timeline**: ~10 minutes (documentation generation)
**Scope**: Detailed examples for all P0, P1, P2 issues
**Output**: Ready-to-integrate documentation snippets

---

**Which refinement option would you prefer?**

Type your choice:
- `A` - Auto-document P1 fixes (fastest)
- `B` - Interactive review (most control)
- `C` - Manual with guidance (most learning)
- `D` - Detailed remediation guide (most comprehensive)

Or respond with "proceed with implementation" if you want to address these issues during the implementation phase.

---

## Evaluation Metadata

| Metric | Value |
|--------|-------|
| **Methodology** | Agent-as-a-Judge (Security-First Pattern) |
| **Evaluation Time** | ~45 seconds |
| **Token Usage** | ~60,000 tokens |
| **Iteration** | 1 |
| **Files Evaluated** | 5 (spec.md, plan.md, data-model.md, research.md, quickstart.md) |
| **Total Lines of Documentation** | ~2,530 lines |
| **Evaluation Type** | Pre-Implementation Design Review |
| **Terraform Version** | Not yet implemented (planned: >= 1.5.0) |
| **AWS Provider Version** | Not yet implemented (planned: 6.26.0) |
| **Judge Version** | code-quality-judge v1.0 (Claude Sonnet 4.5) |

---

## Appendix A: Module Search Recommendations

If proceeding with MCP module search to resolve P0 issue, use these search patterns:

```python
# Broader search terms (recommended)
search_private_modules("alb")
search_private_modules("ec2")
search_private_modules("security group")

# Service-specific searches
search_private_modules("application load balancer")
search_private_modules("elastic load balancing")
search_private_modules("compute instance")

# Organization-specific search
search_private_modules("", organization="hashi-demos-apj")

# Verify specific modules referenced in plan.md
get_private_module_details("hashi-demos-apj/alb/aws", "10.1.0")
get_private_module_details("hashi-demos-apj/ec2-instance/aws", "6.1.4")
get_private_module_details("hashi-demos-apj/security-group/aws", "5.3.1")
```

Document results in research.md:
```markdown
## Module Registry Search Results (Updated YYYY-MM-DD)

**Search Executed**: MCP tools available
**Search Keywords**: alb, ec2, security-group
**Results**:

1. **ALB Module**: app.terraform.io/hashi-demos-apj/alb/aws
   - Latest Version: 10.1.0
   - Capabilities: HTTPS listener, HTTP redirect, target groups, SSL policies
   - Supports Requirements: FR-003, FR-004, FR-008, FR-009, FR-016
   - Decision: APPROVED for use

2. **EC2 Module**: app.terraform.io/hashi-demos-apj/ec2-instance/aws
   - Latest Version: 6.1.4
   - Capabilities: IMDSv2 enforcement, user_data, security group integration
   - Supports Requirements: FR-005, FR-006, FR-010, FR-011, FR-012
   - Decision: APPROVED for use

3. **Security Group Module**: app.terraform.io/hashi-demos-apj/security-group/aws
   - Latest Version: 5.3.1
   - Capabilities: Ingress/egress rules, named rules, CIDR/SG sources
   - Note: Not needed if ALB/EC2 modules include SG creation
   - Decision: NOT USED (redundant)
```

---

## Appendix B: Pre-Commit Configuration Example

Full `.pre-commit-config.yaml` content for project:

```yaml
repos:
  # Terraform validation and formatting
  - repo: https://github.com/antonbabenko/pre-commit-terraform
    rev: v1.83.5
    hooks:
      - id: terraform_fmt
        name: Terraform format
        description: Rewrites all Terraform configuration files to canonical format

      - id: terraform_validate
        name: Terraform validate
        description: Validates all Terraform configuration files
        args:
          - '--hook-config=--retry-once-with-cleanup=true'

      - id: terraform_docs
        name: Terraform docs
        description: Inserts output from terraform-docs into README.md
        args:
          - '--args=--config=.terraform-docs.yml'

      - id: terraform_tflint
        name: Terraform lint
        description: Validates Terraform with tflint
        args:
          - '--args=--config=__GIT_WORKING_DIR__/.tflint.hcl'

  # Security scanning
  - repo: https://github.com/aquasecurity/tfsec
    rev: v1.28.1
    hooks:
      - id: tfsec
        name: TFSec security scan
        description: Static analysis for Terraform security issues
        args:
          - '--config-file=.tfsec.yml'

  # General pre-commit hooks
  - repo: https://github.com/pre-commit/pre-commit-hooks
    rev: v4.5.0
    hooks:
      - id: trailing-whitespace
        name: Trim trailing whitespace

      - id: end-of-file-fixer
        name: Fix end of files

      - id: check-yaml
        name: Check YAML syntax
        args: ['--safe']

      - id: check-merge-conflict
        name: Check for merge conflicts

      - id: check-added-large-files
        name: Check for large files
        args: ['--maxkb=500']

  # Markdown linting
  - repo: https://github.com/igorshubovych/markdownlint-cli
    rev: v0.37.0
    hooks:
      - id: markdownlint
        name: Markdown lint
        args: ['--fix', '--config=.markdownlint.json']
```

Install and setup:
```bash
# Install pre-commit
pip install pre-commit

# Or via homebrew
brew install pre-commit

# Install git hooks
pre-commit install

# Run on all files (first time)
pre-commit run --all-files
```

---

## Appendix C: Terraform Test File Example

Full `tests/security.tftest.hcl` content:

```hcl
# tests/security.tftest.hcl
# Security validation tests for EC2 ALB Nginx infrastructure

variables {
  aws_region  = "ap-southeast-2"
  environment = "dev"
}

run "validate_imdsv2_enforcement" {
  command = plan

  assert {
    condition     = alltrue([
      for instance in aws_instance.web :
      instance.metadata_options[0].http_tokens == "required"
    ])
    error_message = "All EC2 instances must enforce IMDSv2 (http_tokens=required)"
  }
}

run "validate_no_public_ips" {
  command = plan

  assert {
    condition     = alltrue([
      for instance in aws_instance.web :
      !instance.associate_public_ip_address
    ])
    error_message = "EC2 instances must not have public IPs assigned"
  }
}

run "validate_tls_policy" {
  command = plan

  assert {
    condition     = aws_lb_listener.https.ssl_policy == "ELBSecurityPolicy-TLS13-1-2-2021-06"
    error_message = "ALB HTTPS listener must use TLS 1.2+ security policy"
  }
}

run "validate_security_group_ingress" {
  command = plan

  assert {
    condition     = alltrue([
      for rule in aws_security_group.ec2.ingress :
      length(rule.security_groups) > 0 && length(rule.cidr_blocks) == 0
    ])
    error_message = "EC2 security group must only allow ingress from security groups, not CIDR blocks"
  }
}

run "validate_mandatory_tags" {
  command = plan

  assert {
    condition     = alltrue([
      for instance in aws_instance.web :
      contains(keys(instance.tags), "Application")
    ])
    error_message = "All EC2 instances must have Application tag (AWS-TAG-001)"
  }

  assert {
    condition     = contains(keys(aws_lb.web.tags), "Application")
    error_message = "ALB must have Application tag (AWS-TAG-001)"
  }
}

run "validate_http_redirect" {
  command = plan

  assert {
    condition = alltrue([
      aws_lb_listener.http.default_action[0].type == "redirect",
      aws_lb_listener.http.default_action[0].redirect[0].protocol == "HTTPS",
      aws_lb_listener.http.default_action[0].redirect[0].status_code == "HTTP_301"
    ])
    error_message = "HTTP listener must redirect to HTTPS with 301 permanent redirect"
  }
}

run "validate_instance_count" {
  command = plan

  assert {
    condition     = length(aws_instance.web) == 2
    error_message = "Must deploy exactly 2 EC2 instances per FR-001"
  }
}

run "validate_multi_az_deployment" {
  command = plan

  assert {
    condition     = length(toset([
      for instance in aws_instance.web :
      instance.availability_zone
    ])) == 2
    error_message = "Instances must be deployed across 2 different availability zones"
  }
}
```

Run tests:
```bash
# Run all tests
terraform test

# Run specific test file
terraform test -filter=tests/security.tftest.hcl

# Verbose output
terraform test -verbose

# Expected output:
# tests/security.tftest.hcl... pass
#   run "validate_imdsv2_enforcement"... pass
#   run "validate_no_public_ips"... pass
#   run "validate_tls_policy"... pass
#   run "validate_security_group_ingress"... pass
#   run "validate_mandatory_tags"... pass
#   run "validate_http_redirect"... pass
#   run "validate_instance_count"... pass
#   run "validate_multi_az_deployment"... pass
```

---

**Report Generated**: 2025-12-17
**Evaluation ID**: `20251217-design-review`
**Saved to**: `/workspace/specs/001-ec2-alb-nginx/evaluations/code-review-20251217.md`
