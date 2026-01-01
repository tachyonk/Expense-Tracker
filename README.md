# 💰 Expense Tracker

Full-stack expense tracking application with automated AWS deployment.

## 🏗️ Architecture

```
┌─────────────┐      ┌──────────────┐      ┌─────────────┐
│   React     │ ───> │  Spring Boot │ ───> │  PostgreSQL │
│  Frontend   │      │   Backend    │      │   Database  │
│  (Port 80)  │      │  (Port 8080) │      │             │
└─────────────┘      └──────────────┘      └─────────────┘
```

**Stack:**
- **Frontend:** React + Nginx
- **Backend:** Spring Boot (Java 17)
- **Database:** PostgreSQL
- **Infrastructure:** AWS (VPC, EC2, Auto Scaling)
- **CI/CD:** GitHub Actions
- **IaC:** Terraform
- **Containers:** Docker + DockerHub

## 🚀 Quick Start

### Local Development

```bash
# Clone the repository
git clone <your-repo-url>
cd pet-project

# Run with Docker Compose
docker-compose up -d
```

Application will be available at:
- Frontend: http://localhost
- Backend API: http://localhost:8080

### AWS Deployment

#### Initial Setup

1. **Configure AWS credentials** in GitHub Secrets:
   ```
   AWS_ACCESS_KEY_ID
   AWS_SECRET_ACCESS_KEY
   DOCKER_USERNAME
   DOCKER_PASSWORD
   DB_URL
   DB_USER
   DB_PASSWORD
   ```

2. **Create SSM parameters** in AWS:
   ```bash
   aws ssm put-parameter --name "/docker/username" --value "your-username" --type String
   aws ssm put-parameter --name "/docker/password" --value "your-password" --type SecureString
   aws ssm put-parameter --name "/expense-tracker/db_url" --value "jdbc:postgresql://..." --type SecureString
   aws ssm put-parameter --name "/expense-tracker/db_user" --value "dbuser" --type SecureString
   aws ssm put-parameter --name "/expense-tracker/db_password" --value "dbpass" --type SecureString
   ```

3. **Configure Terraform backend** (optional):
   ```bash
   cd terraform
   # Edit backend configuration in main.tf
   terraform init
   ```

#### Deploy Infrastructure

```bash
# Commit with [terraform] flag creates all infrastructure
git commit -m "Initial infrastructure setup [terraform]"
git push origin main
```

This creates:
- VPC with public/private subnets
- Internet Gateway and Route Tables
- Security Groups
- Launch Template
- Auto Scaling Group (2 instances by default)
- IAM roles for EC2

## 🔄 CI/CD Pipeline

Pipeline automatically triggers on push to `main` branch with 3 jobs:

### 1️⃣ Test & Build (always runs)
- ✅ Tests backend (Maven)
- 🏗️ Builds frontend (npm)
- 🐳 Creates Docker images
- 📦 Pushes to DockerHub with tags:
  - `frontend-latest` / `backend-latest`
  - `frontend-{commit-sha}` / `backend-{commit-sha}`

### 2️⃣ Terraform Deploy (conditional)
**Trigger:** Commit contains `[terraform]` or `[infrastructure]`

```bash
git commit -m "Update infrastructure [terraform]"
```

Executes `terraform apply` to update infrastructure.

### 3️⃣ Rolling Update (default)
**Skipped if:** commit contains `[skip-update]`, `[terraform]` or `[infrastructure]`

```bash
# Regular commit - triggers rolling update
git commit -m "Fix: user authentication bug"

# Skip update
git commit -m "Docs: update README [skip-update]"
```

**What happens:**
1. Updates Launch Template with new Docker images
2. Starts Instance Refresh in Auto Scaling Group
3. Gradually replaces instances (50% healthy minimum)
4. Zero-downtime deployment (5 min warmup per instance)

## 📝 Deployment Management

### Commit Strategies

