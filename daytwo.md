# Terraform Learning Journey: Zero to Advanced

My personal notes while learning Terraform and Infrastructure as Code (IaC), from scratch to production level.

---

## Progress Tracker

| Step | Topic | Status |
|---|---|---|
| 1 | What is IaC, and how it differs from shell scripts / CLI | Done |
| 2 | What is Terraform and why we need it | Done |
| 3 | How Terraform works internally (Core, Providers, State) | In progress |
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

### Why do we need Terraform? (6 reasons)

**1. One tool for every platform**
Without Terraform, each platform has its own tool (AWS: CloudFormation, Azure: ARM/Bicep, GCP: Deployment Manager). With Terraform: one language, one workflow, everywhere. You can even manage AWS + Cloudflare + GitHub in the same project, using **providers** (plugins).

**2. Preview before changing (`plan`)**
```
+ create   aws_instance.web
~ update   aws_security_group.app
- destroy  aws_s3_bucket.old
Plan: 1 to add, 1 to change, 1 to destroy.
```
No surprises in production. The AWS CLI has nothing like this.

**3. It remembers (state)**
The state file tells Terraform what already exists (no duplicates), what to update or delete, and when someone changed something manually (drift).

**4. It works out the order itself**
```hcl
resource "aws_subnet" "app" {
  vpc_id = aws_vpc.main.id    # subnet needs the VPC ID, so VPC is created first
}
```
Independent resources (e.g. S3 bucket + IAM role) are created in parallel, which is faster.

**5. Reusable code (modules)**
Write the VPC once as a module and reuse it for dev, staging and prod, like a function in programming.

**6. Huge community and job demand**
The Terraform Registry (registry.terraform.io) has thousands of providers and modules. Terraform is one of the most requested DevOps / cloud skills.

### Terraform vs other IaC tools

| Tool | Clouds | Language | Note |
|---|---|---|---|
| **Terraform** | All (multi-cloud) | HCL | Most popular, biggest community |
| **OpenTofu** | All | HCL | Free open-source fork of Terraform |
| **CloudFormation** | AWS only | YAML / JSON | AWS-native, AWS manages state |
| **AWS CDK** | AWS only | Python, TypeScript... | Generates CloudFormation |
| **Pulumi** | All | Python, TypeScript, Go... | IaC with real programming languages |

If a company is 100% AWS, CloudFormation is also fine. But Terraform skills work at any company, on any cloud.

### Terraform editions

| Edition | What it is |
|---|---|
| **Terraform CLI** | Free command-line tool (what we use) |
| **HCP Terraform** (old name: Terraform Cloud) | Hosted service: stores state, runs plans, team features |
| **Terraform Enterprise** | Self-hosted version for big companies |

### Real-world example
- **Without Terraform:** 2 hours of clicking for a staging environment, nobody remembers the settings, staging and prod drift apart, bugs appear only in prod.
- **With Terraform:** reuse prod code, set `env = "staging"`, `terraform apply`. About 10 minutes later staging is identical to prod, and everything is in Git.

### Step 2 Summary
1. Terraform is a **declarative IaC tool** written in **HCL**.
2. It works with **any platform** through **providers**.
3. We need it for **plan** (preview), **state** (memory), **automatic ordering**, **modules** (reuse) and **consistency**.

---

## Step 3: How Terraform works internally

### The 3 main parts

```
   Your .tf files  (what you WANT)
         |
         v
 +----------------+        +----------------+   API calls   +---------+
 | Terraform Core | -----> |  AWS Provider  | ------------> |   AWS   |
 |   (the brain)  |        |  (translator)  |               |         |
 +----------------+        +----------------+               +---------+
         |
         v
  terraform.tfstate  (what Terraform REMEMBERS)
```

**1. Terraform Core (the brain)**
The `terraform` program you install. It reads `.tf` files, reads the state, compares, builds the dependency graph and decides what to create / update / delete. Core does NOT know how to talk to AWS.

**2. Provider (the translator)**
A plugin that converts Terraform's requests into real API calls for one platform (AWS provider, Azure provider, GitHub provider...).
- Downloaded from the Terraform Registry by `terraform init`
- Stored in the `.terraform/` folder
- Exact version recorded in `.terraform.lock.hcl` (so the whole team uses the same version)

**3. State (the memory)**
A JSON file (`terraform.tfstate`) that maps names in your code to real resources:
```
aws_s3_bucket.demo  ->  bucket "madhu-demo-123", ARN arn:aws:s3:::madhu-demo-123
```
Without state, Terraform cannot know which real bucket belongs to which code block.

### The three-way comparison

| | What it represents |
|---|---|
| **Code** (`.tf`) | What you WANT |
| **State** (`.tfstate`) | What Terraform THINKS exists |
| **Real infrastructure** | What ACTUALLY exists |

`plan` compares all three and shows the difference. `apply` makes reality match the code, then updates the state.

### What happens inside `terraform plan` / `apply`
1. **Read code:** load all `.tf` files in the folder
2. **Read state:** what was created before
3. **Refresh:** ask AWS (via the provider) what really exists now
4. **Compare:** code vs real, to find what to add / change / delete
5. **Build graph:** work out the order from dependencies
6. **Show plan:** `+` create, `~` update, `-` delete, `-/+` replace
7. **Apply** (only for `apply`, after you type `yes`): provider makes API calls, independent resources run in parallel
8. **Save state:** write the new details into `terraform.tfstate`

### Key terms (Step 3)

| Term | Meaning |
|---|---|
| **Terraform Core** | The main program that reads code, compares and decides |
| **Provider** | Plugin that talks to one platform's API |
| **Terraform Registry** | Online store of providers and modules |
| **`.terraform/`** | Folder where downloaded providers are stored |
| **`.terraform.lock.hcl`** | Records exact provider versions |
| **Refresh** | Checking real infrastructure to update Terraform's view |
| **Dependency graph** | The order Terraform works out from references between resources |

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