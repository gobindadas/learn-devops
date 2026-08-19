#!/usr/bin/env bash
set -euo pipefail

###############################################################################
# AWS Cost Optimization Audit Script
#
# Scans an AWS account for common cost-waste patterns and produces a
# plain-text report. Each check uses only the AWS CLI and standard Unix
# tools (jq, awk, date). Run with read-only credentials -- nothing is
# modified or deleted.
#
# Prerequisites:
#   - AWS CLI v2 configured with valid credentials
#   - jq installed (https://stedolan.github.io/jq/)
#   - Permissions: ce:GetCostAndUsage, ec2:Describe*, cloudwatch:GetMetricStatistics,
#     s3:ListBuckets, s3:GetBucketIntelligentTieringConfiguration,
#     ce:GetReservationPurchaseRecommendation
#
# Usage:
#   chmod +x cost-optimization.sh
#   ./cost-optimization.sh                   # uses default region from config
#   AWS_DEFAULT_REGION=us-west-2 ./cost-optimization.sh
#   ./cost-optimization.sh 2>&1 | tee cost-report-$(date +%F).txt
###############################################################################

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

REGION="${AWS_DEFAULT_REGION:-$(aws configure get region 2>/dev/null || echo "us-east-1")}"
TODAY=$(date -u +%Y-%m-%d)
THIRTY_DAYS_AGO=$(date -u -d "-30 days" +%Y-%m-%d 2>/dev/null \
  || date -u -v-30d +%Y-%m-%d)  # macOS fallback
NINETY_DAYS_AGO=$(date -u -d "-90 days" +%Y-%m-%d 2>/dev/null \
  || date -u -v-90d +%Y-%m-%d)
# CloudWatch idle threshold: average CPU below this percentage over the
# evaluation period flags an instance as potentially idle.
CPU_IDLE_THRESHOLD=5
# Snapshots older than this many days are flagged for review.
SNAPSHOT_AGE_DAYS=90

REPORT=""
TOTAL_FINDINGS=0

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

section() {
  local title="$1"
  REPORT+="
===============================================================================
  ${title}
===============================================================================
"
}

finding() {
  local msg="$1"
  REPORT+="  [FINDING] ${msg}
"
  ((TOTAL_FINDINGS++)) || true
}

info() {
  local msg="$1"
  REPORT+="  ${msg}
"
}

separator() {
  REPORT+="-------------------------------------------------------------------------------
"
}

# ---------------------------------------------------------------------------
# Report header
# ---------------------------------------------------------------------------

REPORT+="
###############################################################################
#                    AWS COST OPTIMIZATION REPORT                             #
#                    Generated: ${TODAY}                                  #
#                    Region:    ${REGION}                                     #
###############################################################################
"

# ---------------------------------------------------------------------------
# 1. Cost Explorer -- Spend summary (last 30 days)
# ---------------------------------------------------------------------------
# The Cost Explorer API aggregates billing data across all regions regardless
# of which region the call is made from. The --group-by dimension breaks the
# total down by service so the top cost drivers are immediately visible.
# ---------------------------------------------------------------------------

section "1. COST EXPLORER -- LAST 30 DAYS SPEND BY SERVICE"

if aws ce get-cost-and-usage \
    --time-period "Start=${THIRTY_DAYS_AGO},End=${TODAY}" \
    --granularity MONTHLY \
    --metrics BlendedCost \
    --group-by Type=DIMENSION,Key=SERVICE \
    --output json > /tmp/cost_by_service.json 2>/dev/null; then

  info "Top 10 services by blended cost (${THIRTY_DAYS_AGO} to ${TODAY}):"
  separator

  jq -r '
    [.ResultsByTime[].Groups[] |
      {Service: .Keys[0], Cost: (.Metrics.BlendedCost.Amount | tonumber)}
    ] | group_by(.Service) | map({
      Service: .[0].Service,
      Cost: (map(.Cost) | add)
    }) | sort_by(-.Cost) | .[:10][] |
    "  \(.Service)\t$\(.Cost | . * 100 | round / 100)"
  ' /tmp/cost_by_service.json | while IFS= read -r line; do
    info "$line"
  done

  TOTAL_COST=$(jq -r '
    [.ResultsByTime[].Groups[].Metrics.BlendedCost.Amount | tonumber] | add |
    . * 100 | round / 100
  ' /tmp/cost_by_service.json)
  separator
  info "TOTAL BLENDED COST (30 days): \$${TOTAL_COST}"
else
  info "Cost Explorer data unavailable -- ensure ce:GetCostAndUsage permission is granted."
fi

# ---------------------------------------------------------------------------
# 2. Month-over-month cost trend
# ---------------------------------------------------------------------------
# Comparing the current partial month against the previous full month
# highlights unexpected spend increases before they compound.
# ---------------------------------------------------------------------------

section "2. MONTH-OVER-MONTH COST TREND"

CURRENT_MONTH_START=$(date -u +%Y-%m-01)
PREV_MONTH_START=$(date -u -d "${CURRENT_MONTH_START} -1 month" +%Y-%m-%d 2>/dev/null \
  || date -u -v-1m -j -f "%Y-%m-%d" "${CURRENT_MONTH_START}" +%Y-%m-%d)

if aws ce get-cost-and-usage \
    --time-period "Start=${PREV_MONTH_START},End=${TODAY}" \
    --granularity MONTHLY \
    --metrics BlendedCost \
    --output json > /tmp/cost_trend.json 2>/dev/null; then

  jq -r '
    .ResultsByTime[] |
    "  \(.TimePeriod.Start) to \(.TimePeriod.End): $\(
      .Total.BlendedCost.Amount | tonumber | . * 100 | round / 100
    )"
  ' /tmp/cost_trend.json | while IFS= read -r line; do
    info "$line"
  done
