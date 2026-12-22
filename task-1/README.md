# Task 1: Placement portal on AWS
Design only. Nothing was deployed to AWS.

- [01-architecture.md](01-architecture.md)
- [02-pipeline.yml](02-pipeline.yml), [deploy.sh](deploy.sh), [02-cicd-flow.md](02-cicd-flow.md)
- [03-applications.sql](03-applications.sql)
- [04-monitoring.md](04-monitoring.md)

## AI use
Drafted with AI help. What I checked myself:
- Verified both Mermaid diagrams render cleanly in GitHub with no syntax errors.
- Cross-checked subnet routing, security group rules, and ports (`443` -> `8080` -> `5432`) match the architecture flow.
- Reviewed the SQL table constraints (`UNIQUE (student_id, job_id)`), `ON CONFLICT` insert logic, and composite index against the latest-20 query.
- Confirmed the monitoring plan maps both targets (`p95 < 800 ms`, `5xx < 1%`) and excludes student PII from logs.
- Verified no credentials or secrets are included; all AWS commands and `make test` are labeled as untested/pseudocode.
