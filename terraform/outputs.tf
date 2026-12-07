output "web_url" {
  description = "Address of the web server"
  value       = "http://${aws_instance.web.public_ip}"
}

output "web_instance_id" {
  description = "Instance ID, used for Session Manager and alarms"
  value       = aws_instance.web.id
}
output "dashboard_url" {
  description = "Link to the CloudWatch dashboard"
  value       = "https://${var.aws_region}.console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#dashboards:name=${aws_cloudwatch_dashboard.main.dashboard_name}"
}