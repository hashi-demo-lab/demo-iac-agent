# Tasks: EC2 Web Server Infrastructure with ALB

**Input**: Design documents from `/workspace/specs/001-ec2-alb-nginx/`
**Prerequisites**: plan.md (required), spec.md (required for user stories), research.md, data-model.md, quickstart.md

**Architecture**: Module-First using HCP Terraform Private Registry
**Organization**: hashi-demos-apj
**Project**: sandbox
**Workspace**: sandbox_ec2demo-iac-agent
**Region**: ap-southeast-2

**Tests**: Not explicitly requested in specification - omitted per task generation guidelines

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `- [ ] [ID] [P?] [Story?] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Project initialization and basic structure

- [ ] T001 Create project directory structure at /workspace/ following standard Terraform layout
- [ ] T002 [P] Create terraform.tf with Terraform version constraints (>= 1.5.0) and required providers at /workspace/terraform.tf
- [ ] T003 [P] Create providers.tf with AWS provider configuration (version 6.26.0, region ap-southeast-2) at /workspace/providers.tf
- [ ] T004 [P] Create override.tf with HCP Terraform cloud backend configuration (org: hashi-demos-apj, workspace: sandbox_ec2demo-iac-agent) at /workspace/override.tf
- [ ] T005 [P] Create variables.tf with input variable declarations and validation rules at /workspace/variables.tf
- [ ] T006 [P] Create outputs.tf with output value declarations at /workspace/outputs.tf
- [ ] T007 [P] Create locals.tf with common tags and computed values at /workspace/locals.tf
- [ ] T008 [P] Create sandbox.auto.tfvars.example with example variable values at /workspace/sandbox.auto.tfvars.example
- [ ] T009 [P] Create .gitignore with Terraform-specific exclusions at /workspace/.gitignore

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Core infrastructure components that MUST be complete before ANY user story can be implemented

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [ ] T010 Create data source for default VPC in main.tf at /workspace/main.tf
- [ ] T011 Create data source for default VPC subnets in ap-southeast-2a and ap-southeast-2b in main.tf at /workspace/main.tf
- [ ] T012 [P] Create TLS private key resource (RSA 2048) in main.tf at /workspace/main.tf
- [ ] T013 Create TLS self-signed certificate resource (1 year validity, CN: alb.example.com) in main.tf at /workspace/main.tf
- [ ] T014 Create AWS ACM certificate import resource in main.tf at /workspace/main.tf
- [ ] T015 [P] Create user-data.sh template with Nginx installation and IMDSv2 metadata retrieval at /workspace/user-data.sh
- [ ] T016 Run terraform init to initialize providers and backend at /workspace/
- [ ] T017 Run terraform validate to verify configuration syntax at /workspace/

**Checkpoint**: Foundation ready - user story implementation can now begin in parallel

---

## Phase 3: User Story 1 - Access Web Application via HTTPS (Priority: P1) 🎯 MVP

**Goal**: Deploy EC2 instances with Nginx behind an ALB accessible via HTTPS so users can view content safely without exposing data to interception

**Independent Test**: Navigate to ALB DNS name via HTTPS in browser and verify Nginx welcome page loads with instance ID and availability zone (self-signed certificate accepted)

**Acceptance Criteria**:
- HTTPS endpoint displays Nginx test page with instance ID and AZ
- Requests distribute across both availability zones
- HTTP port 80 redirects to HTTPS port 443 with 301 status

### Implementation for User Story 1

- [ ] T018 [P] [US1] Create security group module for EC2 instances in main.tf at /workspace/main.tf (module: app.terraform.io/hashi-demos-apj/security-group/aws v5.3.1)
- [ ] T019 [US1] Create EC2 instance module for az1 in main.tf at /workspace/main.tf (module: app.terraform.io/hashi-demos-apj/ec2-instance/aws v6.1.4)
- [ ] T020 [P] [US1] Create EC2 instance module for az2 in main.tf at /workspace/main.tf (module: app.terraform.io/hashi-demos-apj/ec2-instance/aws v6.1.4)
- [ ] T021 [US1] Create ALB module with integrated security group in main.tf at /workspace/main.tf (module: app.terraform.io/hashi-demos-apj/alb/aws v10.1.0)
- [ ] T022 [US1] Configure ALB HTTPS listener (port 443) with TLS policy ELBSecurityPolicy-TLS13-1-2-2021-06 in main.tf at /workspace/main.tf
- [ ] T023 [US1] Configure ALB HTTP listener (port 80) with redirect to HTTPS (301) in main.tf at /workspace/main.tf
- [ ] T024 [US1] Configure ALB target group with health checks (interval 30s, timeout 5s, thresholds 2/2) in main.tf at /workspace/main.tf
- [ ] T025 [US1] Configure ALB target attachments for both EC2 instances in main.tf at /workspace/main.tf
- [ ] T026 [US1] Add ALB DNS name output in outputs.tf at /workspace/outputs.tf
- [ ] T027 [US1] Add instance IDs output in outputs.tf at /workspace/outputs.tf
- [ ] T028 [US1] Add access URL output (https://alb_dns_name) in outputs.tf at /workspace/outputs.tf
- [ ] T029 [US1] Create sandbox.auto.tfvars with required variable values (aws_region, environment) at /workspace/sandbox.auto.tfvars
- [ ] T030 [US1] Run terraform plan to preview infrastructure changes at /workspace/
- [ ] T031 [US1] Run terraform apply to create infrastructure at /workspace/
- [ ] T032 [US1] Verify both EC2 instances reach healthy state in ALB target group (wait up to 120 seconds)
- [ ] T033 [US1] Test HTTPS access to ALB DNS endpoint and verify Nginx page displays with instance metadata
- [ ] T034 [US1] Test HTTP redirect by accessing port 80 and verify 301 redirect to HTTPS
- [ ] T035 [US1] Test load distribution by making multiple requests and verifying different instance IDs appear

**Checkpoint**: At this point, User Story 1 should be fully functional and testable independently

---

## Phase 4: User Story 2 - High Availability During Instance Failures (Priority: P2)

**Goal**: Validate that the application remains available when one EC2 instance fails so users experience minimal service disruption

**Independent Test**: Stop one EC2 instance and verify ALB continues routing traffic to healthy instance without user-facing errors

**Acceptance Criteria**:
- When one instance fails, ALB routes traffic to remaining healthy instance within 30 seconds
- When instance recovers, ALB resumes routing traffic within 60 seconds
- When all instances unhealthy, ALB returns 503 Service Unavailable

### Implementation for User Story 2

- [ ] T036 [US2] Verify ALB health check configuration includes deregistration delay of 30 seconds in main.tf at /workspace/main.tf
- [ ] T037 [US2] Document failover testing procedure in quickstart.md at /workspace/specs/001-ec2-alb-nginx/quickstart.md
- [ ] T038 [US2] Test instance failure scenario by stopping one EC2 instance via AWS console
- [ ] T039 [US2] Verify ALB marks stopped instance as unhealthy within 60 seconds (2 consecutive failed checks at 30s interval)
- [ ] T040 [US2] Verify application remains accessible via HTTPS during single instance failure (requests route to healthy instance only)
- [ ] T041 [US2] Restart stopped instance and verify ALB marks it healthy again within 60 seconds (2 consecutive successful checks at 30s interval)
- [ ] T042 [US2] Verify traffic resumes to both instances after recovery
- [ ] T043 [US2] Test complete outage scenario by stopping both instances
- [ ] T044 [US2] Verify ALB returns 503 Service Unavailable when all targets unhealthy

**Checkpoint**: At this point, User Stories 1 AND 2 should both work independently

---

## Phase 5: User Story 3 - Verify Security Isolation (Priority: P3)

**Goal**: Verify that EC2 instances are not directly accessible from the internet so attack surface is minimized and all traffic flows through ALB security controls

**Independent Test**: Attempt to directly access EC2 instance public IPs (should fail) or verify security group rules block direct internet access

**Acceptance Criteria**:
- Direct connection attempts to EC2 instances from internet are refused or timeout
- EC2 security group only accepts inbound traffic from ALB security group on port 80
- ALB security group allows ports 443 and 80 from internet (0.0.0.0/0)

### Implementation for User Story 3

- [ ] T045 [US3] Verify EC2 instances have associate_public_ip_address set to false in main.tf at /workspace/main.tf
- [ ] T046 [US3] Verify EC2 security group ingress rules only allow HTTP from ALB security group in main.tf at /workspace/main.tf
- [ ] T047 [US3] Verify EC2 security group egress rules only allow HTTPS (443) for package installation in main.tf at /workspace/main.tf
- [ ] T048 [US3] Verify ALB security group ingress rules allow HTTPS (443) and HTTP (80) from 0.0.0.0/0 in main.tf at /workspace/main.tf
- [ ] T049 [US3] Verify ALB security group egress rules only allow HTTP (80) to EC2 security group in main.tf at /workspace/main.tf
- [ ] T050 [US3] Verify IMDSv2 enforcement (http_tokens=required) in EC2 metadata_options in main.tf at /workspace/main.tf
- [ ] T051 [US3] Test direct access to EC2 instances from internet (should timeout - no public IPs)
- [ ] T052 [US3] Review EC2 security group rules via AWS console and verify no 0.0.0.0/0 ingress except from ALB
- [ ] T053 [US3] Review ALB security group rules via AWS console and verify proper internet access controls
- [ ] T054 [US3] Verify TLS policy on HTTPS listener is ELBSecurityPolicy-TLS13-1-2-2021-06 (TLSv1.2 minimum)

**Checkpoint**: All user stories should now be independently functional

---

## Phase 6: Polish & Cross-Cutting Concerns

**Purpose**: Documentation, validation, and final verification

- [ ] T055 [P] Generate README.md using terraform-docs at /workspace/README.md
- [ ] T056 [P] Update quickstart.md with actual deployment outputs and verification commands at /workspace/specs/001-ec2-alb-nginx/quickstart.md
- [ ] T057 [P] Create deployment report documenting terraform plan output at /workspace/specs/001-ec2-alb-nginx/deployment-report.md
- [ ] T058 Run terraform validate to verify final configuration at /workspace/
- [ ] T059 Run terraform fmt to format all Terraform files at /workspace/
- [ ] T060 Review terraform state for resource consistency at /workspace/
- [ ] T061 Verify all outputs are accessible via terraform output command at /workspace/
- [ ] T062 Run complete quickstart.md validation following documented procedures
- [ ] T063 Document cleanup procedure (terraform destroy) in quickstart.md at /workspace/specs/001-ec2-alb-nginx/quickstart.md
- [ ] T064 Verify infrastructure cost estimate matches success criteria (< $50/month)

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - can start immediately
- **Foundational (Phase 2)**: Depends on Setup completion - BLOCKS all user stories
- **User Story 1 (Phase 3)**: Depends on Foundational phase completion - MVP delivery
- **User Story 2 (Phase 4)**: Depends on User Story 1 completion - validates HA architecture
- **User Story 3 (Phase 5)**: Depends on User Story 1 completion - validates security architecture
- **Polish (Phase 6)**: Depends on all user stories being complete

### User Story Dependencies

- **User Story 1 (P1)**: Can start after Foundational (Phase 2) - No dependencies on other stories - Creates all infrastructure
- **User Story 2 (P2)**: Depends on User Story 1 - Validates high availability of existing infrastructure
- **User Story 3 (P3)**: Depends on User Story 1 - Validates security of existing infrastructure

**Note**: User Stories 2 and 3 are validation-focused and depend on User Story 1 infrastructure being deployed.

### Within Each Phase

**Phase 1 (Setup)**:
- T001 must complete first (directory structure)
- T002-T009 can run in parallel after T001

**Phase 2 (Foundational)**:
- T010-T011 can run in parallel (data sources)
- T012 must complete before T013 (private key before certificate)
- T013 must complete before T014 (self-signed cert before ACM import)
- T015 can run in parallel with certificate chain
- T016 depends on all previous tasks
- T017 depends on T016

**Phase 3 (User Story 1)**:
- T018 must complete first (EC2 security group for instance reference)
- T019-T020 can run in parallel after T018 (both EC2 instances)
- T021-T025 must follow EC2 instances (ALB configuration)
- T026-T028 can run in parallel (outputs)
- T029 can run in parallel with outputs
- T030-T035 must be sequential (plan, apply, verify)

**Phase 4 (User Story 2)**:
- All tasks sequential (testing and validation)

**Phase 5 (User Story 3)**:
- T045-T050 can run in parallel (verification tasks)
- T051-T054 can run in parallel (testing tasks)

**Phase 6 (Polish)**:
- T055-T057 can run in parallel (documentation)
- T058-T064 sequential (validation and verification)

### Parallel Opportunities

**Phase 1 Setup** - Can run together after T001:
```bash
Task: "Create terraform.tf with version constraints at /workspace/terraform.tf"
Task: "Create providers.tf with AWS provider at /workspace/providers.tf"
Task: "Create override.tf with HCP backend at /workspace/override.tf"
Task: "Create variables.tf at /workspace/variables.tf"
Task: "Create outputs.tf at /workspace/outputs.tf"
Task: "Create locals.tf at /workspace/locals.tf"
Task: "Create .gitignore at /workspace/.gitignore"
```

**Phase 2 Foundational** - TLS certificate chain and template:
```bash
Task: "Create TLS private key resource in main.tf"
Task: "Create user-data.sh template"
```

**Phase 3 User Story 1** - EC2 instances (after security group):
```bash
Task: "Create EC2 instance module for az2 in main.tf"
```

**Phase 6 Polish** - Documentation:
```bash
Task: "Generate README.md using terraform-docs"
Task: "Update quickstart.md with deployment outputs"
Task: "Create deployment report"
```

---

## Parallel Example: User Story 1

```bash
# After creating EC2 security group (T018), launch both EC2 instances together:
Task: "Create EC2 instance module for az1 in main.tf"
Task: "Create EC2 instance module for az2 in main.tf"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup (9 tasks)
2. Complete Phase 2: Foundational (8 tasks) - CRITICAL - blocks all stories
3. Complete Phase 3: User Story 1 (18 tasks)
4. **STOP and VALIDATE**: Test HTTPS access, load distribution, HTTP redirect independently
5. Deploy to sandbox workspace and demo working infrastructure

