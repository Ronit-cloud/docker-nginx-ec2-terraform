# Automated Docker Deployment on AWS EC2 using Terraform

![Terraform](https://img.shields.io/badge/Terraform-844FBA?logo=terraform&logoColor=white)
![AWS](https://img.shields.io/badge/AWS-EC2-FF9900?logo=amazonaws&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-2496ED?logo=docker&logoColor=white)
![Amazon Linux](https://img.shields.io/badge/Amazon%20Linux-2023-232F3E?logo=amazonaws&logoColor=white)

A beginner-friendly Infrastructure as Code project. Terraform provisions an Amazon EC2 instance in the Sydney region, and a startup script (EC2 user data) installs Docker and runs an **Nginx Alpine** container, with no manual setup on the server.

> **Note:** This is a learning project. Security shortcuts that are acceptable for a short-lived lab are listed honestly in [Known Limitations](#known-limitations).

---

## Table of Contents

1. [What This Project Does](#what-this-project-does)
2. [Architecture](#architecture)
3. [Implemented Features](#implemented-features)
4. [Tech Stack](#tech-stack)
5. [Repository Structure](#repository-structure)
6. [Prerequisites](#prerequisites)
7. [How It Works](#how-it-works)
8. [Deployment Guide](#deployment-guide)
9. [Verification](#verification)
10. [Cleanup](#cleanup)
11. [Troubleshooting and Lessons Learned](#troubleshooting-and-lessons-learned)
12. [Known Limitations](#known-limitations)
13. [Planned Improvements](#planned-improvements)
14. [Skills Demonstrated](#skills-demonstrated)
15. [Author](#author)

---

## What This Project Does

1. You run `terraform apply` from your own machine.
2. Terraform creates an EC2 instance, a security group and an SSH key pair in AWS.
3. When the instance boots for the first time, **cloud-init** runs a bash script (the *user data*).
4. That script installs Docker, pulls the `nginx:alpine` image from Docker Hub and starts it as a container on port 80.
5. You open the instance's public IP in a browser and see the Nginx welcome page.

---

## Architecture

```mermaid
flowchart LR
    Dev["Developer<br/>WSL Ubuntu + VS Code<br/>Terraform CLI"]

    subgraph AWS["AWS ap-southeast-2 (Sydney)"]
        KP["Key pair<br/>production-key"]
        subgraph VPC["Default VPC"]
            SG["Security group docker-sg<br/>Inbound: 80 and 22 from 0.0.0.0/0<br/>Outbound: all"]
            subgraph EC2["EC2 t3.micro - Amazon Linux 2023"]
                UD["user_data via cloud-init:<br/>install and start Docker"]
                C["Docker container my-nginx<br/>nginx:alpine, port 80"]
                UD --> C
            end
            SG --- EC2
        end
    end

    Hub[("Docker Hub<br/>nginx:alpine")]

    Dev -->|"terraform apply"| AWS
    KP -.->|"SSH key"| EC2
    Hub -->|"docker pull"| C
    User["Browser / curl"] -->|"HTTP :80"| C
    Dev -->|"SSH :22"| EC2
```

---

## Implemented Features

Everything below exists in the code in this repository.

- AWS provider pinned to version `6.75.0`, region `ap-southeast-2`
- SSH key pair `production-key`, created from a local public key file (`key-pair.pub`)
- Adopts the account's **default VPC** (`aws_default_vpc`)
- Security group `docker-sg`:
  - Inbound TCP 80 (HTTP) and TCP 22 (SSH) from `0.0.0.0/0`
  - All outbound traffic allowed
- EC2 instance:
  - Type `t3.micro`, Amazon Linux 2023 (hardcoded AMI ID)
  - Tags: `Name = docker-instance`, `environment = docker`
- User data bash script (run by cloud-init) that:
  - updates packages and installs Docker with `dnf`
  - enables and starts the Docker service
  - pulls `nginx:alpine`
  - runs the container `my-nginx` with `-d`, `--restart unless-stopped` and `-p 80:80`
- Terraform outputs: the instance public IP and public DNS name

Anything not listed here is **not implemented**. See [Planned Improvements](#planned-improvements).

---

## Tech Stack

| Area | Tool |
|---|---|
| Infrastructure as Code | Terraform (developed with 1.17.1), AWS provider 6.75.0 |
| Cloud | AWS EC2, default VPC, security groups, key pairs |
| Operating system | Amazon Linux 2023 |
| First-boot automation | Bash script via EC2 user data and cloud-init |
| Containers | Docker, `nginx:alpine` from Docker Hub |
| Local environment | WSL Ubuntu, VS Code |

---

## Repository Structure

```
.
├── README.md          # This file
├── .gitignore         # Keeps state files, keys and caches out of Git
├── .terraform.lock.hcl# Locks the AWS provider version (committed on purpose)
├── terraform.tf       # Provider requirement and region
├── EC2.tf             # Key pair, default VPC, security group, EC2 instance
├── variables.tf       # Local values: resource names and the user data script
├── outputs.tf         # Public IP and public DNS outputs
└── images/            # Screenshots used in this README
```

Terraform reads every `.tf` file in the folder as one configuration, so the file names are for organisation only.

---

## Prerequisites

- An AWS account and credentials configured locally (for example with `aws configure`). **Never put credentials in the repository.**
- [Terraform](https://developer.hashicorp.com/terraform/install) installed
- An SSH client (included in WSL Ubuntu)
- Permission to create EC2 resources in `ap-southeast-2`

---

## How It Works

1. **`terraform.tf`** tells Terraform to use the AWS provider, version 6.75.0, in the Sydney region.
2. **`EC2.tf`** declares the key pair, default VPC, security group and the instance. The instance receives the user data script and a reference to the security group and key pair.
3. **`variables.tf`** holds a `locals` block with the instance name, the security group name and the user data script written as a heredoc (`<<-EOF ... EOF`), so the whole script lives in one place.
4. **At first boot**, cloud-init runs the script as `root`. The script starts with `set -euxo pipefail`, which means:
   - `-e` stop at the first error
   - `-u` treat unset variables as errors
   - `-x` print every command, so the cloud-init log shows what ran
   - `-o pipefail` fail if any command in a pipeline fails
5. **`--restart unless-stopped`** makes Docker bring the container back after a reboot (Docker itself is enabled at boot with `systemctl enable --now docker`).
6. **`outputs.tf`** prints the public IP and DNS name after `terraform apply`.

User data shown in VS Code:

![User data script](images/02-user-data.png)

---

## Deployment Guide

Run these commands from the repository folder.

### 1. Generate an SSH key pair

The Terraform code reads `key-pair.pub`, so create it first. Keys are ignored by Git on purpose.

```bash
ssh-keygen -t ed25519 -f key-pair
```

This creates `key-pair` (private, keep it secret) and `key-pair.pub` (public).

### 2. Initialise Terraform

```bash
terraform init
```

Downloads the AWS provider and prepares the working folder.

### 3. Format and validate (recommended)

```bash
terraform fmt
terraform validate
```

`fmt` tidies code style. `validate` checks the configuration for mistakes, without contacting AWS.

### 4. Preview the changes

```bash
terraform plan
```

Shows what Terraform will create. Nothing is changed in AWS yet.

### 5. Apply

```bash
terraform apply
```

Type `yes` when prompted. Terraform creates the resources and prints `docker_instance_ip` and `docker_instance_dns`.

### 6. Wait for first boot

The instance shows as *running* before the user data script finishes. Allow a few minutes for Docker to install and Nginx to start.

### 7. Connect over SSH (optional)

```bash
chmod 400 key-pair
ssh -i key-pair ec2-user@<docker_instance_dns>
```

- `chmod 400` restricts the private key. SSH refuses keys that are readable by others.
- The first time you connect, SSH asks whether to trust the server's host key. This is normal; type `yes`.

---

## Verification

**Check the Terraform outputs:**

```bash
terraform output
```

**Open the page:** visit `http://<docker_instance_ip>` in a browser, or run:

```bash
curl http://<docker_instance_ip>
```

![Nginx welcome page](images/04-nginx-welcome.png)

**Check the container on the server:**

```bash
docker ps
docker images
```

![Docker container running](images/03-docker-ps.png)

**Check the first-boot script (if something looks wrong):**

```bash
sudo cloud-init status --long
sudo cat /var/log/cloud-init-output.log
```

---

## Cleanup

AWS resources cost money while they exist. Remove everything when you are done:

```bash
terraform destroy
```

Type `yes` to confirm. The instance, security group and key pair are removed. The default VPC is **adopted** by Terraform, not created by it, so it is removed from Terraform state but **not deleted** from your AWS account.

---

## Troubleshooting and Lessons Learned

This is a record of problems met while building the project. Not every entry was a software bug: several were syntax mistakes, permission issues or concepts still being learned, and one root cause was never fully identified. That is stated honestly below.

### Terraform

| Problem | Cause | Fix / lesson |
|---|---|---|
| Duplicate resource `aws_default_vpc.default` | The same resource was declared in two files (`EC2.tf` and `vpc.tf`). Terraform treats all `.tf` files in a folder as a single module. | Keep each resource in exactly one file. |
| Local values not recognised | The block was written as `local { }` instead of `locals { }`. | Use `locals { }` to define values. |
| Local value could not be read | Values were referenced by their bare name. | Reference them as `local.<name>`, for example `local.sg_group`. |
| Naming convention | A hyphen was used in a local name. Hyphens are legal in HCL, but underscores are the convention. | Use underscores for identifiers (`sg_group`). |
| Heredoc syntax and indentation | Unfamiliarity with how Terraform passes multi-line scripts. | `<<-EOF` allows an indented heredoc, and the closing `EOF` must be on its own line. |

### SSH

| Problem | Cause | Fix |
|---|---|---|
| SSH authentication failed | The connection used `key-pair.pub` (the public key). | Connect with the **private** key: `ssh -i key-pair ...` |
| "Unprotected private key file" | The key had permissions `0644`, which SSH rejects. | `chmod 400 key-pair` |
| Host authenticity prompt | Normal on the first connection to a new server. | Verify, then type `yes`. |

### cloud-init: Docker was not installed automatically

- **Symptom:** After the instance came up, Docker was not installed. cloud-init reported a failure in the `scripts-user` module.
- **Diagnosis:**

  ```bash
  sudo cloud-init status --long
  sudo cat /var/log/cloud-init-output.log
  sudo cat -n /var/lib/cloud/instance/scripts/part-001
  ```

  The last command shows the exact script cloud-init ran, with line numbers.
- **Root cause:** **Not conclusively identified.** The first look at the log showed only the end of the output, which says *that* the script failed but not *which command* failed. The failing command appears earlier in the log.
- **Lessons:**
  - Read the **full** `cloud-init-output.log`, not just the tail.
  - `set -x` (already in the script) prints every command, which makes the failing line easy to find.
  - User data runs **once, at first boot**. After editing the script, create a fresh instance, for example with `terraform apply -replace=aws_instance.my_instance`, so that it runs again.
- **Outcome:** The user data script in this repository is the version used for the working deployment shown in the screenshots.

### Docker: permission denied on `/var/run/docker.sock`

- **Symptom:** Running `docker ps` over SSH as `ec2-user` failed with a permission error on the Docker socket.
- **Cause:** `ec2-user` is not in the `docker` group, and the user data script does not add it.
- **Fix (manual step):**

  ```bash
  sudo usermod -aG docker ec2-user
  ```

  Then **log out and reconnect**, because group changes only apply to new sessions.
- **Status:** This is a manual step, not automated. See [Planned Improvements](#planned-improvements).

---

## Known Limitations

These reflect the current code and are documented so nobody mistakes the project for production-ready.

- **SSH (port 22) is open to the whole internet** (`0.0.0.0/0`).
- The Nginx container serves plain **HTTP only**, with no HTTPS.
- The **AMI ID is hardcoded**, so it can become outdated and is specific to this region.
- The security group is attached with `security_groups` (by name). In a VPC, `vpc_security_group_ids` is the recommended attribute.
- **No input variables.** Names, instance type and region are written directly in the code.
- The public IP is **not an Elastic IP**, so it changes if the instance is stopped and started.
- Terraform state is **local**, with no remote backend or locking.
- Adding `ec2-user` to the `docker` group is **manual**.
- The default VPC is used instead of a custom network.

---

## Planned Improvements

> **None of these are implemented yet.** This is a roadmap.

- [ ] Add `ec2-user` to the `docker` group inside the user data script
- [ ] Restrict SSH to my own IP address, or replace SSH with AWS Systems Manager Session Manager
- [ ] Use `vpc_security_group_ids` instead of `security_groups`
- [ ] Look up the latest Amazon Linux 2023 AMI with a data source instead of a hardcoded ID
- [ ] Introduce input variables (region, instance type, allowed CIDR) and outputs documentation
- [ ] Attach an Elastic IP for a stable address
- [ ] Store Terraform state remotely in S3 with state locking
- [ ] Enforce IMDSv2 and encrypt the root volume
- [ ] Build a custom VPC with public and private subnets
- [ ] Put an Application Load Balancer with HTTPS (ACM) in front of the instance
- [ ] Serve custom content instead of the default Nginx page
- [ ] Add a GitHub Actions workflow running `terraform fmt` and `terraform validate`

---

## Skills Demonstrated

- Writing Infrastructure as Code with Terraform (providers, resources, locals, outputs, lock file)
- Provisioning AWS networking and compute: key pairs, security groups, EC2, default VPC
- Automating first-boot configuration with user data and cloud-init
- Running containers with Docker (pull, run, restart policy, port mapping)
- Linux administration: `dnf`, `systemctl`, users and groups, file permissions
- Systematic debugging with logs (`cloud-init`) and documenting root causes honestly
- Repository hygiene: keeping state files, keys and credentials out of version control

---

## Author

**[Ronit Gupta]**
Aspiring DevOps / Cloud Engineer

- GitHub: [Ronit-cloud](https://github.com/your-username)
- LinkedIn: [www.linkedin.com/in/ronit-gupta-09b9303a1](https://www.linkedin.com/in/your-profile)
