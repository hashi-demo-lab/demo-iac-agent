# Feature Specification: EC2 Web Server Infrastructure with ALB

**Feature Branch**: `001-ec2-alb-nginx`
**Created**: 2025-12-17
**Status**: Draft
**Input**: User description: "EC2 instances with ALB and Nginx web server infrastructure."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Access Web Application via HTTPS (Priority: P1)

As an end user, I need to access the web application through a secure HTTPS endpoint so that I can view content safely without exposing my data to interception.

**Why this priority**: This is the core functionality that delivers immediate value. Without HTTPS access to the web application, the infrastructure serves no purpose. This is the minimum viable product.

**Independent Test**: Can be fully tested by navigating to the ALB DNS name via HTTPS in a browser and verifying that the Nginx welcome page loads successfully with a valid SSL connection.

**Acceptance Scenarios**:

1. **Given** the infrastructure is deployed, **When** a user navigates to the ALB HTTPS endpoint, **Then** they see the Nginx test page displaying instance ID and availability zone without certificate warnings (self-signed certificate accepted in browser for development)
2. **Given** the ALB is receiving traffic, **When** a user makes multiple requests, **Then** requests are distributed across EC2 instances in both availability zones, verifiable by observing different instance IDs in the HTML response
3. **Given** a user attempts HTTP access, **When** they connect to ALB on port 80, **Then** they receive a 301 permanent redirect to the HTTPS endpoint on port 443

---

### User Story 2 - High Availability During Instance Failures (Priority: P2)

As a platform operator, I need the application to remain available when one EC2 instance fails so that users experience minimal service disruption.

**Why this priority**: This validates the high availability architecture and ensures the multi-AZ deployment provides real resilience value beyond the basic functionality.

**Independent Test**: Can be tested by stopping one EC2 instance and verifying that the ALB continues routing traffic to healthy instances without user-facing errors.

**Acceptance Scenarios**:

1. **Given** both EC2 instances are healthy, **When** one instance is stopped or becomes unhealthy, **Then** the ALB automatically routes all traffic to the remaining healthy instance within 30 seconds (deregistration delay)
2. **Given** an instance has failed health checks, **When** the instance recovers, **Then** the ALB resumes routing traffic to it within 60 seconds (2 consecutive successful health checks at 30s interval)
3. **Given** all instances are unhealthy, **When** a user attempts to access the application, **Then** they receive a 503 Service Unavailable response from the ALB with custom error page

---

### User Story 3 - Verify Security Isolation (Priority: P3)

As a security engineer, I need to verify that EC2 instances are not directly accessible from the internet so that the attack surface is minimized and all traffic flows through the ALB security controls.

**Why this priority**: This validates the security architecture but is not required for basic functionality. It ensures defense-in-depth principles are properly implemented.

**Independent Test**: Can be tested by attempting to directly access EC2 instance public IPs (if any) or by verifying security group rules block direct internet access to instances.

**Acceptance Scenarios**:

1. **Given** the infrastructure is deployed, **When** attempting to connect directly to an EC2 instance from the internet, **Then** the connection is refused or times out (instances have no public IPs assigned)
2. **Given** security groups are configured, **When** reviewing the EC2 security group rules, **Then** instances only accept inbound traffic from the ALB security group on port 80, and allow outbound HTTPS (port 443) for package installation
3. **Given** the ALB security group, **When** reviewing inbound rules, **Then** ports 443 (HTTPS) and 80 (HTTP redirect) are open to the internet (0.0.0.0/0), with outbound rules allowing traffic to EC2 security group on port 80

---

### Edge Cases