**Estimated Time**:
- Setup: 30 minutes
- Foundational: 20 minutes
- User Story 1: 45 minutes (including terraform apply ~10 min)
- **Total MVP**: ~90 minutes

### Incremental Delivery

1. Complete Setup + Foundational → Foundation ready (50 minutes)
2. Add User Story 1 → Test independently → Deploy/Demo (MVP!) (45 minutes)
3. Add User Story 2 → Test high availability → Validate (30 minutes)
4. Add User Story 3 → Test security isolation → Validate (30 minutes)
5. Complete Polish → Final documentation and cleanup (30 minutes)

**Total Time**: ~3 hours for complete implementation

### Module-First Architecture Notes

- All infrastructure uses verified private registry modules (app.terraform.io/hashi-demos-apj)
- ALB module v10.1.0 includes integrated security group creation
- EC2-instance module v6.1.4 includes IMDSv2 enforcement by default
- Security-group module v5.3.1 used for EC2 instances (separate from ALB)
- No direct AWS resources - all via modules for consistency and reusability

---

## Task Count Summary

- **Phase 1 (Setup)**: 9 tasks
- **Phase 2 (Foundational)**: 8 tasks
- **Phase 3 (User Story 1)**: 18 tasks
- **Phase 4 (User Story 2)**: 9 tasks
- **Phase 5 (User Story 3)**: 10 tasks
- **Phase 6 (Polish)**: 10 tasks
- **Total**: 64 tasks