| Commit Message | Action |
|----------------|--------|
| `"Feature: add expense categories"` | ✅ Build + 🔄 Rolling Update |
| `"Fix: backend validation [skip-update]"` | ✅ Build only |
| `"Update ASG settings [terraform]"` | ✅ Build + 🏗️ Terraform Apply |
| `"Infrastructure changes [infrastructure]"` | ✅ Build + 🏗️ Terraform Apply |

### Monitoring Deployment

```bash
# Check Instance Refresh status
aws autoscaling describe-instance-refreshes \
  --auto-scaling-group-name web-asg \
  --region eu-central-1

# View instance logs
ssh -i your-key.pem ec2-user@<instance-ip>
sudo tail -f /var/log/user-data.log
```

## 🛠️ Terraform Commands

```bash
cd terraform

# Initialize
terraform init

# Preview changes
terraform plan

# Apply changes
terraform apply

# Destroy infrastructure
terraform destroy

# Format code
terraform fmt
```

### Variables

Edit `terraform/variables.tf`:

```hcl
variable "asg_desired_capacity" {
  default = 2  # Number of instances
}

variable "instance_type" {
  default = "t2.micro"  # Instance type
}

variable "region" {
  default = "eu-central-1"  # AWS region
}
```

## 📊 Terraform Outputs

```bash
terraform output

# Example outputs:
# frontend_urls = ["http://3.123.45.67", "http://3.123.45.68"]
# backend_urls = ["http://3.123.45.67:8080", "http://3.123.45.68:8080"]
# autoscaling_group_name = "web-asg"
# vpc_id = "vpc-0123456789abcdef"
```

## 🔒 Security

- ✅ Secrets stored in GitHub Secrets
- ✅ Database credentials in AWS SSM Parameter Store
- ✅ IAM roles with minimal permissions
- ✅ Security Groups restrict access
- ⚠️ **TODO:** Configure HTTPS with ALB + Certificate Manager
- ⚠️ **TODO:** Restrict SSH access (currently 0.0.0.0/0)

## 📁 Project Structure

```
.
├── .github/workflows/
│   └── ci-cd.yml              # CI/CD Pipeline
├── backend-springboot/
│   ├── src/                   # Java sources
│   ├── Dockerfile             # Backend container
│   └── pom.xml                # Maven dependencies
├── frontend-react/
│   ├── src/                   # React components
│   ├── Dockerfile             # Frontend container
│   ├── nginx.conf             # Nginx configuration
│   └── package.json           # npm dependencies
├── terraform/
│   ├── main.tf                # Main configuration
│   ├── variables.tf           # Variables
│   └── output.tf              # Outputs
└── docker-compose.yml         # Local development
```

## 🐛 Troubleshooting

### Pipeline fails on tests
```bash
cd backend-springboot
./mvnw clean test -X  # Debug mode
```

### Instance Refresh not starting
```bash
# Check active refreshes
aws autoscaling describe-instance-refreshes \
  --auto-scaling-group-name web-asg
  
# Cancel active refresh
aws autoscaling cancel-instance-refresh \
  --auto-scaling-group-name web-asg
```

### Application not accessible after deploy
```bash
# SSH into instance
ssh -i your-key.pem ec2-user@<instance-ip>

# Check containers
docker ps
docker logs frontend
docker logs backend

# Check user-data script
sudo cat /var/log/user-data.log
```

### Docker images not updating
- Ensure images with `latest` tag are pushed to DockerHub
- Verify Launch Template updated to new version
- Instance Refresh replaces instances gradually (wait 5-10 minutes)

## 🎯 Roadmap

- [ ] Add Application Load Balancer
- [ ] Implement HTTPS with ACM
- [ ] Add CloudWatch monitoring & alarms
- [ ] Setup RDS PostgreSQL (currently external)
- [ ] Add Redis for caching
- [ ] Implement blue-green deployment
- [ ] Add unit & integration tests coverage
- [ ] Setup staging environment

## 📄 License

MIT License - free to use!

## 👨‍💻 Author

Built with ❤️ for learning AWS, Docker, Terraform and CI/CD practices.

MADE BY TACHYONK ⚡