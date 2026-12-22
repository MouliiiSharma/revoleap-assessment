#!/usr/bin/env bash
# Usage: deploy.sh <cluster> <image@digest> <health-url>   (untested)
set -euo pipefail
CLUSTER=$1 IMAGE=$2 URL=$3 SERVICE=api

PREVIOUS=$(aws ecs describe-services --cluster "$CLUSTER" --services $SERVICE \
  --query 'services[0].taskDefinition' --output text)

aws ecs describe-task-definition --task-definition "$PREVIOUS" --query taskDefinition \
 | jq --arg img "$IMAGE" '.containerDefinitions[0].image=$img
     | del(.taskDefinitionArn,.revision,.status,.requiresAttributes,.compatibilities,.registeredAt,.registeredBy)' > td.json
NEW=$(aws ecs register-task-definition --cli-input-json file://td.json \
  --query taskDefinition.taskDefinitionArn --output text)

healthy() {
  aws ecs update-service --cluster "$CLUSTER" --service $SERVICE --task-definition "$NEW" >/dev/null &&
  aws ecs wait services-stable --cluster "$CLUSTER" --services $SERVICE &&
  # circuit breaker may already have rolled back
  [ "$(aws ecs describe-services --cluster "$CLUSTER" --services $SERVICE \
      --query 'services[0].taskDefinition' --output text)" = "$NEW" ] &&
  curl --fail --silent --retry 5 --retry-all-errors --max-time 5 "$URL" >/dev/null
}

if ! healthy; then
  echo "Health check failed: rolling back to $PREVIOUS"
  aws ecs update-service --cluster "$CLUSTER" --service $SERVICE --task-definition "$PREVIOUS" >/dev/null
  aws ecs wait services-stable --cluster "$CLUSTER" --services $SERVICE
  exit 1
fi
