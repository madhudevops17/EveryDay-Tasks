# Day 2: Terraform Learning (29 Nov 2026)

## What I did today
1. Finished **Step 2**: why we need Terraform, Terraform vs other IaC tools, Terraform editions
2. Learned **Step 3**: how Terraform works internally (Core, Provider, State)
3. Deep dive: the 3 blocks of a `.tf` file, and which component (Core or Provider) uses each one
4. **Hands-on:** created my **first EC2 instance with Terraform** in `ap-south-1` (Mumbai)

---

## Progress Tracker

| Step | Topic | Status |
|---|---|---|
| 1 | What is IaC, and how it differs from shell scripts / CLI | Done (Day 1) |
| 2 | What is Terraform and why we need it | Done (Day 2) |
| 3 | How Terraform works internally (Core, Providers, State) | Done (Day 2) |
| 4 | Terraform commands and how they work inside | Next |
| 5 | First Terraform project on local machine (no AWS) | Not started |
| 6 | Moving the project to AWS | Started early: first EC2 created |
| 7 | Production strategy (remote state, modules, environments, CI/CD) | Not started |

---

## Step 2 recap: Why we need Terraform (6 reasons)
1. **One tool for every platform** (AWS, Azure, GCP, GitHub...) through providers
2. **Preview before changing** with `terraform plan`
3. **It remembers** what it created (state)
4. **It works out the order itself** (and runs independent resources in parallel)
5. **Reusable code** with modules
6. **Huge community and job demand**

| Tool | Clouds | Language |
|---|---|---|
| Terraform | All | HCL |
| OpenTofu | All | HCL (open-source fork) |
| CloudFormation | AWS only | YAML / JSON |
| AWS CDK | AWS only | Python, TypeScript... |
| Pulumi | All | Python, TypeScript, Go... |

Editions: **Terraform CLI** (free, what I use), **HCP Terraform** (hosted, old name Terraform Cloud), **Terraform Enterprise** (self-hosted).

---

## Step 3: How Terraform works internally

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

| Component | Role |
|---|---|
| **Core** | The brain: reads `.tf` files, reads state, compares, builds the dependency graph, decides. Does NOT know AWS. |
| **Provider** | The translator: plugin that talks to one platform's API. Downloaded by `terraform init`. |
| **State** | The memory: JSON file connecting code names to real resources. |

**Analogy:** Core is a manager who speaks only English. Each provider is a translator (one speaks "AWS", another speaks "Azure").

### Three-way comparison
| | Represents |
|---|---|
| Code (`.tf`) | What I WANT |
| State (`.tfstate`) | What Terraform THINKS exists |
| Real infrastructure | What ACTUALLY exists |

---

## Deep dive: the 3 blocks of a `.tf` file (EC2 example)

```hcl
# PART 1: terraform block -> used by CORE during init
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"   # download from Registry: owner hashicorp, provider aws
      version = "~> 6.0"          # any 6.x, but not 7.0
    }
  }
}

# PART 2: provider block -> used by the PROVIDER during plan/apply
provider "aws" {
  region = "ap-south-1"
}

# PART 3: resource block -> CORE decides, PROVIDER creates
resource "aws_instance" "my_first_tf_ec2" {
  ami           = "ami-xxxxxxxxxxxx"   # AMI IDs are different in every region
  instance_type = "t2.micro"

  tags = {
    Name = "madhu-ec2"
  }
}
```

### Why each block exists
| Block | Purpose | Who uses it | When |
|---|---|---|---|
| `terraform { required_providers }` | "Shopping list": which plugin + which version to download | Core | `terraform init` |
| `provider "aws" { }` | Instructions for the plugin (which region) | Provider | `plan` / `apply` |
| `resource "aws_instance" "..."` | The actual thing I want | Core decides, Provider creates | `plan` / `apply` |

### Important points
- **Credentials are never written in `.tf` files.** The AWS provider finds them like the AWS CLI does: environment variables, then `~/.aws/credentials` (from `aws configure`), then IAM role.
- **How Core picks the provider:** from the resource type prefix. `aws_instance` goes to the `aws` provider, `github_repository` to the `github` provider.
- **Local name vs Name tag:**
  - `my_first_tf_ec2` = Terraform's internal name. Used in code as `aws_instance.my_first_tf_ec2` and in state. AWS never sees it.
  - `Name = "madhu-ec2"` = tag shown in the AWS console.
