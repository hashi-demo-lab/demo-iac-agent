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
  instance_names = {
    az1 = "ec2-web-az1"
    az2 = "ec2-web-az2"
  }

  # User data script for Nginx installation
  user_data_script = <<-EOF
    #!/bin/bash
    set -e

    # Update system packages
    dnf update -y

    # Install Nginx
    dnf install -y nginx

    # Retrieve instance metadata using IMDSv2
    TOKEN=$(curl -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
    INSTANCE_ID=$(curl -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/instance-id)
    AZ=$(curl -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/placement/availability-zone)

    # Create custom HTML page
    cat > /usr/share/nginx/html/index.html <<HTML
    <!DOCTYPE html>
    <html>
    <head>
        <title>EC2 Web Server</title>
        <style>
            body { font-family: Arial, sans-serif; margin: 50px; background: #f5f5f5; }
            .container { max-width: 800px; margin: 0 auto; background: white; padding: 40px; border-radius: 10px; box-shadow: 0 2px 10px rgba(0,0,0,0.1); }
            h1 { color: #232F3E; border-bottom: 3px solid #FF9900; padding-bottom: 10px; }
            .info { background: #f0f0f0; padding: 20px; border-radius: 5px; margin: 20px 0; }
            .info p { margin: 10px 0; font-size: 16px; }
            .label { font-weight: bold; color: #232F3E; }
            .value { color: #FF9900; }
        </style>
    </head>
    <body>
        <div class="container">
            <h1>EC2 Web Server - Running Successfully!</h1>
            <div class="info">
                <p><span class="label">Instance ID:</span> <span class="value">$INSTANCE_ID</span></p>
                <p><span class="label">Availability Zone:</span> <span class="value">$AZ</span></p>
                <p><span class="label">Timestamp:</span> <span class="value">$(date)</span></p>
                <p><span class="label">Web Server:</span> <span class="value">Nginx on Amazon Linux 2023</span></p>
            </div>
            <p>This web server is part of a highly available infrastructure with Application Load Balancer.</p>
        </div>
    </body>
    </html>
    HTML

    # Enable and start Nginx
    systemctl enable nginx
    systemctl start nginx
  EOF
}
