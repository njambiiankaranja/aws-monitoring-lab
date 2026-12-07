#!/bin/bash
dnf install -y nginx amazon-cloudwatch-agent
echo "<h1>monitoring lab</h1><p>This server is being monitored.</p>" > /usr/share/nginx/html/index.html
systemctl enable --now nginx
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl -a fetch-config -m ec2 -c ssm:AmazonCloudWatch-monlab -s