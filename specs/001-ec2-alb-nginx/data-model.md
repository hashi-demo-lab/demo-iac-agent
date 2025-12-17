# Data Model: EC2 Web Server Infrastructure with ALB

**Feature Branch**: `001-ec2-alb-nginx`
**Date**: 2025-12-17
**Phase**: 1 - Design & Contracts
**Architecture**: Module-First (Private Registry)

## Overview

This document defines the Terraform module-based resource model, dependencies, and data flow for the EC2 ALB Nginx infrastructure. It follows the **module-first architecture** principle, using verified private modules from the HCP Terraform registry (`app.terraform.io/hashi-demos-apj`).

## Module-First Architecture

### Private Registry Modules (Verified via MCP)

| Module | Version | Source | Purpose |
|--------|---------|--------|---------|
| ALB | v10.1.0 | `app.terraform.io/hashi-demos-apj/alb/aws` | Load balancer, listeners, target groups, integrated SG |
| EC2-Instance | v6.1.4 | `app.terraform.io/hashi-demos-apj/ec2-instance/aws` | EC2 instances with integrated SG |
| Security-Group | v5.3.1 | `app.terraform.io/hashi-demos-apj/security-group/aws` | Available for EC2 SG (optional) |

**Decision**: Use integrated security group creation from ALB module (`create_security_group = true`) and separate security-group module for EC2 instances to enable precise inter-module SG references.

## Resource Dependency Graph (Module-Based)

```
┌─────────────────────────────────────────────────────────────────────────┐
│                         Terraform Data Sources                          │
│  (Read-only queries to existing AWS infrastructure)                    │
└─────────────────────────────────────────────────────────────────────────┘
                                    │
                                    ↓
┌─────────────────────────────────────────────────────────────────────────┐
│ data.aws_default_vpc.default                                           │
│   - VPC ID reference for default VPC in ap-southeast-2                 │
│   - Used by: modules (ALB, EC2, Security Group)                        │
└─────────────────────────────────────────────────────────────────────────┘
                                    │
                    ┌───────────────┴───────────────┐
                    ↓                               ↓
┌──────────────────────────────────┐  ┌──────────────────────────────────┐
│ data.aws_subnets.default         │  │ EC2 Module ami_ssm_parameter     │
│   - Subnet IDs in 2 AZs          │  │   - Uses SSM parameter lookup    │
│   - ap-southeast-2a              │  │   - /aws/service/ami-amazon-     │
│   - ap-southeast-2b              │  │     linux-latest/al2023-ami-...  │
└──────────────────────────────────┘  └──────────────────────────────────┘
                    │                               │
                    └───────────────┬───────────────┘
                                    ↓
┌─────────────────────────────────────────────────────────────────────────┐
│                     Self-Signed Certificate Chain                       │
│                  (TLS provider resources)                               │
└─────────────────────────────────────────────────────────────────────────┘
                                    │
                    ┌───────────────┼───────────────┐
                    ↓               ↓               ↓
┌──────────────────────┐  ┌──────────────────────┐  ┌──────────────────────┐
│ tls_private_key      │→ │ tls_self_signed_cert │→ │ aws_acm_certificate  │
│   - RSA 2048         │  │   - 1 year validity  │  │   - Imported cert    │
│   - Private key PEM  │  │   - CN: alb.example  │  │   - Used by ALB      │
└──────────────────────┘  └──────────────────────┘  └──────────────────────┘
                                                                │
                                                                ↓
┌─────────────────────────────────────────────────────────────────────────┐
│                    PRIVATE REGISTRY MODULES                             │
│           (app.terraform.io/hashi-demos-apj/*)                         │
└─────────────────────────────────────────────────────────────────────────┘
                                    │
         ┌──────────────────────────┼──────────────────────────┐
         ↓                          ↓                          ↓
┌─────────────────────┐  ┌─────────────────────┐  ┌─────────────────────┐
│ module.ec2_sg       │  │ module.ec2_web["0"] │  │ module.ec2_web["1"] │
│ security-group/aws  │  │ ec2-instance/aws    │  │ ec2-instance/aws    │
│ v5.3.1              │  │ v6.1.4              │  │ v6.1.4              │
│                     │  │                     │  │                     │
│ Ingress:            │→ │ - subnet: 2a        │  │ - subnet: 2b        │
│ - 80/tcp from ALB   │  │ - SG: module.ec2_sg │  │ - SG: module.ec2_sg │
│ Egress:             │  │ - IMDSv2: required  │  │ - IMDSv2: required  │
│ - 443/tcp to 0.0.0.0│  │ - user_data: Nginx  │  │ - user_data: Nginx  │
└─────────────────────┘  └─────────────────────┘  └─────────────────────┘
         │                          │                          │
         │                          └────────────┬─────────────┘
         │                                       ↓
         │              ┌─────────────────────────────────────────────────┐
         │              │ module.alb (alb/aws v10.1.0)                    │
         │              │   - Type: application                           │
         │              │   - create_security_group: true                 │
         │              │   - Integrated SG: 443/80 from 0.0.0.0/0       │
         │              │   - Internal: false (internet-facing)          │
         └─────────────→│                                                 │
                        │ Target Groups (internal to module):            │
                        │   - Protocol: HTTP, Port: 80                   │
                        │   - Health check: /, 30s interval, 5s timeout  │
                        │   - targets: module.ec2_web[*].id              │
                        │                                                 │
                        │ Listeners (internal to module):                │
                        │   - HTTPS 443: forward to target group         │
                        │   - HTTP 80: redirect to HTTPS (301)           │
                        │   - TLS Policy: ELBSecurityPolicy-TLS13-1-2    │
                        └─────────────────────────────────────────────────┘
                                       │
                                       ↓
                        ┌─────────────────────────────────────────────────┐
                        │ Module Outputs                                  │
                        │   - alb_dns_name                               │
                        │   - target_group_arn                           │
                        │   - security_group_id (ALB)                    │
                        │   - instance_ids                               │
                        └─────────────────────────────────────────────────┘
```

