# aws-monitoring-lab

A small web server on AWS with monitoring built around it using Terraform, then deliberately broken to measure how fast the monitoring notices. The goal is to practise the daily work of a monitoring or cloud support role: setting up alerts, reading a dashboard, responding to an incident, and finding out which alarms are noisy.

## What is built

One EC2 instance (Amazon Linux 2023, t3.micro) running nginx, in the default VPC. Port 80 is open to the internet. There is no SSH port; shell access is through Session Manager only.

| Layer | What it does |
|---|---|
| CloudWatch agent | Sends memory and disk metrics and the nginx access and error logs to CloudWatch. Its config is stored in SSM Parameter Store. |
| Metric alarms | CPU, memory, disk and instance status check |
| Outside-in check | A Route 53 health check requests the page every 30 seconds from outside AWS |
| Log metric filters | Count HTTP 5xx and 4xx responses from the nginx access log |
| SNS | Every alarm and every recovery is emailed |
| Dashboard | One CloudWatch dashboard (`monlab-overview`) defined in code |

22 resources in total, created with `terraform apply` and removed with `terraform destroy`. State is kept in an S3 backend.

## Alarms

| Alarm | Metric | Fires when | Missing data |
|---|---|---|---|
| monlab-status-check-failed | EC2 StatusCheckFailed | above 0 for 2 of 2 minutes | breaching |
| monlab-cpu-high | CPUUtilization | average above 70 for 2 of 2 five-minute periods | not breaching |
| monlab-memory-high | mem_used_percent | above 80 for 3 minutes | not breaching |
| monlab-disk-high | disk_used_percent | above 80 for 2 minutes | not breaching |
| monlab-http-down | Route 53 HealthCheckStatus | below 1 for 2 of 2 minutes | not breaching |
| monlab-http-5xx | Http5xx (log filter) | any 5xx in 1 minute | not breaching |
| monlab-http-4xx-burst | Http4xx (log filter) | more than 20 in 1 minute | not breaching |

## Break-it drills

Times are taken from the `Timestamp:` line of the alarm emails and from `date -u` in the server shell, all in UTC.

### Drill 1: stop nginx

| Event | Time (UTC) |
|---|---|
| nginx stopped (`date -u` just before the stop) | 14:59:27 |
| ALARM email, monlab-http-down | 15:03:22 |
| nginx restarted | about 15:04:07 |
| OK email | 15:08:22 |

- Detection time: 3 minutes 55 seconds.
- Outage: about 4 minutes 40 seconds.
- The OK email arrived about 4 minutes 15 seconds after the restart.
- The alarm reason named two one-minute datapoints below 1 (15:01 and 15:02). Detection time is the sum of three delays: the health check needs 3 failed checks 30 seconds apart, the metric is grouped into one-minute buckets, and the alarm needs 2 of those buckets.
- In the browser the failure showed as `ERR_CONNECTION_REFUSED`, meaning the server was up but nothing was listening on port 80. A dead server would have timed out instead.
- The same drill on an earlier deployment of the lab also fired and recovered (OK email at 09:25:09 UTC, about 3 minutes after the restart).

### Drill 2: 404 burst

40 requests to a page that does not exist were sent from the server with a curl loop.

| Event | Time (UTC) |
|---|---|
| Alarm datapoint (one-minute bucket) | 15:08:00, value 41 |
| ALARM email, monlab-http-4xx-burst | 15:09:53 |
| OK email | 15:10:53 |

- The burst happened inside the 15:08 minute, so detection took between about 1 and 2 minutes. I did not record the exact start time of the loop, so I cannot give a tighter figure.
- The OK email arrived exactly one minute after the alarm, once the next bucket showed 0.

### Not run

Filling the disk (monlab-disk-high) and burning CPU (monlab-cpu-high) are set up and the alarms exist, but I did not run those two drills, so I make no detection-time claims for them.

## What the testing showed

1. **Startup false alarm.** The status-check alarm goes into ALARM right after every deployment and recovers about 6 minutes later (OK email at 14:59:07 UTC for a server launched about 14:53). The alarm treats missing data as breaching, and a new instance has no status-check data yet. This happened on both deployments.
2. **Recovery emails from missing data.** On the first deployment the memory alarm sent an OK email only because the agent had not reported yet. An OK email does not always mean something was fixed.
3. **Detection is minutes, not seconds.** A 4-minute outage detection time is acceptable for a lab. For a service where that is too slow, each of the three delays in drill 1 could be shortened.
4. **Short outages can be caught but only just.** A 3-minute outage on the first deployment still produced an ALARM and an OK, so the monitor sits close to the edge of what it can see.

### Tuning I would make (not applied)

- Status check: treat missing data as not breaching, or require more evaluation periods, so a new instance does not alarm while starting.
- Add a one-line "first thing to check" to each alarm description.
- Decide per alarm whether an OK notification is wanted when it follows missing data.

## Runbook: web page is down

1. Open the dashboard. Check which alarms are red. If only monlab-http-down is red, the server is probably up and the web service is not.
2. Open a Session Manager shell on the instance.
3. Check the service: `systemctl is-active nginx`. If it prints `inactive`, run `sudo systemctl status nginx` to see why it stopped.
4. Start it: `sudo systemctl start nginx`, and check the page.
5. If nginx will not start, run `sudo nginx -t` to check the config and read `/var/log/nginx/error.log`.
6. If the instance itself is unreachable, check the monlab-status-check-failed alarm and the instance in the EC2 console.
7. Write down the times and the cause.

## Teardown gotcha

After `terraform destroy`, the next `terraform apply` failed with `ResourceAlreadyExistsException` for the log group `/monlab/nginx/access`. The old server was still running for a few seconds after Terraform deleted the log group, and the CloudWatch agent recreated it. Fix: import the group into state, then apply again.

```bash
terraform import aws_cloudwatch_log_group.nginx_access /monlab/nginx/access
terraform apply
```

## Cost

The lab was destroyed after each round of testing so nothing keeps running. I did not measure the exact cost.

## Run it

```bash
cd terraform
# create terraform.tfvars containing:  alert_email = "you@example.com"
terraform init
terraform apply
# confirm the SNS subscription email, then open the dashboard_url output
terraform destroy
```

Use the confirmation email from the latest apply. A link from an older deployment shows "Subscription not confirmed".