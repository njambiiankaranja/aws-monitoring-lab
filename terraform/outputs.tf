output "web_url" {
  description = "Address of the web server"
  value       = "http://${aws_instance.web.public_ip}"
}

output "web_instance_id" {
  description = "Instance ID, used for Session Manager and alarms"
  value       = aws_instance.web.id
}