## Module Definitions

### 1. Data Sources (Required for Module Inputs)

#### 1.1 data.aws_default_vpc.default

**Purpose**: Reference existing default VPC in ap-southeast-2 region.

**Attributes Used**:
- `id`: VPC ID for all module `vpc_id` inputs

**Dependencies**: None (data source)

**Terraform Configuration**:
```hcl
data "aws_default_vpc" "default" {}
```

#### 1.2 data.aws_subnets.default

**Purpose**: Query subnets in default VPC across two availability zones.

**Attributes Used**:
- `ids`: List of subnet IDs for EC2 placement and ALB attachment

**Dependencies**:
- `data.aws_default_vpc.default.id`

**Terraform Configuration**:
```hcl
data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_default_vpc.default.id]
  }

  filter {
    name   = "availability-zone"
    values = ["ap-southeast-2a", "ap-southeast-2b"]
  }
}
```

**Note**: AMI lookup is handled internally by the EC2 module via `ami_ssm_parameter`.

### 2. TLS Certificate Resources

#### 2.1 tls_private_key.alb_cert

**Purpose**: Generate RSA private key for self-signed certificate.

**Terraform Configuration**:
```hcl
resource "tls_private_key" "alb_cert" {
  algorithm = "RSA"
  rsa_bits  = 2048
}
```

#### 2.2 tls_self_signed_cert.alb_cert

**Purpose**: Generate self-signed certificate for ALB HTTPS listener.

**Terraform Configuration**:
```hcl
resource "tls_self_signed_cert" "alb_cert" {
  private_key_pem = tls_private_key.alb_cert.private_key_pem

  subject {
    common_name = "alb.example.com"
  }

  validity_period_hours = 8760  # 1 year

  allowed_uses = [
    "key_encipherment",
    "digital_signature",
    "server_auth",
  ]
}
```

