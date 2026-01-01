# --------------------------
# VPC
# --------------------------
output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

# --------------------------
# Subnets
# --------------------------
output "public_subnet_id" {
  description = "ID of the public subnet"
  value       = aws_subnet.public.id
}

output "private_subnet_id" {
  description = "ID of the private subnet"
  value       = aws_subnet.private.id
}

# --------------------------
# Internet Gateway
# --------------------------
output "igw_id" {
  description = "ID of the Internet Gateway"
  value       = aws_internet_gateway.igw.id
}

# --------------------------
# Route Table
# --------------------------
output "public_route_table_id" {
  description = "ID of the public route table"
  value       = aws_route_table.public.id
}

# --------------------------
# Security Group
# --------------------------
output "web_sg_id" {
  description = "ID of the web security group"
  value       = aws_security_group.web-sg.id
}

# --------------------------
# Launch Template
# --------------------------
output "launch_template_id" {
  description = "ID of the launch template"
  value       = aws_launch_template.web.id
}

output "launch_template_latest_version" {
  description = "Latest version of the launch template"
  value       = aws_launch_template.web.latest_version
}

# --------------------------
# Auto Scaling Group
# --------------------------
output "autoscaling_group_id" {
  description = "ID of the auto scaling group"
  value       = aws_autoscaling_group.web-asg.id
}

output "autoscaling_group_name" {
  description = "Name of the auto scaling group"
  value       = aws_autoscaling_group.web-asg.name
}

# --------------------------
# Instance Information
# --------------------------
data "aws_instances" "asg_instances" {
  filter {
    name   = "tag:aws:autoscaling:groupName"
    values = [aws_autoscaling_group.web-asg.name]
  }

  filter {
    name   = "instance-state-name"
    values = ["running"]
  }

  depends_on = [aws_autoscaling_group.web-asg]
}

output "instance_ids" {
  description = "IDs of all instances in the ASG"
  value       = data.aws_instances.asg_instances.ids
}

output "instance_ips" {
  description = "Public IPs of all instances in the ASG"
  value       = data.aws_instances.asg_instances.public_ips
}

output "frontend_urls" {
  description = "URLs to access the frontend application"
  value       = [for ip in data.aws_instances.asg_instances.public_ips : "http://${ip}"]
}

output "backend_urls" {
  description = "URLs to access the backend API"
  value       = [for ip in data.aws_instances.asg_instances.public_ips : "http://${ip}:8080"]
}