- What happens when both EC2 instances fail health checks simultaneously? (ALB returns 503 Service Unavailable to users with custom error page until at least one instance recovers and passes 2 consecutive health checks at 30s intervals, minimum 60s recovery time)
- How does the system handle SSL certificate expiration? (Self-signed certificates for development have 365-day validity; ACM certificates auto-renew if DNS validation remains valid; no automated alerting in development environment)
- What happens if the default VPC is missing required subnets in target AZs? (Terraform plan fails during validation phase with error message indicating insufficient subnet availability across 2 AZs before any resources are created)
- How does the system handle rapid scaling events? (Not applicable for this static 2-instance deployment; would require Auto Scaling Group for dynamic capacity)
- What happens when user_data script fails to install Nginx? (Instance fails ALB health checks after 2 consecutive failures at 30s intervals, marked unhealthy within 60s, removed from load balancing rotation; manual troubleshooting via EC2 console logs required; no automatic recovery)
- What happens if IMDSv2 enforcement prevents metadata retrieval in HTML page? (HTML page displays error or placeholder text instead of instance ID/AZ; instance still passes health checks as long as Nginx responds on port 80)
- What happens during ALB target deregistration when instance is stopped? (In-flight requests complete within 30s deregistration delay; new requests route only to healthy instances; zero user-facing errors if at least one healthy instance remains)
- What happens if HTTP redirect loop occurs between port 80 and 443? (Not possible with configured 301 redirect from HTTP to HTTPS; browsers follow redirect once and connect via HTTPS)
- What happens if security group rules are modified post-deployment? (Changes apply immediately; incorrect modifications could break traffic flow between ALB and EC2 instances; no automated rollback)
- What happens if both availability zones experience simultaneous AWS service disruption? (Complete service outage; no cross-region failover in scope; recovery depends on AWS service restoration)

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Infrastructure MUST deploy exactly 2 EC2 instances across 2 different availability zones in the ap-southeast-2 region
- **FR-002**: Infrastructure MUST use the existing default VPC and NOT create a new VPC
- **FR-003**: Infrastructure MUST provision an Application Load Balancer that accepts HTTPS traffic on port 443
- **FR-004**: Infrastructure MUST configure SSL/TLS termination at the ALB using either AWS ACM certificates or self-signed certificates for development, using security policy ELBSecurityPolicy-TLS13-1-2-2021-06 (TLSv1.2 minimum)
- **FR-005**: Infrastructure MUST install the latest stable Nginx web server from Amazon Linux 2023 repositories on each EC2 instance using user_data initialization scripts
- **FR-006**: Infrastructure MUST configure Nginx to serve a static HTML page displaying instance ID and availability zone for verification
- **FR-007**: Infrastructure MUST create security groups with descriptive names and tags that restrict EC2 instance access to only receive HTTP traffic from the ALB security group
- **FR-008**: Infrastructure MUST create security groups that allow the ALB to receive HTTPS traffic from the internet on port 443
- **FR-009**: Infrastructure MUST configure ALB health checks with interval 30s, timeout 5s, healthy threshold 2, unhealthy threshold 2 on HTTP port 80 path /
- **FR-010**: Infrastructure MUST use t3.micro instance types for cost optimization in development environment
- **FR-011**: Infrastructure MUST use Amazon Linux 2023 AMI for EC2 instances with IMDSv2 enforced (http_tokens=required)
- **FR-012**: Infrastructure MUST disable auto-assign public IPs on EC2 instances to enforce traffic flow through ALB
- **FR-013**: Infrastructure MUST create an ALB target group that spans both availability zones with deregistration delay of 30 seconds
- **FR-014**: Infrastructure MUST be managed through HCP Terraform workspace: sandbox_ec2demo-iac-agent in organization hashi-demos-apj, project sandbox
- **FR-015**: Infrastructure MUST use the latest stable version of the Terraform AWS provider
- **FR-016**: Infrastructure MUST configure ALB listener on port 80 to redirect HTTP requests to HTTPS using 301 permanent redirect
- **FR-017**: Infrastructure MUST disable detailed CloudWatch monitoring on EC2 instances (use basic monitoring for cost optimization)
- **FR-018**: Infrastructure MUST disable ALB access logs (development environment, cost optimization)

### Key Entities