#### 2.3 aws_acm_certificate.alb_cert

**Purpose**: Import self-signed certificate into AWS Certificate Manager.

**Terraform Configuration**:
```hcl
resource "aws_acm_certificate" "alb_cert" {
  private_key      = tls_private_key.alb_cert.private_key_pem
  certificate_body = tls_self_signed_cert.alb_cert.cert_pem

  lifecycle {
    create_before_destroy = true
  }
}
```

### 3. module.ec2_sg (Security Group Module)

**Source**: `app.terraform.io/hashi-demos-apj/security-group/aws`
**Version**: `5.3.1`

**Purpose**: Create security group for EC2 instances with controlled ingress from ALB.

**Key Inputs**:
```hcl
module "ec2_sg" {
  source  = "app.terraform.io/hashi-demos-apj/security-group/aws"
  version = "5.3.1"

  name        = "ec2-web-sg"
  description = "Security group for EC2 web instances"
  vpc_id      = data.aws_default_vpc.default.id

  # Ingress: HTTP from ALB only (SG reference added after ALB module creation)
  ingress_with_source_security_group_id = [
    {
      from_port                = 80
      to_port                  = 80
      protocol                 = "tcp"
      description              = "HTTP from ALB"
      source_security_group_id = module.alb.security_group_id
    }
  ]

  # Egress: HTTPS for package installation
  egress_with_cidr_blocks = [
    {
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      description = "HTTPS outbound for package installation"
      cidr_blocks = "0.0.0.0/0"
    }
  ]

  tags = local.common_tags
}
```

**Key Outputs**:
- `security_group_id`: Referenced by EC2 module

### 4. module.ec2_web (EC2 Instance Module)

**Source**: `app.terraform.io/hashi-demos-apj/ec2-instance/aws`
**Version**: `6.1.4`

**Purpose**: Deploy EC2 instances running Nginx across two availability zones using for_each.

**Key Inputs**:
```hcl
module "ec2_web" {
  source   = "app.terraform.io/hashi-demos-apj/ec2-instance/aws"
  version  = "6.1.4"
  for_each = toset(["az1", "az2"])

  name = "ec2-web-${each.key}"

  # AMI via SSM parameter (latest Amazon Linux 2023)
  ami_ssm_parameter = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"

  instance_type = "t3.micro"
  subnet_id     = element(data.aws_subnets.default.ids, each.key == "az1" ? 0 : 1)

  # Security (no public IP, use external SG)
  associate_public_ip_address = false
  create_security_group       = false
  vpc_security_group_ids      = [module.ec2_sg.security_group_id]

  # IMDSv2 enforcement
  metadata_options = {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  # User data for Nginx
  user_data = local.user_data_script

  # Monitoring
  monitoring = false  # Basic monitoring (cost optimization)

  tags = merge(local.common_tags, {
    Name = "ec2-web-${each.key}"
  })
}
```

**Key Outputs**:
- `id`: Instance IDs for ALB target attachment
- `private_ip`: Private IP addresses

### 5. module.alb (ALB Module)

**Source**: `app.terraform.io/hashi-demos-apj/alb/aws`
**Version**: `10.1.0`

**Purpose**: Deploy Application Load Balancer with HTTPS termination, target groups, and listeners.

