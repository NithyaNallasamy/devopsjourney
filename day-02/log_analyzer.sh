#!/bin/bash

LOG_FILE="${1:-access.log}"

#In Bash, the :- inside ${1:-access.log} is a parameter expansion operator that sets a default fallback value if the variable ($1) is either unset or empty.
#- (hyphen): Tells Bash "if the value to the left is missing, use the value to the right instead.

if [[ ! -f "$LOG_FILE" ]]; then
    echo "Error: Log file $LOG_FILE not found."
    exit 1
fi

echo "=== Production Log Triage Report: $LOG_FILE ==="
echo "Total Requests: $(wc -l < "$LOG_FILE")"

echo -e "\n--- HTTP Status Code Breakdown ---"
awk '{print $9}' "$LOG_FILE" | sort | uniq -c | sort -rn

echo -e "\n--- Top 3 Requesting IPs ---"
awk '{print $1}' "$LOG_FILE" | sort | uniq -c | sort -rn | head -n 3

echo -e "\n--- Critical 5xx Errors (Endpoint & Status) ---"
awk '$9 ~ /^5/ {print $1, $7, $9}' "$LOG_FILE"