**Parallel Tasks**: 19 tasks marked [P] (30% can run concurrently)

**Task Distribution by User Story**:
- User Story 1: 18 tasks (infrastructure deployment)
- User Story 2: 9 tasks (HA validation)
- User Story 3: 10 tasks (security validation)
- Setup/Foundational: 17 tasks
- Polish: 10 tasks

---

## Success Validation Checklist

After completing all tasks, verify:

- [ ] HTTPS endpoint accessible via ALB DNS name
- [ ] Nginx page displays instance ID and availability zone
- [ ] Traffic distributes across both availability zones
- [ ] HTTP requests redirect to HTTPS with 301 status
- [ ] Instance failure scenario tested successfully
- [ ] No public IPs assigned to EC2 instances
- [ ] Security group rules verified (ALB → EC2 isolation)
- [ ] IMDSv2 enforced on all instances
- [ ] TLS 1.2+ policy active on HTTPS listener
- [ ] Infrastructure cost < $50/month verified
- [ ] Terraform validate passes
- [ ] All outputs accessible
- [ ] Documentation complete and accurate

---

## Notes

- [P] tasks = different files, no dependencies - can run in parallel
- [Story] label maps task to specific user story for traceability (US1, US2, US3)
- User Story 1 creates all infrastructure (EC2, ALB, security groups, certificates)
- User Stories 2 and 3 validate the infrastructure (HA and security respectively)
- All module versions verified via research.md against private registry
- Commit after completing each phase or logical group of tasks
- Use `terraform output` to retrieve ALB DNS and instance information
- Avoid modifying infrastructure during User Stories 2 and 3 (validation only)