**Key Inputs**:
```hcl
module "alb" {
  source  = "app.terraform.io/hashi-demos-apj/alb/aws"
  version = "10.1.0"

  name               = "ec2-web-alb"
  load_balancer_type = "application"
  vpc_id             = data.aws_default_vpc.default.id
  subnets            = data.aws_subnets.default.ids

  # Internet-facing
  internal = false

  # Security Group (integrated)
  create_security_group = true
  security_group_ingress_rules = {
    https_from_internet = {
      from_port   = 443
      to_port     = 443
      ip_protocol = "tcp"
      cidr_ipv4   = "0.0.0.0/0"
      description = "HTTPS from internet"
    }
    http_from_internet = {
      from_port   = 80
      to_port     = 80
      ip_protocol = "tcp"
      cidr_ipv4   = "0.0.0.0/0"
      description = "HTTP from internet (redirect)"
    }
  }
  security_group_egress_rules = {
    http_to_targets = {
      from_port                    = 80
      to_port                      = 80
      ip_protocol                  = "tcp"
      referenced_security_group_id = module.ec2_sg.security_group_id
      description                  = "HTTP to EC2 targets"
    }
  }

  # Development settings
  enable_deletion_protection = false

  # Target Groups
  target_groups = {
    web = {
      name             = "ec2-web-tg"
      protocol         = "HTTP"
      port             = 80
      target_type      = "instance"
      deregistration_delay = 30

      health_check = {
        enabled             = true
        healthy_threshold   = 2
        unhealthy_threshold = 2
        timeout             = 5
        interval            = 30
        path                = "/"
        protocol            = "HTTP"
        matcher             = "200"
      }

      # Target attachments
      targets = {
        az1 = { target_id = module.ec2_web["az1"].id, port = 80 }
        az2 = { target_id = module.ec2_web["az2"].id, port = 80 }
      }
    }
  }

  # Listeners
  listeners = {
    https = {
      port            = 443
      protocol        = "HTTPS"
      ssl_policy      = "ELBSecurityPolicy-TLS13-1-2-2021-06"
      certificate_arn = aws_acm_certificate.alb_cert.arn

      forward = {
        target_group_key = "web"
      }
    }
    http = {
      port     = 80
      protocol = "HTTP"

      redirect = {
        port        = "443"
        protocol    = "HTTPS"
        status_code = "HTTP_301"
      }
    }
  }

  tags = local.common_tags
}
```

**Key Outputs**:
- `dns_name`: Public DNS endpoint for accessing the application
- `arn`: ALB ARN
- `security_group_id`: ALB security group ID (for EC2 SG ingress rule)

## Data Flow Diagrams

### Traffic Flow: User Request to EC2 Instance (Module-Based)

```
┌────────────┐
│   User     │
│  Browser   │
└─────┬──────┘
      │
      │ 1. HTTPS GET https://module.alb.dns_name
      │
      ↓
┌─────────────────────────────────────────────────────┐
│  Internet Gateway (Default VPC)                     │
└─────┬───────────────────────────────────────────────┘
      │
      │ 2. Route to ALB subnet
      │
      ↓
┌─────────────────────────────────────────────────────┐
│  module.alb (Application Load Balancer)             │
│  Source: app.terraform.io/hashi-demos-apj/alb/aws   │
│  Version: 10.1.0                                    │
│  - Integrated SG: allows 443/80 from 0.0.0.0/0     │
│  - Listener: HTTPS on 443                           │
│  - TLS Termination (TLS 1.2+)                       │
└─────┬───────────────────────────────────────────────┘
      │
      │ 3. Decrypt HTTPS → HTTP
      │    Select healthy target from target group
      │    (Round-robin or least outstanding requests)
      │
      ↓
┌─────────────────────────────────────────────────────┐
│  module.alb.target_groups["web"]                    │
│  - Health check: / every 30s                        │
│  - Registered targets: ec2_web["az1"], ec2_web["az2"]│
└─────┬───────────────────────────────────────────────┘
      │
      │ 4. Forward HTTP request to selected instance
      │
      ├──────────────────────┬──────────────────────┐
      ↓                      ↓                      ↓
┌──────────────────────┐   ┌──────────────────────┐
│ module.ec2_web["az1"]│   │ module.ec2_web["az2"]│
│ ap-southeast-2a      │   │ ap-southeast-2b      │
│ Source: ec2-instance │   │ Source: ec2-instance │
│ - SG: module.ec2_sg  │   │ - SG: module.ec2_sg  │
│ - Port 80            │   │ - Port 80            │
└─────┬────────────────┘   └─────┬────────────────┘
      │                          │
      │ 5. Nginx processes request
      │
      ↓
┌─────────────────────────────────────────────────────┐
│  Nginx Web Server                                   │
│  - Serves /usr/share/nginx/html/index.html          │
│  - HTML contains instance ID and AZ from IMDSv2     │
└─────┬───────────────────────────────────────────────┘
      │
      │ 6. HTTP 200 response with HTML
      │
      ↓
   (Response flows back through ALB to user)
```

