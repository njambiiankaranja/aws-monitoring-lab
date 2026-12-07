# Outside-in check: Route 53 requests the page every 30 seconds
resource "aws_route53_health_check" "web" {
  ip_address        = aws_instance.web.public_ip
  port              = 80
  type              = "HTTP"
  resource_path     = "/"
  request_interval  = 30
  failure_threshold = 3

  tags = {
    Name = "${var.project_name}-web-http"
  }
}

resource "aws_cloudwatch_metric_alarm" "http_down" {
  alarm_name          = "${var.project_name}-http-down"
  alarm_description   = "The web page is not answering from the internet."
  namespace           = "AWS/Route53"
  metric_name         = "HealthCheckStatus"
  dimensions          = { HealthCheckId = aws_route53_health_check.web.id }
  statistic           = "Minimum"
  period              = 60
  evaluation_periods  = 2
  threshold           = 1
  comparison_operator = "LessThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]
}

# Count 5xx responses (server errors) from the nginx access log
resource "aws_cloudwatch_log_metric_filter" "http_5xx" {
  name           = "${var.project_name}-http-5xx"
  log_group_name = aws_cloudwatch_log_group.nginx_access.name
  pattern        = "[ip, id, user, timestamp, request, status=5*, bytes, referer, agent]"

  metric_transformation {
    name          = "Http5xx"
    namespace     = "Monlab"
    value         = "1"
    default_value = "0"
  }
}

# Count 4xx responses (client errors, such as scans and bad links)
resource "aws_cloudwatch_log_metric_filter" "http_4xx" {
  name           = "${var.project_name}-http-4xx"
  log_group_name = aws_cloudwatch_log_group.nginx_access.name
  pattern        = "[ip, id, user, timestamp, request, status=4*, bytes, referer, agent]"

  metric_transformation {
    name          = "Http4xx"
    namespace     = "Monlab"
    value         = "1"
    default_value = "0"
  }
}

resource "aws_cloudwatch_metric_alarm" "http_5xx" {
  alarm_name          = "${var.project_name}-http-5xx"
  alarm_description   = "The web server returned a 5xx error."
  namespace           = "Monlab"
  metric_name         = "Http5xx"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  threshold           = 0
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_metric_alarm" "http_4xx_burst" {
  alarm_name          = "${var.project_name}-http-4xx-burst"
  alarm_description   = "More than 20 client errors in one minute. Possible scan or broken link."
  namespace           = "Monlab"
  metric_name         = "Http4xx"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  threshold           = 20
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]
}