variable "region" {
  type    = string
  default = "eu-central-1"
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  type    = string
  default = "10.0.1.0/24"
}

variable "private_subnet_cidr" {
  type    = string
  default = "10.0.2.0/24"
}

variable "availability_zone" {
  type    = string
  default = "eu-central-1a"
}

variable "key_name" {
  type    = string
  default = "ssh-connect"
}

variable "instance_type" {
  type    = string
  default = "t3.micro"
}

variable "ami_id" {
  type    = string
  default = "ami-015f3aa67b494b27e"
}

variable "asg_desired_capacity" {
  type    = number
  default = 2
}

variable "asg_min_size" {
  type    = number
  default = 1
}

variable "asg_max_size" {
  type    = number
  default = 3
}

variable "frontend_image" {
  type        = string
  description = "Frontend Docker image"
  default     = "tachyonk/expense-tracker-frontend-backend:frontend-latest"
}

variable "backend_image" {
  type        = string
  description = "Backend Docker image"
  default     = "tachyonk/expense-tracker-frontend-backend:backend-latest"
}