### Instance Initialization Flow (Module-Based)

```
┌─────────────────────────────────────────────────────┐
│  Terraform Apply                                    │
│  - module.ec2_web["az1"] and ["az2"] created        │
│  - user_data script passed via module input         │
└─────┬───────────────────────────────────────────────┘
      │
      ↓
┌─────────────────────────────────────────────────────┐
│  module.ec2_web Instance Boot (Amazon Linux 2023)   │
│  - AMI from ami_ssm_parameter lookup                │
│  - cloud-init executes user_data script             │
└─────┬───────────────────────────────────────────────┘
      │
      │ 1. dnf update -y
      │
      ↓
┌─────────────────────────────────────────────────────┐
│  Internet Gateway → Amazon Linux Repos              │
│  - module.ec2_sg egress allows 443 to 0.0.0.0/0     │
└─────┬───────────────────────────────────────────────┘
      │
      │ 2. dnf install -y nginx
      │
      ↓
┌─────────────────────────────────────────────────────┐
│  IMDSv2 Metadata Service (169.254.169.254)          │
│  - Token-based (metadata_options.http_tokens=required)│
└─────┬───────────────────────────────────────────────┘
      │
      │ 3. Retrieve instance ID and AZ
      │    TOKEN=$(curl -X PUT "http://169.254.169.254/latest/api/token" ...)
      │    INSTANCE_ID=$(curl -H "X-aws-ec2-metadata-token: $TOKEN" ...)
      │    AZ=$(curl -H "X-aws-ec2-metadata-token: $TOKEN" ...)
      │
      ↓
┌─────────────────────────────────────────────────────┐
│  Create Custom HTML Page                            │
│  - /usr/share/nginx/html/index.html                 │
│  - Display instance ID: i-xxxxxxxxxxxxx             │
│  - Display AZ: ap-southeast-2a                      │
└─────┬───────────────────────────────────────────────┘
      │
      │ 4. systemctl enable nginx
      │    systemctl start nginx
      │
      ↓
┌─────────────────────────────────────────────────────┐
│  Nginx Running on Port 80                           │
│  - HTTP server listening on 0.0.0.0:80              │
└─────┬───────────────────────────────────────────────┘
      │
      │ 5. module.alb begins health checks
      │    GET http://instance-private-ip/ every 30s
      │
      ↓
┌─────────────────────────────────────────────────────┐
│  Instance Registered as Healthy                     │
│  - After 2 consecutive successful checks (60s)      │
│  - Begins receiving production traffic              │
└─────────────────────────────────────────────────────┘
```

### Health Check State Machine