- **EC2 Instance**: Virtual server running Amazon Linux 2023 with Nginx web server installed. Key attributes include instance type (t3.micro), availability zone placement, security group membership, IMDSv2 enforcement (http_tokens=required), basic CloudWatch monitoring (not detailed), no public IP assignment, and user_data script for Nginx installation and HTML page configuration.
- **Application Load Balancer**: Layer 7 load balancer that distributes HTTPS traffic across EC2 instances. Key attributes include HTTPS listener (port 443) with security policy ELBSecurityPolicy-TLS13-1-2-2021-06, HTTP listener (port 80) with redirect to HTTPS (301), SSL certificate, target group association, security group membership, and disabled access logs.
- **Target Group**: Logical grouping of EC2 instances that receive traffic from the ALB. Key attributes include health check configuration (interval 30s, timeout 5s, healthy/unhealthy threshold 2), health check path /, target port 80, deregistration delay 30s, and registered targets across both availability zones.
- **Security Group (ALB)**: Network access control for the load balancer with descriptive name and tags. Key attributes include inbound rules allowing 0.0.0.0/0 on ports 443 (HTTPS) and 80 (HTTP redirect), and outbound rule allowing traffic to EC2 security group on port 80.
- **Security Group (EC2)**: Network access control for compute instances with descriptive name and tags. Key attributes include inbound rule allowing traffic only from ALB security group on port 80, and outbound rules allowing internet access for package installation (port 443 HTTPS).
- **SSL Certificate**: Digital certificate for HTTPS encryption. Key attributes include certificate source (self-signed for development, ACM for production), security policy ELBSecurityPolicy-TLS13-1-2-2021-06 (TLSv1.2 minimum), and validity period.
- **Static HTML Page**: Simple test page served by Nginx. Key attributes include content displaying EC2 instance ID (retrieved from IMDSv2) and availability zone for verification of load balancing behavior.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Users can access the web application via HTTPS and see the Nginx test page displaying instance ID and availability zone within 3 seconds of entering the ALB DNS name
- **SC-002**: Infrastructure provisions successfully in under 10 minutes from Terraform apply initiation
- **SC-003**: ALB distributes traffic across both availability zones with each zone handling requests, verifiable by observing different instance IDs in HTML response
- **SC-004**: When one EC2 instance is stopped, the application remains accessible with zero user-facing errors within 30 seconds of instance failure (deregistration delay)
- **SC-005**: ALB health checks detect unhealthy instances within 60 seconds (2 consecutive failed checks at 30s interval)
- **SC-006**: Direct access attempts to EC2 instances from the internet fail 100% of the time due to security group restrictions
- **SC-007**: Infrastructure passes Terraform validation and HCP Terraform Sentinel policy checks without errors
- **SC-008**: Total monthly infrastructure cost remains under $50 for development environment (2x t3.micro + ALB + minimal data transfer)
- **SC-009**: SSL/TLS connection to ALB uses TLSv1.2 minimum with ELBSecurityPolicy-TLS13-1-2-2021-06 policy
- **SC-010**: Nginx service starts successfully on instance boot 100% of the time and passes ALB health checks within 60 seconds
- **SC-011**: HTTP requests to ALB port 80 redirect to HTTPS port 443 with 301 status code
- **SC-012**: EC2 instances enforce IMDSv2 (http_tokens=required) preventing IMDSv1 metadata access

## Assumptions

- **A-001**: AWS credentials are pre-configured in HCP Terraform workspace and have sufficient permissions to create EC2, ALB, security groups, and IAM roles
- **A-002**: The default VPC in ap-southeast-2 region exists and has at least 2 subnets in different availability zones with route to internet gateway
- **A-003**: For development environment, self-signed certificates are acceptable; production would require valid ACM certificates with proper domain validation
- **A-004**: Internet gateway is already attached to the default VPC for outbound internet access from EC2 instances during user_data execution
- **A-005**: AWS region ap-southeast-2 has availability of t3.micro instance types in selected availability zones
- **A-006**: The Nginx configuration will serve a simple static HTML page displaying instance metadata (ID and AZ); no dynamic content or application logic required
- **A-007**: No custom domain name is required; ALB DNS name is sufficient for testing and development access
- **A-008**: Health check path / is acceptable (no custom health check endpoints required beyond root path)
- **A-009**: EC2 instances do not require SSH access for this use case (fully automated via user_data, IMDSv2 enforced)
- **A-010**: Latest Amazon Linux 2023 AMI is compatible with t3.micro instance type and includes systemd for Nginx service management
- **A-011**: EC2 instances can successfully retrieve metadata from IMDSv2 endpoint for displaying instance ID and availability zone in HTML
- **A-012**: Nginx installation from Amazon Linux 2023 repositories completes within 5 minutes during user_data execution
- **A-013**: Security group rule allowing outbound HTTPS (port 443) to 0.0.0.0/0 is sufficient for package installation via dnf/yum