else
  info "Cost trend data unavailable."
fi

# ---------------------------------------------------------------------------
# 3. Unused EBS volumes
# ---------------------------------------------------------------------------
# An EBS volume in the "available" state is provisioned and billed but not
# attached to any instance. These are typically leftovers from terminated
# instances or snapshot restores that were never cleaned up.
# ---------------------------------------------------------------------------

section "3. UNUSED (AVAILABLE) EBS VOLUMES"

UNUSED_VOLUMES=$(aws ec2 describe-volumes \
  --region "${REGION}" \
  --filters Name=status,Values=available \
  --query 'Volumes[].{ID:VolumeId,Size:Size,Type:VolumeType,Created:CreateTime}' \
  --output json 2>/dev/null || echo "[]")

UNUSED_COUNT=$(echo "${UNUSED_VOLUMES}" | jq 'length')

if [[ "${UNUSED_COUNT}" -gt 0 ]]; then
  finding "${UNUSED_COUNT} EBS volume(s) in 'available' state (not attached)."
  info ""
  info "  Volume ID              Size(GB)  Type      Created"
  separator
  echo "${UNUSED_VOLUMES}" | jq -r '.[] | "  \(.ID)   \(.Size)\t  \(.Type)\t\(.Created)"' \
    | while IFS= read -r line; do info "$line"; done
  info ""
  info "Action: Review and delete or snapshot these volumes to stop charges."
else
  info "No unused EBS volumes found."
fi

# ---------------------------------------------------------------------------
# 4. Unattached Elastic IPs
# ---------------------------------------------------------------------------
# AWS charges for Elastic IPs that are allocated but not associated with a
# running instance. The charge is small (~$3.65/month) but signals resource
# sprawl.
# ---------------------------------------------------------------------------

section "4. UNATTACHED ELASTIC IPs"

UNATTACHED_EIPS=$(aws ec2 describe-addresses \
  --region "${REGION}" \
  --query 'Addresses[?AssociationId==`null`].{IP:PublicIp,AllocationId:AllocationId}' \
  --output json 2>/dev/null || echo "[]")

EIP_COUNT=$(echo "${UNATTACHED_EIPS}" | jq 'length')

if [[ "${EIP_COUNT}" -gt 0 ]]; then
  finding "${EIP_COUNT} Elastic IP(s) allocated but not associated."
  echo "${UNATTACHED_EIPS}" | jq -r '.[] | "  \(.IP)  (\(.AllocationId))"' \
    | while IFS= read -r line; do info "$line"; done
  info ""
  info "Action: Release unneeded Elastic IPs with 'aws ec2 release-address'."
else
  info "All Elastic IPs are associated."
fi

# ---------------------------------------------------------------------------
# 5. Idle EC2 instances (low average CPU over the last 7 days)
# ---------------------------------------------------------------------------
# Instances running consistently below the CPU threshold are candidates for
# right-sizing (smaller instance type) or termination. We query CloudWatch
# for the average CPUUtilization metric over the trailing 7 days. This is a
# heuristic -- confirm with application owners before acting.
# ---------------------------------------------------------------------------

section "5. IDLE EC2 INSTANCES (avg CPU < ${CPU_IDLE_THRESHOLD}%)"

INSTANCE_IDS=$(aws ec2 describe-instances \
  --region "${REGION}" \
  --filters Name=instance-state-name,Values=running \
  --query 'Reservations[].Instances[].InstanceId' \
  --output text 2>/dev/null || echo "")

SEVEN_DAYS_AGO=$(date -u -d "-7 days" +%Y-%m-%dT00:00:00Z 2>/dev/null \
  || date -u -v-7d +%Y-%m-%dT00:00:00Z)
NOW_TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)
IDLE_FOUND=0

