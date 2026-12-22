# Flow diagram

Dashed lines marked "assumed" have not been verified.

## Current: retry loop
```mermaid
flowchart LR
  P[Producer] --> Q[(SQS queue)]
  Q --> L[Lambda, concurrency 100]
  L -->|one call per message| API[Partner API, limit 50/s]
  API -->|429| L
  L -->|sends a new copy immediately, returns success| Q
  Q -.->|assumed: redrive, cause unknown| D[(DLQ)]
```

## Proposed: retry, DLQ and alert paths
```mermaid
flowchart LR
  P[Producer] --> Q[(SQS queue)]
  Q -->|max concurrency 45| L[Lambda with rate limit]
  L <-->|check and record notification_id| T[(DynamoDB, proposed)]
  L --> API[Partner API, limit 50/s]
  API -->|2xx| OK[Mark SENT, delete message]
  API -->|429| R[Report batch item failure with backoff]
  R --> Q
  Q -->|after 8 receives| D[(DLQ)]
  D -->|inspect, then controlled redrive| Q
  Q -.->|assumed: metrics| CW[CloudWatch alarms]
  D -.->|assumed: metrics| CW
  CW -.->|assumed: SNS and pager| E[On-call engineer]
```
