# Monitoring plan

| Target | Metric (ALB, CloudWatch) | Alarm threshold and window | First actions |
|---|---|---|---|
| p95 latency below 800 ms | `TargetResponseTime`, p95 (seconds) | > 0.8 for 3 of 3 one-minute periods (warn at 0.6) | Check task CPU/memory, healthy targets, DB CPU, connections and slow queries; add tasks if the app is saturated; roll back if it began with a release |
| 5xx below 1% | 100 x (`HTTPCode_Target_5XX_Count` + `HTTPCode_ELB_5XX_Count`) / `RequestCount` | > 1% for 2 of 3 one-minute periods | Separate ALB from app 5xx; check unhealthy targets, recent release, RDS failover events |

Alarms notify the on-call engineer through SNS. Also watch `HealthyHostCount` (alarm below 2 per zone during the peak), RDS `CPUUtilization` and `DatabaseConnections`.
Review the whole 09:00-09:30 window afterwards against both targets.

## Following one request
1. The ALB adds `X-Amzn-Trace-Id`. The API logs it on every line, returns it to the client and records spans with OpenTelemetry to X-Ray (API to database).
2. Logs are JSON: `trace_id, route, status, duration_ms, db_ms, task_id, image_digest`.
3. CloudWatch Logs Insights:
```
fields @timestamp, route, status, duration_ms, db_ms, task_id
| filter trace_id = "PASTE_TRACE_ID"
| sort @timestamp asc
```

## Protecting student data
Never log student ID, name, email, request bodies, tokens or SQL parameter values. Use route templates (`/jobs/{jobId}/applications`), restrict log access by IAM and keep logs 30 days.
