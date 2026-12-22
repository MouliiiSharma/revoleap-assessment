-- PostgreSQL
CREATE TABLE applications (
  id           bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  student_id   bigint      NOT NULL,
  job_id       bigint      NOT NULL,
  status       text        NOT NULL DEFAULT 'submitted'
               CHECK (status IN ('submitted','shortlisted','rejected','withdrawn')),
  submitted_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT one_application_per_job UNIQUE (student_id, job_id)
);

-- For the latest-20 query: no sort needed, id breaks timestamp ties.
CREATE INDEX applications_job_latest ON applications (job_id, submitted_at DESC, id DESC);

-- Insert, safe to retry ($1 student, $2 job)
INSERT INTO applications (student_id, job_id) VALUES ($1, $2)
ON CONFLICT (student_id, job_id) DO NOTHING
RETURNING id, status, submitted_at;
-- One row: new application (HTTP 201).
-- No row: it already exists; run this as a separate statement and return HTTP 200.
SELECT id, status, submitted_at FROM applications WHERE student_id = $1 AND job_id = $2;

-- Latest 20 applications for one job
SELECT id, student_id, status, submitted_at
FROM applications
WHERE job_id = $1
ORDER BY submitted_at DESC, id DESC
LIMIT 20;

-- Restore test (planned, not run: needs an RDS instance)
-- 1. Note the time T and run on the source:
--      SELECT count(*), max(submitted_at) FROM applications WHERE submitted_at <= 'T';
-- 2. Point-in-time restore to T into a NEW instance in the private DB subnets.
-- 3. Run the same query there; results must match (allow for transactions committing around T).
-- 4. Check the unique constraint and index exist; repeat an insert and expect no new row.
-- 5. Record how long the restore took, then delete the test instance.