for iid in ${INSTANCE_IDS}; do
  AVG_CPU=$(aws cloudwatch get-metric-statistics \
    --region "${REGION}" \
    --namespace AWS/EC2 \
    --metric-name CPUUtilization \
    --dimensions "Name=InstanceId,Value=${iid}" \
    --start-time "${SEVEN_DAYS_AGO}" \
    --end-time "${NOW_TS}" \
    --period 604800 \
    --statistics Average \
    --query 'Datapoints[0].Average' \
    --output text 2>/dev/null || echo "N/A")

  if [[ "${AVG_CPU}" == "None" || "${AVG_CPU}" == "N/A" ]]; then
    continue
  fi

  IS_IDLE=$(awk "BEGIN {print (${AVG_CPU} < ${CPU_IDLE_THRESHOLD}) ? 1 : 0}")
  if [[ "${IS_IDLE}" -eq 1 ]]; then
    INSTANCE_TYPE=$(aws ec2 describe-instances \
      --region "${REGION}" \
      --instance-ids "${iid}" \
      --query 'Reservations[0].Instances[0].InstanceType' \
      --output text 2>/dev/null || echo "unknown")
    finding "Instance ${iid} (${INSTANCE_TYPE}) -- avg CPU ${AVG_CPU}%"
    ((IDLE_FOUND++)) || true
  fi
done

if [[ "${IDLE_FOUND}" -eq 0 ]]; then
  info "No idle instances detected."
else
  info ""
  info "Action: Consider right-sizing or stopping/terminating idle instances."
fi

# ---------------------------------------------------------------------------
# 6. Old EBS snapshots
# ---------------------------------------------------------------------------
# Snapshots accumulate over time from backup jobs and AMI creation. Old
# snapshots that are no longer referenced by any AMI or recovery process
# continue to incur S3 storage costs.
# ---------------------------------------------------------------------------

section "6. EBS SNAPSHOTS OLDER THAN ${SNAPSHOT_AGE_DAYS} DAYS"

CUTOFF_DATE="${NINETY_DAYS_AGO}T00:00:00.000Z"

OLD_SNAPSHOTS=$(aws ec2 describe-snapshots \
  --region "${REGION}" \
  --owner-ids self \
  --query "Snapshots[?StartTime<='${CUTOFF_DATE}'].{ID:SnapshotId,Size:VolumeSize,Start:StartTime}" \
  --output json 2>/dev/null || echo "[]")

OLD_SNAP_COUNT=$(echo "${OLD_SNAPSHOTS}" | jq 'length')

if [[ "${OLD_SNAP_COUNT}" -gt 0 ]]; then
  TOTAL_SNAP_GB=$(echo "${OLD_SNAPSHOTS}" | jq '[.[].Size] | add')
  finding "${OLD_SNAP_COUNT} snapshot(s) older than ${SNAPSHOT_AGE_DAYS} days (${TOTAL_SNAP_GB} GB total)."
  info ""
  info "  Snapshot ID              Size(GB)  Created"
  separator
  echo "${OLD_SNAPSHOTS}" | jq -r '.[] | "  \(.ID)   \(.Size)\t  \(.Start)"' \
    | head -20 | while IFS= read -r line; do info "$line"; done
  if [[ "${OLD_SNAP_COUNT}" -gt 20 ]]; then
    info "  ... and $((OLD_SNAP_COUNT - 20)) more"
  fi
  info ""
  info "Action: Verify these snapshots are not tied to active AMIs, then delete."
else
  info "No snapshots older than ${SNAPSHOT_AGE_DAYS} days found."
fi

# ---------------------------------------------------------------------------
# 7. S3 Intelligent-Tiering recommendations
# ---------------------------------------------------------------------------
# S3 Intelligent-Tiering automatically moves objects between access tiers
# at no retrieval cost. Buckets without an Intelligent-Tiering configuration
# may benefit -- especially buckets with unpredictable access patterns.
# ---------------------------------------------------------------------------

section "7. S3 INTELLIGENT-TIERING ASSESSMENT"

BUCKETS=$(aws s3api list-buckets --query 'Buckets[].Name' --output text 2>/dev/null || echo "")
BUCKETS_WITHOUT_TIERING=0
BUCKET_LIST=""

for bucket in ${BUCKETS}; do
  if ! aws s3api get-bucket-intelligent-tiering-configuration \
      --bucket "${bucket}" --id "default" > /dev/null 2>&1; then
    ((BUCKETS_WITHOUT_TIERING++)) || true
    BUCKET_LIST+="  - ${bucket}
"
  fi
done

if [[ "${BUCKETS_WITHOUT_TIERING}" -gt 0 ]]; then
  finding "${BUCKETS_WITHOUT_TIERING} bucket(s) without Intelligent-Tiering configured."
  info "${BUCKET_LIST}"
  info "Action: Enable Intelligent-Tiering for buckets with mixed/unknown access patterns."
  info "        Use 'aws s3api put-bucket-intelligent-tiering-configuration' to configure."