```
         ┌─────────────┐
         │   INITIAL   │ (Instance just registered)
         └──────┬──────┘
                │
                │ Wait for first health check (0-30s)
                │
                ↓
         ┌─────────────┐
    ┌───│  CHECKING   │
    │   └──────┬──────┘
    │          │
    │          │ Success count < 2
    │          ├──────────────────┐
    │          │                  │
    │          │ 2 consecutive    │ 1 failure resets
    │          │ successes        │ success count
    │          │                  │
    │          ↓                  ↓
    │   ┌─────────────┐    ┌─────────────┐
    │   │   HEALTHY   │    │  UNHEALTHY  │
    │   └──────┬──────┘    └──────┬──────┘
    │          │                  │
    │          │ 2 consecutive    │ 2 consecutive
    │          │ failures         │ successes
    │          │                  │
    │          ↓                  ↓
    │   ┌─────────────┐    ┌─────────────┐
    │   │  UNHEALTHY  │    │   HEALTHY   │
    │   └──────┬──────┘    └──────┬──────┘
    │          │                  │
    └──────────┴──────────────────┘
                │
                │ Deregistration triggered
                │
                ↓
         ┌─────────────┐
         │  DRAINING   │ (30s delay, completes in-flight requests)
         └──────┬──────┘
                │
                │ After 30 seconds
                │
                ↓
         ┌─────────────┐
         │   UNUSED    │ (Removed from load balancing)
         └─────────────┘

Health Check Parameters:
- Interval: 30 seconds
- Timeout: 5 seconds
- Healthy threshold: 2 consecutive successes
- Unhealthy threshold: 2 consecutive failures
- Path: /
- Expected response: 200
```

## Variable Definitions

### Input Variables

| Variable Name | Type | Required | Default | Description | Validation |
|--------------|------|----------|---------|-------------|------------|
| aws_region | string | Yes | - | AWS region for deployment | Must be "ap-southeast-2" |
| environment | string | Yes | - | Environment name | Must be one of: dev, staging, prod |
| instance_type | string | No | "t3.micro" | EC2 instance type | Must be valid EC2 instance type |
| availability_zones | list(string) | No | ["ap-southeast-2a", "ap-southeast-2b"] | Availability zones for deployment | Must be 2 AZs in ap-southeast-2 |
| health_check_interval | number | No | 30 | Health check interval in seconds | Must be >= 5 and <= 300 |
| health_check_timeout | number | No | 5 | Health check timeout in seconds | Must be < interval |
| deregistration_delay | number | No | 30 | Target deregistration delay in seconds | Must be >= 0 and <= 3600 |
| enable_deletion_protection | bool | No | false | Enable ALB deletion protection | - |
| common_tags | map(string) | No | {} | Common tags for all resources | - |

### Computed Values (Locals)

```hcl
locals {
  # Common tags applied to all resources
  common_tags = merge(
    var.common_tags,
    {
      Environment = var.environment
      ManagedBy   = "Terraform"
      Application = "ec2-web-infrastructure"
      Project     = "001-ec2-alb-nginx"
    }
  )

  # Instance names for easier identification
  instance_names = [
    "ec2-web-az1",
    "ec2-web-az2"
  ]

  # User data script template
  user_data_script = templatefile("${path.module}/user-data.sh.tpl", {
    region = var.aws_region
  })
}
```

### Output Values (Module-Based)

| Output Name | Value | Description | Sensitive |
|-------------|-------|-------------|-----------|
| alb_dns_name | module.alb.dns_name | ALB public DNS endpoint | No |
| alb_arn | module.alb.arn | ALB ARN | No |
| alb_security_group_id | module.alb.security_group_id | ALB security group ID | No |
| target_group_arns | module.alb.target_groups["web"].arn | Target group ARN | No |
| instance_ids | values(module.ec2_web)[*].id | List of EC2 instance IDs | No |
| instance_private_ips | values(module.ec2_web)[*].private_ip | List of EC2 private IPs | No |
| ec2_security_group_id | module.ec2_sg.security_group_id | EC2 security group ID | No |
| certificate_arn | aws_acm_certificate.alb_cert.arn | ACM certificate ARN | No |
| access_url | "https://${module.alb.dns_name}" | Complete HTTPS URL for accessing the application | No |

## Resource Naming Convention

All resources follow the naming pattern: `<prefix>-<resource-type>-<purpose>[-<index>]`

| Resource Type | Name Pattern | Example |
|--------------|--------------|---------|
| Security Group | `<prefix>-<purpose>` | alb-web, ec2-web |
| EC2 Instance | `ec2-web-<index>` | ec2-web-0, ec2-web-1 |
| Load Balancer | `ec2-web-alb` | ec2-web-alb |
| Target Group | `ec2-web-tg` | ec2-web-tg |
| Certificate | `alb-cert` | alb-cert |