- **File names don't matter to Core.** It reads ALL `.tf` files in the folder and joins them. (So `dayone.tf` and `daytwo.tf` in the same folder are one project!)
- `terraform {}` and `provider {}` are needed only **once** per project, even with many resources.

### Timeline: who does what
| Command | What happens |
|---|---|
| Write `main.tf` | Just a text file. Nothing in AWS yet. |
| `terraform init` | Core reads `required_providers`, downloads the AWS plugin into `.terraform/`, writes exact version in `.terraform.lock.hcl`. Provider is downloaded but not running. |
| `terraform plan` | Core reads all `.tf` files, starts the provider, passes `region`. Provider finds credentials and validates arguments. Core reads state (empty), result: `+ create`. Nothing created yet. |
| `terraform apply` | Core tells provider "create". Provider calls EC2 `RunInstances` API in ap-south-1, waits until running, returns ID/IPs. Core saves them in `terraform.tfstate`. |

---

## Hands-on lab: my first EC2 with Terraform

### Result
```
aws_instance.my_first_tf_ec2: Creating...
aws_instance.my_first_tf_ec2: Still creating... [00m10s elapsed]
aws_instance.my_first_tf_ec2: Creation complete after 13s [id=i-093e20689a6cedf2e]

Apply complete! Resources: 1 added, 0 changed, 0 destroyed.
```

### What I observed in the plan output
- `+` before every line means **create**
- `region = "ap-south-1"`, and the `Name = "madhu-ec2"` tag matches my code
- **`(known after apply)`**: values like `subnet_id`, `security_groups`, `private IP` are decided by AWS only when the instance is actually created, so Terraform cannot know them during `plan`
- `tags_all`: my tags + any default tags from the provider
- `Plan: 1 to add, 0 to change, 0 to destroy.`
- Terraform asked for `yes` before making changes
- I didn't give a subnet or security group, so AWS used the **default VPC, default subnet and default security group** in ap-south-1

### Files in my project folder after apply
| File / Folder | What it is | Push to GitHub? |
|---|---|---|
| `.terraform/` | Downloaded AWS provider plugin (large binary) | **No** |
| `.terraform.lock.hcl` | Exact provider version used | **Yes** (so everyone uses the same version) |
| `dayone.tf`, `daytwo.tf` | My code | **Yes** |
| `terraform.tfstate` | State: Terraform's memory of what exists | **No** (can contain sensitive data) |
| `terraform.tfstate.backup` | The **previous** state, saved automatically before each change | **No** |

---

## Revision questions (with answers)

1. **Why do we need both `terraform {}` and `provider "aws" {}`?**
   `terraform {}` tells Core *which* plugin and version to download (used at `init`). `provider "aws" {}` *configures* that plugin, e.g. the region (used at `plan`/`apply`).

2. **How does Core know `aws_instance` goes to the AWS provider?**
   From the prefix before the first `_` in the resource type: `aws`.

3. **Difference between `"my_first_tf_ec2"` and `Name = "madhu-ec2"`?**
   The first is Terraform's internal name (code + state). The second is a tag visible in the AWS console.

4. **When is the provider downloaded, and when does it talk to AWS?**
   Downloaded at `terraform init`. Talks to AWS at `terraform plan` (reads/validates) and `terraform apply` (creates).

5. **What does `(known after apply)` mean?**
   AWS decides that value at creation time, so Terraform can only know it after `apply`.

---

## Key terms learned today

| Term | Meaning |
|---|---|
| **Terraform Core** | Main program: reads code, compares, decides |
| **Provider** | Plugin that talks to one platform's API |
| **Terraform Registry** | Online store of providers and modules (registry.terraform.io) |
| **`required_providers`** | List of providers + versions a project needs |
| **`~> 6.0`** | Version constraint: any 6.x, not 7.0 |
| **Resource type** | What kind of thing, e.g. `aws_instance` |
| **Local name** | Terraform's internal name for a resource |
| **Resource address** | `type.local_name`, e.g. `aws_instance.my_first_tf_ec2` |
| **`.terraform/`** | Folder with downloaded providers |
| **`.terraform.lock.hcl`** | Records exact provider versions |
| **`terraform.tfstate.backup`** | Previous version of the state |
| **`(known after apply)`** | Value AWS decides at creation time |

---

## Next session (Day 3)
- **Step 4:** Terraform commands in depth: `init`, `fmt`, `validate`, `plan`, `apply`, `destroy`, `show`, `state list`, and what happens inside each
- Look inside `terraform.tfstate` for my EC2
- Practice: change the instance tag, see `~ update` in plan