## Constraints

- **C-001**: Must use existing default VPC (cannot create new VPC infrastructure)
- **C-002**: Must deploy to ap-southeast-2 region specifically
- **C-003**: Must use HCP Terraform organization "hashi-demos-apj" and project "sandbox"
- **C-004**: Must use workspace name "sandbox_ec2demo-iac-agent"
- **C-005**: Must use t3.micro instance type for cost optimization
- **C-006**: Must deploy exactly 2 EC2 instances (no auto-scaling)
- **C-007**: Must use Amazon Linux 2023 AMI (not other Linux distributions)
- **C-008**: Must implement HTTPS termination at ALB (not end-to-end encryption)
- **C-009**: Must use Nginx as the web server (not Apache, Caddy, or other alternatives)
- **C-010**: Infrastructure must be fully automated via Terraform (no manual configuration steps)

## Dependencies

- **D-001**: AWS account access with permissions for EC2, ALB, VPC, IAM, and ACM resources
- **D-002**: HCP Terraform workspace "sandbox_ec2demo-iac-agent" must exist and be configured
- **D-003**: Default VPC must exist in ap-southeast-2 region with minimum 2 subnets in different AZs
- **D-004**: Terraform AWS provider version compatibility with HCP Terraform workspace
- **D-005**: Amazon Linux 2023 AMI availability in ap-southeast-2 region
- **D-006**: Internet connectivity for EC2 instances to download Nginx packages during user_data execution
- **D-007**: SSL certificate (either ACM-issued or self-signed) for HTTPS configuration
- **D-008**: HCP Terraform remote state storage for workspace state management

## Out of Scope

- **OS-001**: Custom VPC creation (must use existing default VPC)
- **OS-002**: Auto Scaling Group configuration (fixed 2-instance deployment)
- **OS-003**: Custom domain name and Route53 DNS configuration
- **OS-004**: CloudWatch custom metrics and advanced monitoring dashboards
- **OS-005**: WAF (Web Application Firewall) integration
- **OS-006**: CloudFront CDN distribution
- **OS-007**: RDS database backend or stateful application deployment
- **OS-008**: Multi-region deployment or disaster recovery configuration
- **OS-009**: Advanced Nginx configuration (reverse proxy, caching, custom modules)
- **OS-010**: CI/CD pipeline integration for application code deployment
- **OS-011**: SSH bastion host or Session Manager configuration
- **OS-012**: VPC Flow Logs or detailed network traffic analysis
- **OS-013**: Cost allocation tags or detailed cost monitoring
- **OS-014**: Backup and snapshot automation for EC2 instances
- **OS-015**: Container-based deployment (ECS, EKS) or serverless alternatives

## Clarifications

### Session 2025-12-17

This section documents autonomous best-practice decisions made during non-interactive clarification to resolve underspecified areas.

- Q: What specific ALB health check parameters should be used (interval, timeout, thresholds)? → A: Interval 30s, timeout 5s, healthy threshold 2, unhealthy threshold 2
- Q: Should HTTP port 80 on ALB redirect to HTTPS or be disabled? → A: Redirect HTTP to HTTPS (301 permanent redirect)
- Q: What SSL/TLS protocol versions and cipher suites are acceptable? → A: TLSv1.2 minimum, AWS ELBSecurityPolicy-TLS13-1-2-2021-06 policy
- Q: Should EC2 instances require IMDSv2 for enhanced security? → A: Yes, enforce IMDSv2 (http_tokens=required)
- Q: What content should the static HTML page display? → A: Simple success page showing instance ID and availability zone
- Q: Should ALB access logs be enabled for troubleshooting? → A: No (development environment, cost optimization)
- Q: What is the ALB target deregistration delay timeout? → A: 30 seconds (faster recovery during testing)
- Q: Should EC2 instances have detailed CloudWatch monitoring enabled? → A: No (basic monitoring sufficient for development)
- Q: What specific Nginx version or package should be installed? → A: Latest stable from Amazon Linux 2023 repositories
- Q: Should security groups have descriptions and name tags? → A: Yes, descriptive names and tags for resource identification
