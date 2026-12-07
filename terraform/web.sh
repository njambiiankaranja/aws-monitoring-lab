#!/bin/bash
dnf install -y nginx
echo "<h1>monitoring lab</h1><p>This server is being monitored.</p>" > /usr/share/nginx/html/index.html
systemctl enable --now nginx