## State Dependencies and Constraints (Module-Based)

### Creation Order

1. **Phase 1**: Data sources and TLS resources (no dependencies)
   - data.aws_default_vpc
   - data.aws_subnets
   - tls_private_key
   - tls_self_signed_cert
   - aws_acm_certificate

2. **Phase 2**: Modules with no inter-module dependencies
   - module.ec2_sg (Security Group module)

3. **Phase 3**: Modules with dependencies on Phase 2
   - module.ec2_web["az1"] and ["az2"] (depends on module.ec2_sg)

4. **Phase 4**: ALB module (depends on Phase 2 and 3)
   - module.alb (depends on module.ec2_sg, module.ec2_web[*], aws_acm_certificate)

**Note**: Module-first architecture simplifies dependency management. Terraform handles internal module resource ordering automatically.

### Destruction Order

Terraform automatically handles destruction in reverse dependency order:

1. **Phase 1**: ALB module
   - module.alb (includes listeners, target groups, ALB, security group)

2. **Phase 2**: EC2 instances
   - module.ec2_web["az1"]
   - module.ec2_web["az2"]

3. **Phase 3**: Security groups and certificates
   - module.ec2_sg
   - aws_acm_certificate

4. **Phase 4**: TLS resources
   - tls_self_signed_cert
   - tls_private_key

### Constraints and Considerations

1. **Module Internal Dependencies**: Each module manages its internal resource dependencies automatically
2. **Inter-Module Dependencies**:
   - module.ec2_sg → module.alb (security group reference)
   - module.ec2_web[*] → module.alb (target attachment)
3. **Immutable Resources**: EC2 instances replaced on AMI or subnet changes (handled by module)
4. **State Locking**: HCP Terraform workspace handles state locking automatically
5. **Resource Limits**: Default AWS limits sufficient for 2-instance deployment
6. **Concurrent Operations**: Modules parallelize internal resource creation

## Validation Rules

### Pre-Deployment Validation

1. **VPC Validation**:
   - Default VPC exists in ap-southeast-2
   - Minimum 2 subnets in different AZs
   - Internet gateway attached

2. **IAM Permissions**:
   - EC2 describe and create permissions
   - ELB create and configure permissions
   - ACM import certificate permissions

3. **Resource Limits**:
   - EC2 instance limit >= 2 in region
   - VPC security group limit not exceeded
   - ALB limit not exceeded in region

### Post-Deployment Validation

1. **Instance Health**:
   - Both module.ec2_web instances in "running" state
   - Both instances pass ALB health checks within 120 seconds
   - IMDSv2 enforced on all instances (metadata_options.http_tokens = "required")

2. **Load Balancer**:
   - module.alb in "active" state
   - HTTPS and HTTP listeners configured and active
   - Target group has 2 healthy targets (module.ec2_web["az1"], module.ec2_web["az2"])

3. **Security**:
   - No public IPs assigned to EC2 instances (associate_public_ip_address = false)
   - module.ec2_sg ingress only allows HTTP from module.alb.security_group_id
   - module.alb security group restricts egress to module.ec2_sg only
   - TLS 1.2+ enforced on HTTPS listener (ELBSecurityPolicy-TLS13-1-2-2021-06)

4. **Functional**:
   - HTTPS endpoint returns 200 status: `curl -k https://$(terraform output -raw alb_dns_name)`
   - HTML page displays instance metadata (ID and AZ)
   - HTTP requests redirect to HTTPS with 301

---

**Document Version**: 2.0 (Module-First Architecture)
**Last Updated**: 2025-12-17
**Architecture**: Private Registry Modules (app.terraform.io/hashi-demos-apj)
**Modules Used**: ALB v10.1.0, EC2-Instance v6.1.4, Security-Group v5.3.1
