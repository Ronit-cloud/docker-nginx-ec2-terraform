
locals {
    name = "docker-instance"
    sg_group = "docker-sg"

  user_data = <<-EOF
    #!/bin/bash
    set -euxo pipefail

    dnf update -y
    dnf install -y docker

    systemctl enable --now docker

    docker pull nginx:alpine

    docker run -d \
      --restart unless-stopped \
      --name my-nginx \
      -p 80:80 \
      nginx:alpine
  EOF
}