else
  info "All buckets have Intelligent-Tiering configured (or no buckets exist)."
fi

# ---------------------------------------------------------------------------
# 8. Reserved Instance purchase recommendations
# ---------------------------------------------------------------------------
# Cost Explorer can compute RI purchase recommendations based on historical
# usage. The lookback period is set to 30 days; production environments
# should use SIXTY_DAYS or the full trailing period for more stable results.
# ---------------------------------------------------------------------------

section "8. RESERVED INSTANCE RECOMMENDATIONS"

if aws ce get-reservation-purchase-recommendation \
    --service "Amazon Elastic Compute Cloud - Compute" \
    --lookback-period-in-days THIRTY_DAYS \
    --term-in-years ONE_YEAR \
    --payment-option NO_UPFRONT \
    --output json > /tmp/ri_recommendations.json 2>/dev/null; then

  REC_COUNT=$(jq '.Recommendations | length' /tmp/ri_recommendations.json)

  if [[ "${REC_COUNT}" -gt 0 ]]; then
    info "EC2 Reserved Instance recommendations (1-year, no-upfront):"
    separator

    jq -r '
      .Recommendations[].RecommendationDetails[]? |
      "  Instance: \(.InstanceDetails.EC2InstanceDetails.InstanceType // "N/A")  " +
      "Region: \(.InstanceDetails.EC2InstanceDetails.Region // "N/A")  " +
      "Est. Monthly Savings: $\(.EstimatedMonthlySavingsAmount // "N/A")"
    ' /tmp/ri_recommendations.json | head -15 | while IFS= read -r line; do
      info "$line"
    done

    TOTAL_SAVINGS=$(jq -r '
      [.Recommendations[].RecommendationDetails[]?.EstimatedMonthlySavingsAmount |
        select(. != null) | tonumber] | add // 0 |
      . * 100 | round / 100
    ' /tmp/ri_recommendations.json)
    separator
    info "ESTIMATED TOTAL MONTHLY SAVINGS: \$${TOTAL_SAVINGS}"
  else
    info "No Reserved Instance recommendations available."
  fi
else
  info "RI recommendations unavailable -- ensure ce:GetReservationPurchaseRecommendation permission."
fi

# ---------------------------------------------------------------------------
# 9. Savings Plans recommendations
# ---------------------------------------------------------------------------

section "9. SAVINGS PLANS RECOMMENDATIONS"

if aws ce get-savings-plans-purchase-recommendation \
    --savings-plans-type COMPUTE_SP \
    --lookback-period-in-days THIRTY_DAYS \
    --term-in-years ONE_YEAR \
    --payment-option NO_UPFRONT \
    --output json > /tmp/sp_recommendations.json 2>/dev/null; then

  SP_COUNT=$(jq '.SavingsPlansPurchaseRecommendation.SavingsPlansPurchaseRecommendationDetails | length' \
    /tmp/sp_recommendations.json 2>/dev/null || echo "0")

  if [[ "${SP_COUNT}" -gt 0 ]]; then
    EST_SAVINGS=$(jq -r '
      .SavingsPlansPurchaseRecommendation.SavingsPlansPurchaseRecommendationDetails[] |
      "  Hourly Commitment: $\(.HourlyCommitment // "N/A")  " +
      "Est. Monthly Savings: $\(.EstimatedMonthlySavingsAmount // "N/A")"
    ' /tmp/sp_recommendations.json 2>/dev/null)
    info "Compute Savings Plans recommendations (1-year, no-upfront):"
    separator
    echo "${EST_SAVINGS}" | while IFS= read -r line; do info "$line"; done
  else
    info "No Savings Plans recommendations available."
  fi
else
  info "Savings Plans data unavailable."
fi

# ---------------------------------------------------------------------------
# Report footer
# ---------------------------------------------------------------------------

REPORT+="
===============================================================================
  SUMMARY
===============================================================================
  Total findings: ${TOTAL_FINDINGS}
  Region audited: ${REGION}
  Report date:    ${TODAY}

  Next steps:
    1. Address high-severity findings (unused resources incurring cost).
    2. Evaluate RI/Savings Plans recommendations with finance and workload owners.
    3. Enable Intelligent-Tiering on eligible S3 buckets.
    4. Schedule this script to run weekly via cron or EventBridge + Lambda.
    5. Consider AWS Trusted Advisor and AWS Compute Optimizer for deeper analysis.
===============================================================================
"

# Print the assembled report
echo "${REPORT}"

# ---------------------------------------------------------------------------
# Cleanup temporary files
# ---------------------------------------------------------------------------
rm -f /tmp/cost_by_service.json /tmp/cost_trend.json \
      /tmp/ri_recommendations.json /tmp/sp_recommendations.json

exit 0
