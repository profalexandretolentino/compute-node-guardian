# Busca dinâmica da última Ubuntu 24.04 LTS oficial da Canonical
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# VPC dedicada para o laboratório
resource "aws_vpc" "guardian_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name    = "guardian-vpc"
    Project = "compute-node-guardian"
  }
}

resource "aws_internet_gateway" "guardian_igw" {
  vpc_id = aws_vpc.guardian_vpc.id

  tags = {
    Name    = "guardian-igw"
    Project = "compute-node-guardian"
  }
}

resource "aws_subnet" "guardian_public_subnet" {
  vpc_id                  = aws_vpc.guardian_vpc.id
  cidr_block              = "10.0.1.0/24"
  map_public_ip_on_launch = true

  tags = {
    Name    = "guardian-public-subnet"
    Project = "compute-node-guardian"
  }
}

resource "aws_route_table" "guardian_rt" {
  vpc_id = aws_vpc.guardian_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.guardian_igw.id
  }

  tags = {
    Name    = "guardian-public-rt"
    Project = "compute-node-guardian"
  }
}

resource "aws_route_table_association" "guardian_rta" {
  subnet_id      = aws_subnet.guardian_public_subnet.id
  route_table_id = aws_route_table.guardian_rt.id
}

# Security Group: apenas porta 8000 (API/Métricas) aberta, sem SSH (infra imutável)
resource "aws_security_group" "guardian_sg" {
  name        = "guardian-sg"
  description = "Permite acesso HTTP apenas na porta 8000 do compute-node-guardian"
  vpc_id      = aws_vpc.guardian_vpc.id

  ingress {
    description = "Compute Node Guardian API & Prometheus metrics"
    from_port   = 8000
    to_port     = 8000
    protocol    = "tcp"
    cidr_blocks = [var.allowed_cidr]
  }

  egress {
    description = "Saida liberada para apt, git clone e pull de imagens Docker"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name    = "guardian-sg"
    Project = "compute-node-guardian"
  }
}

# Instância EC2 com bootstrap automatizado via cloud-init (user_data)
resource "aws_instance" "guardian_node" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.guardian_public_subnet.id
  vpc_security_group_ids      = [aws_security_group.guardian_sg.id]
  associate_public_ip_address = true

  user_data = <<-EOT
              #!/bin/bash
              set -euxo pipefail
              export DEBIAN_FRONTEND=noninteractive

              apt-get update -y
              apt-get install -y docker.io git
              systemctl enable --now docker

              git clone ${var.repo_url} /opt/compute-node-guardian
              cd /opt/compute-node-guardian

              docker build -t compute-node-guardian:aws .
              docker run -d \
                --name guardian \
                --restart unless-stopped \
                -p 8000:8000 \
                compute-node-guardian:aws
              EOT

  tags = {
    Name    = "compute-node-guardian-ec2"
    Project = "compute-node-guardian"
  }
}
