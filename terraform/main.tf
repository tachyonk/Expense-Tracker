# --------------------------
# Provider
# --------------------------
provider "aws" {
  region = var.region
}

terraform {
  backend "s3" {
    bucket         = "expense-tracker-prod-eu-central-1-terraform-state"
    key            = "pet-project/terraform.tfstate"
    region         = "eu-central-1"
    dynamodb_table = "expense-tracker-terraform-lock"
    encrypt        = true
  }
}

# --------------------------
# VPC
# --------------------------
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "main-vpc"
  }
}

# --------------------------
# Internet Gateway
# --------------------------
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-igw"
  }
}

# --------------------------
# Public Subnet
# --------------------------
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = var.availability_zone
  map_public_ip_on_launch = true

  tags = {
    Name = "public-subnet"
  }
}

# --------------------------
# Private Subnet
# --------------------------
resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.private_subnet_cidr
  availability_zone = var.availability_zone

  tags = {
    Name = "private-subnet"
  }
}

# --------------------------
# Route Table for public subnet
# --------------------------
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name = "public-rt"
  }
}

resource "aws_route_table_association" "public_assoc" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# --------------------------
# Network ACL
# --------------------------
resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  ingress {
    protocol   = "-1"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  egress {
    protocol   = "-1"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name = "main-nacl"
  }
}

# --------------------------
# Security Group
# --------------------------
resource "aws_security_group" "web-sg" {
  name        = "web-sg"
  description = "Allow HTTP, Backend API and SSH"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "Backend API"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "web-sg"
  }
  lifecycle {
    create_before_destroy = true
  }
}

# --------------------------
# IAM Role for EC2 instances (for SSM access)
# --------------------------
resource "aws_iam_role" "ec2_ssm_role" {
  name = "expense-tracker-ec2-ssm-role"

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

  tags = {
    Name = "EC2 SSM Role"
  }
}

resource "aws_iam_role_policy_attachment" "ssm_policy" {
  role       = aws_iam_role.ec2_ssm_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "expense-tracker-ec2-profile"
  role = aws_iam_role.ec2_ssm_role.name
}

# --------------------------
# Launch Template with User Data
# --------------------------
resource "aws_launch_template" "web" {
  name_prefix   = "web-lt-"
  image_id      = var.ami_id
  instance_type = var.instance_type
  key_name      = var.key_name

  iam_instance_profile {
    name = aws_iam_instance_profile.ec2_profile.name
  }

  user_data = base64encode(<<-EOF
#!/bin/bash
set -e

# Logging
exec > >(tee /var/log/user-data.log)
exec 2>&1

echo "Starting user-data script at $(date)"

# Update system
echo "Updating system packages..."
yum update -y

# Install Docker and AWS CLI
echo "Installing Docker and AWS CLI..."
yum install -y docker aws-cli

# Start and enable Docker
echo "Starting Docker service..."
systemctl start docker
systemctl enable docker

# Add ec2-user to docker group
usermod -a -G docker ec2-user

# Wait for Docker to be ready
echo "Waiting for Docker to be ready..."
sleep 5

# Fetch secrets from SSM Parameter Store
echo "Fetching secrets from SSM..."
DOCKER_USERNAME=$(aws ssm get-parameter --name "/docker/username" --query Parameter.Value --output text)
DOCKER_PASSWORD=$(aws ssm get-parameter --name "/docker/password" --with-decryption --query Parameter.Value --output text)
DB_URL=$(aws ssm get-parameter --name "/expense-tracker/db_url" --with-decryption --query Parameter.Value --output text)
DB_USER=$(aws ssm get-parameter --name "/expense-tracker/db_user" --with-decryption --query Parameter.Value --output text)
DB_PASSWORD=$(aws ssm get-parameter --name "/expense-tracker/db_password" --with-decryption --query Parameter.Value --output text)

# Login to DockerHub
echo "Logging into DockerHub..."
echo "$DOCKER_PASSWORD" | docker login -u "$DOCKER_USERNAME" --password-stdin

# Pull Docker images
echo "Pulling Docker images..."
docker pull ${var.frontend_image}
docker pull ${var.backend_image}

# Stop and remove existing containers (if any)
echo "Cleaning up old containers..."
docker stop frontend backend || true
docker rm frontend backend || true

# Create Docker network
docker network create app-network || true

# Run backend container
echo "Starting backend container..."
docker run -d \
  --name backend \
  --restart unless-stopped \
  --network app-network \
  -e DB_URL="$DB_URL" \
  -e DB_USER="$DB_USER" \
  -e DB_PASSWORD="$DB_PASSWORD" \
  ${var.backend_image}

# Run frontend container
echo "Starting frontend container..."
docker run -d \
  --name frontend \
  --restart unless-stopped \
  --network app-network \
  -p 80:80 \
  ${var.frontend_image}

# Verify containers are running
echo "Verifying containers..."
docker ps

# Setup log rotation for docker containers
echo "Setting up log rotation..."
cat > /etc/logrotate.d/docker-containers <<'LOGROTATE'
/var/lib/docker/containers/*/*.log {
  rotate 7
  daily
  compress
  missingok
  delaycompress
  copytruncate
}
LOGROTATE
echo "User-data script completed successfully at $(date)"
EOF
)

  network_interfaces {
    security_groups             = [aws_security_group.web-sg.id]
    associate_public_ip_address = true
  }

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = "web-instance"
    }
  }

  tags = {
    Name = "web-launch-template"
  }
}

# --------------------------
# Auto Scaling Group
# --------------------------
resource "aws_autoscaling_group" "web-asg" {
  desired_capacity    = var.asg_desired_capacity
  max_size            = var.asg_max_size
  min_size            = var.asg_min_size
  vpc_zone_identifier = [aws_subnet.public.id]

  launch_template {
    id      = aws_launch_template.web.id
    version = "$Latest"
  }

  health_check_type         = "EC2"
  health_check_grace_period = 300

  tag {
    key                 = "Name"
    value               = "web-asg-instance"
    propagate_at_launch = true
  }

  tag {
    key                 = "Environment"
    value               = "production"
    propagate_at_launch = true
  }
}