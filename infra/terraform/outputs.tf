output "instance_id" {
  description = "ID da instância EC2 provisionada"
  value       = aws_instance.guardian_node.id
}

output "public_ip" {
  description = "IP público da instância EC2"
  value       = aws_instance.guardian_node.public_ip
}

output "health_url" {
  description = "Endpoint /health do agente na AWS"
  value       = "http://${aws_instance.guardian_node.public_ip}:8000/health"
}

output "status_url" {
  description = "Endpoint /status (JSON) do agente na AWS"
  value       = "http://${aws_instance.guardian_node.public_ip}:8000/status"
}

output "metrics_url" {
  description = "Endpoint /metrics (Prometheus) do agente na AWS"
  value       = "http://${aws_instance.guardian_node.public_ip}:8000/metrics"
}
