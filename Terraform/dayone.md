# Terraform Learning Journey: Zero to Advanced

My personal notes while learning Terraform and Infrastructure as Code (IaC), from scratch to production level.

---

## Progress Tracker

| Step | Topic | Status |
|---|---|---|
| 1 | What is IaC, and how it differs from shell scripts / CLI | Done |
| 2 | What is Terraform and why we need it | In progress (finished "What is Terraform?") |
| 3 | How Terraform works internally (Core, Providers, State) | Not started |
| 4 | Terraform commands and how they work inside | Not started |
| 5 | First Terraform project on local machine (no AWS) | Not started |
| 6 | Moving the project to AWS | Not started |
| 7 | Production strategy (remote state, modules, environments, CI/CD) | Not started |

### Full course roadmap (after the basics)
- HCL language: blocks, arguments, data types
- Resources, data sources, dependencies
- Variables, outputs, locals, tfvars
- State in depth: remote backend (S3), locking, drift
- `count`, `for_each`, `lifecycle`, `depends_on`
- Expressions and functions: conditions, `for`, `dynamic` blocks
- Real project: VPC + subnets + IGW + EC2 + nginx
- Modules
- Environments: workspaces vs folders
- Import, `moved`, `removed`, refactoring
- Quality and security: tflint, checkov, `terraform test`
- CI/CD: GitHub Actions + OIDC to AWS
- Real-world patterns: multi-account, Terragrunt intro
- Capstone: 3-tier app (VPC, ALB, Auto Scaling, RDS)
- Interview preparation

---

## Step 1: What is IaC?

### What is "infrastructure"?
Everything an application needs to run: servers (EC2), networks (VPC, subnets), storage (S3), databases (RDS), load balancers, IAM roles, DNS records, etc.

### Three ways to create infrastructure

#### 1. Manual (AWS Console)
Log in and click through the console.
- Easy to learn
- Slow and easy to make mistakes
- No record of what was done
- Cannot repeat exactly for staging / prod

#### 2. Scripting (Shell + AWS CLI)
```bash
#!/bin/bash
VPC_ID=$(aws ec2 create-vpc --cidr-block 10.0.0.0/16 --query 'Vpc.VpcId' --output text)
SUBNET_ID=$(aws ec2 create-subnet --vpc-id $VPC_ID --cidr-block 10.0.1.0/24 --query 'Subnet.SubnetId' --output text)
aws ec2 run-instances --image-id ami-xxxx --instance-type t2.micro --subnet-id $SUBNET_ID
```

Problems with shell scripts:

| Situation | What the shell script does |
|---|---|
| Run it twice | Creates duplicates (2nd VPC, 2nd subnet, 2nd EC2) |
| Fails at line 3 | Half-created resources left behind; re-running creates more duplicates |
| Change t2.micro to t2.small | Must write new commands to find and modify the instance |
| Delete everything | Must write a separate delete script in reverse order |
| Someone changes something in the console | Script never knows |
| Order of creation | Must manage it yourself |
| "What exists right now?" | No answer, because the script has no memory |

> **Key point:** A script only knows how to run steps. It does NOT know what exists.

The CLI is still useful for quick one-time tasks (checking, listing, small fixes). The problems start when you use it to **manage** infrastructure over time.

#### 3. Infrastructure as Code (IaC)
Describe the final result in a file. The tool makes reality match it.

```hcl
resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "app" {
  vpc_id     = aws_vpc.main.id
  cidr_block = "10.0.1.0/24"
}

resource "aws_instance" "web" {
  ami           = "ami-xxxx"
  instance_type = "t2.micro"
  subnet_id     = aws_subnet.app.id
}
```

| Situation | What IaC does |
|---|---|
| Run it twice | Nothing, because it already matches |
| Fails halfway | Re-run it, and only the missing parts are created |
| Change t2.micro to t2.small | Edit one word; the tool updates the instance |
| Delete everything | One command |
| Someone changes something in the console | Detected and shown (**drift**) |
| Order of creation | Automatic (subnet uses VPC ID, so VPC is created first) |
| "What exists right now?" | The tool keeps a record (**state**) |

### Imperative vs Declarative

**Analogy: ordering food**
- **Imperative (HOW):** You go into the kitchen and tell the cook every step: break 2 eggs, add salt, cook 3 minutes...
- **Declarative (WHAT):** You tell the waiter "One omelette, please." The kitchen works out the steps.

**Example: "I want 2 EC2 instances"**

Imperative (AWS CLI):
```bash
aws ec2 run-instances --image-id ami-xxxx --count 2 --instance-type t2.micro
```
- Run once: 2 instances
- Run again: **4 instances** (it just repeats the step)

