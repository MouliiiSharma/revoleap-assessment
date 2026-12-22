# CI/CD flow (untested design)

```mermaid
flowchart TD
  C[Commit to main] --> T{Tests pass?}
  T -->|no| X[Stop, nothing released]
  T -->|yes| B[Build image once, push to ECR, record digest]
  B --> S[Deploy digest to staging]
  S --> SH{Healthy?}
  SH -->|no| SR[Roll staging back to previous task definition, stop]
  SH -->|yes| A[Manual approval, outside release freeze]
  A --> P[Deploy same digest to production]
  P --> PH{Service stable and health check passes?}
  PH -->|yes| OK[Success: release complete]
  PH -->|no| RB[Rollback: redeploy previous known task definition]
  RB --> V[Wait until stable, mark pipeline failed, investigate]
```

- ECS rolling deployment with circuit breaker and rollback enabled; minimum healthy percent 100.
- Database changes must work with both the old and new image, because rollback does not undo schema changes.
