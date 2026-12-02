variable "aws_region" {
  description = "Região AWS para o provisionamento"
  type        = string
  default     = "us-east-2"
}

variable "instance_type" {
  description = "Tipo da instância EC2 (elegível ao Free Tier)"
  type        = string
  default     = "t3.micro"
}

variable "repo_url" {
  description = "URL HTTPS pública do repositório compute-node-guardian"
  type        = string
  default     = "https://github.com/profalexandretolentino/compute-node-guardian.git"
}

variable "allowed_cidr" {
  description = "CIDR autorizado a acessar a porta 8000 do agente (ideal: seu IP/32)"
  type        = string
  default     = "0.0.0.0/0"
}
