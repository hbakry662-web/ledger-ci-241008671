#!/usr/bin/env bash

target_dir="${1:-batches}"
maintainer_id="241008671"
high_value_limit=550

if [[ ! -d "$target_dir" ]]; then
    echo "ERROR: Directory '$target_dir' does not exist." >&2
    exit 1
fi

shopt -s nullglob
csv_files=("$target_dir"/*.csv)
if (( ${#csv_files[@]} == 0 )); then
    echo "ERROR: No CSV files found in '$target_dir'." >&2
    exit 1
fi

total_tx=0
approved_volume=0
total_issues=0
high_value_tx=0

declare -A cat_tx=()
declare -A cat_approved=()
declare -A cat_issues=()

for filepath in "${csv_files[@]}"; do
    while IFS=, read -r tx_id category status amount; do
        [[ -z "$tx_id$category$status$amount" ]] && continue

        total_tx=$((total_tx + 1))
        cat_tx["$category"]=$(( ${cat_tx["$category"]:-0} + 1 ))

        if [[ "$status" == "APPROVED" ]]; then
            approved_volume=$((approved_volume + amount))
            cat_approved["$category"]=$(( ${cat_approved["$category"]:-0} + amount ))
        fi

        if [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
            total_issues=$((total_issues + 1))
            cat_issues["$category"]=$(( ${cat_issues["$category"]:-0} + 1 ))
        fi

        if (( amount > high_value_limit )); then
            high_value_tx=$((high_value_tx + 1))
        fi
    done < "$filepath"
done

printf '# Payment Ledger Audit Report\n'
printf '%s\n' "-Maintainer ID: $maintainer_id"
printf '%s\n' "-Total Transactions: $total_tx"
printf '%s\n' "-Approved Volume: \$$approved_volume"
printf '%s\n' "-Flagged or Declined: $total_issues"
printf '%s\n' "-High-Value Transactions (>$high_value_limit): $high_value_tx"
printf '\n'
printf '## Breakdown by Category\n'

for category in "${!cat_tx[@]}"; do
    issues="${cat_issues[$category]:-0}"
    approved="${cat_approved[$category]:-0}"
    if (( issues > 0 )); then
        label="REVIEW"
    else
        label="CLEAR"
    fi
    printf -- "-%s: %s transactions ($%s approved, %s issues) [%s]\n" \
        "$category" "${cat_tx[$category]}" "$approved" "$issues" "$label"
done | sort
CARD_NUMBER=4111-2222-3333-4444