Declarative (Terraform):
```hcl
resource "aws_instance" "web" {
  count         = 2
  ami           = "ami-xxxx"
  instance_type = "t2.micro"
}
```
- Run once: 2 instances
- Run again: **no change** (2 exist, 2 wanted)
- Change to `count = 3`: creates **only 1 more**
- Change to `count = 1`: **deletes 1**

| | Imperative | Declarative |
|---|---|---|
| You write | The steps (HOW) | The end result (WHAT) |
| Run twice | Repeats the action, so duplicates | No change if already matching |
| Changes | You write the logic yourself | Tool calculates add / change / delete |
| Examples | Bash + AWS CLI, Python boto3 | Terraform, CloudFormation |

> **Remember:** Imperative = "do this, then this". Declarative = "make it look like this".

**Idempotent:** running something many times gives the same result as running it once. Terraform is idempotent. (Common interview word!)

### How Terraform solves the CLI problems

| CLI problem | Terraform's answer |
|---|---|
| No preview | `terraform plan` |
| Creates duplicates | Declarative, so re-running changes nothing |
| No memory | State file (`terraform.tfstate`) |
| Cannot detect manual changes | `plan` detects drift |
| Hard to delete everything | `terraform destroy` |

### Types of IaC tools

| Purpose | Tools |
|---|---|
| **Provisioning**: creating infrastructure | Terraform, OpenTofu, CloudFormation, AWS CDK, Pulumi |
| **Configuration management**: setting up software inside servers | Ansible, Chef, Puppet |

Example: Terraform creates the EC2 instance, then Ansible installs and configures nginx inside it. Many companies use both.

### Benefits of IaC (interview answer)
1. **Consistency:** dev, staging and prod come from the same code
2. **Speed:** a full environment in minutes
3. **Version control:** Git history, PR reviews, easy rollback
4. **Documentation:** the code shows exactly what exists
5. **Disaster recovery:** rebuild everything from code
6. **Cost control:** destroy test environments when not needed

> Note: IaC does NOT replace AWS knowledge. Terraform only does what you write, so you still need to understand VPCs, subnets, security groups, etc.

### Step 1 Quiz (with answers)

1. **A shell script fails at line 3 of 5. You fix it and run it again. What happens?**
   Lines 1 and 2 run again and create duplicate resources, because the script has no memory.

2. **What does "declarative" mean?**
   You describe the final result you want, and the tool works out the steps.

3. **You run the same Terraform code twice with no changes. What happens?**
   Nothing changes, because reality already matches the code (idempotent).

4. **A teammate changes an EC2 instance type in the console. Who detects it?**
   Terraform, by comparing code + state with real AWS during `plan` (drift detection). A shell script never knows.

5. **Create RDS + install Docker inside EC2: which tools?**
   Terraform for RDS (provisioning), Ansible for Docker (configuration management).

6. **Which is NOT a benefit of IaC?**
   "You never need to understand AWS anymore." You still need AWS knowledge.

---

## Step 2: What is Terraform, and why do we need it?

### What is Terraform?
Terraform is an IaC tool. You write what infrastructure you want in simple text files, and Terraform creates, updates or deletes it for you.

| | |
|---|---|
| **Made by** | HashiCorp (now part of IBM) |
| **Language** | HCL (HashiCorp Configuration Language). Simple and easy to read, not a programming language like Python. |
| **File extension** | `.tf` |
| **Style** | Declarative (you describe what you want) |
| **Works with** | AWS, Azure, GCP, GitHub, Kubernetes, Docker, Cloudflare, Datadog and thousands more |
| **Cost** | The Terraform CLI is free to use |

### Next session: continue from here
- Why we need Terraform (6 reasons)
- Terraform vs other IaC tools
- Terraform editions (CLI, HCP Terraform, Enterprise)
- Real-world example
- Step 2 quiz

---

## Key Terms So Far

| Term | Meaning |
|---|---|
| **IaC** | Infrastructure as Code: managing infrastructure using code files |
| **Imperative** | Writing the steps (HOW) |
| **Declarative** | Describing the end result (WHAT) |
| **Idempotent** | Running many times = same result as running once |
| **State** | Terraform's record (memory) of what it created |
| **Drift** | When real infrastructure differs from the code (e.g. a manual console change) |
| **Provider** | Plugin that lets Terraform talk to a platform (e.g. AWS) |
| **HCL** | HashiCorp Configuration Language, the language of `.tf` files |
| **Provisioning** | Creating infrastructure |
| **Configuration management** | Setting up software inside servers |