# Deployment architecture (design only, not deployed)

```mermaid
flowchart TB
  S[Student browser] -->|DNS lookup| R53[Route 53 alias record]
  S -->|HTTPS 443| IGW[Internet gateway] --> ALB[Application Load Balancer, ACM certificate<br/>spans both public subnets]
  subgraph VPC["VPC 10.0.0.0/16"]
    subgraph AZA["Availability Zone A"]
      subgraph PUBA["Public 10.0.0.0/24"]
        NATA[NAT gateway A]
      end
      subgraph APPA["Private app 10.0.10.0/24"]
        APP1[ECS Fargate API tasks]
      end
      subgraph DBA["Private DB 10.0.20.0/24"]
        DB1[(RDS PostgreSQL primary)]
      end
    end
    subgraph AZB["Availability Zone B"]
      subgraph PUBB["Public 10.0.1.0/24"]
        NATB[NAT gateway B]
      end
      subgraph APPB["Private app 10.0.11.0/24"]
        APP2[ECS Fargate API tasks]
      end
      subgraph DBB["Private DB 10.0.21.0/24"]
        DB2[(RDS standby)]
      end
    end
  end
  ALB -->|TCP 8080| APP1
  ALB -->|TCP 8080| APP2
  APP1 -->|TCP 5432| DB1
  APP2 -->|TCP 5432| DB1
  DB1 -.->|synchronous replication| DB2
  APP1 -->|outbound 443| NATA
  APP2 -->|outbound 443| NATB
```

## Routes
| Subnets | Routes |
|---|---|
| Public A, B | 10.0.0.0/16 local; 0.0.0.0/0 to internet gateway |
| Private app A | local; 0.0.0.0/0 to NAT A; S3 gateway endpoint |
| Private app B | local; 0.0.0.0/0 to NAT B; S3 gateway endpoint |
| Private DB A, B | local only |

## Allowed traffic (security groups)
| Group | Inbound | Outbound |
|---|---|---|
| alb-sg | TCP 443 from 0.0.0.0/0 | TCP 8080 to app-sg |
| app-sg | TCP 8080 from alb-sg | TCP 5432 to db-sg; TCP 443 to 0.0.0.0/0 (ECR, logs, secrets) |
| db-sg | TCP 5432 from app-sg | none needed |

## Scaling
Assumption to load test: one task (1 vCPU, 2 GB) serves 50 requests/s within the latency target.
Peak needs 4 tasks; **8 (4 per zone)** keeps 4 running if a zone fails.

| When (Asia/Kolkata) | Min | Max |
|---|---|---|
| Normal | 2 | 6 |
| 08:30 on opening day (scheduled action) | 8 | 16 |
| 09:45 | 2 | 6 |

Target tracking on `ALBRequestCountPerTarget` (2000 per minute, about 33 requests/s per task) covers surprises.
Database: db.m7g.large Multi-AZ (size to be confirmed by load test). Pool of 10 connections per task, 160 at most.

## IAM (least privilege)
- **Task execution role:** pull the one ECR image, write its log group, read the one DB secret.
- **Task role:** send traces only.
- **CI deploy role:** assumed through GitHub OIDC, no stored AWS keys; limited to this ECR repository, these ECS services and passing the two roles above.
- DB password lives in Secrets Manager. TLS is required for database connections.

## Cost trade-off
Two NAT gateways cost about twice as much as one. A single NAT saves money, but losing its zone would cut outbound access for tasks in both zones, so I keep one per zone.

## Weakest point
An RDS Multi-AZ instance failover typically takes 60-120 s. At 200 requests/s, 1% of the 30-minute peak is 3,600 requests, or about 18 s of total failure. A database failover during the peak would therefore **miss the 5xx target**. Safe retries prevent duplicates but not the errors. Option to evaluate: a Multi-AZ DB cluster (three zones, faster failover) with RDS Proxy, at higher cost.
