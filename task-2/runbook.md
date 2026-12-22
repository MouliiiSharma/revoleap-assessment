# Runbook: delayed delivery notifications

## Impact (14:20 UTC)
- **Observed:** oldest message 530 s (target 120 s); 35/s arriving, 21/s sent, backlog growing about 14/s (roughly 27,000; confirm on the queue). 76% of partner calls get 429; DLQ 61 and rising. Same message retried within seconds; 429 is re-queued and reported as success.
- **Hypothesis:** concurrency 100 exceeds the 50/s limit, and immediate re-sends keep the partner saturated.
- **Unexplained:** why the DLQ grows (a new copy resets the receive count), and how 20 workers at 1 s each sent 30/s. Check batch size and call duration.

## Checks that could disprove it
1. `NumberOfMessagesSent` on the queue should be far above the producer rate (about 35 + 68/s). If it is not, the re-send loop is not the main cause.
2. Logs Insights (assumes these fields are logged):
```
filter partner_status = 429
| stats count(*) as attempts, count_distinct(messageId) as copies by notification_id
| sort attempts desc | limit 20
```
Many copies per notification within seconds supports it; one attempt each disproves it.

## First 15 minutes
| Time | Action |
|---|---|
| 0-3 | Page primary on-call (I am shadowing) and the service owner. Open an incident. Save current settings. Do not purge or redrive. |
| 3-5 | With on-call approval, set the SQS trigger's **maximum concurrency to 45**. Reversible: restore the saved value. |
| 5-10 | Watch 429s, sent/s and oldest age. If 429s persist, lower to 35-40. Ask the partner whether rejected calls count against the limit. |
| 10-15 | Inspect DLQ samples and message retention. Update support and the retailer contact. Next update in 30 minutes. |

Use the trigger's maximum concurrency, not reserved concurrency: throttled polls can push good messages to the DLQ.
Deploys, limit changes and replays need service-owner approval.

**Would 20 workers drain the queue? No.** At 1 s per message that is 20/s against 35/s arriving, so the backlog grows by 15/s. Even the 30/s seen before the rollout is below 35/s.
At 45/s the spare capacity is 10/s, so about 27,000 messages take about **45 minutes**.

## Permanent fix
- **Retries:** stop re-sending. Return the record in `batchItemFailures` (enable `ReportBatchItemFailures`), and set its visibility timeout with exponential backoff and jitter (30 s doubling to 300 s, honouring `Retry-After`). Move to the DLQ after 8 receives. Limit call rate to 45/s.
- **Duplicates:** key a DynamoDB conditional write on the business `notification_id`, not `messageId`. States: `IN_PROGRESS` (with expiry) and `SENT`. Send the same key to the partner if supported. Without that, a crash just after sending can still duplicate.

## DLQ before replay
Sample without deleting. Group by error and age. Check whether each was already sent. Fix the cause, then redrive 10 test messages, then the rest at 5/s or less while watching 429s. Replay only once spare capacity exists.

## Dashboard and alerts
Panels: arriving/s, sent/s, oldest age, backlog, partner 429/s, Lambda concurrency and duration, DLQ depth.
- **Oldest age > 120 s for 3 minutes** (page): check 429s and concurrency.
- **DLQ count rises within 5 minutes** (page): inspect samples; do not auto-redrive.

## Recovered when (all for 15 minutes)
Oldest age < 120 s, backlog near its pre-incident level, 429s below 1% of calls, sent/s at least arriving/s, DLQ not growing. Close only after every DLQ message is accounted for.

*Drafted with AI help.*
