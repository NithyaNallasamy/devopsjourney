#!/bin/bash
echo "=== DevOps Day 1: System Baseline ==="
echo "Date: $(date)"
echo "User: $(whoami)"
echo "Hostname: $(hostname)"
echo -e "\n--- Uptime ---"
uptime
echo -e "\n--- Disk Usage ---"
df -h | grep '^/dev/'
echo -e "\n--- Memory Usage ---"
free -h
echo -e "\n--- Top 5 memory-consuming processes ---"
ps aux --sort=-%mem | head -n 6
echo -e "\n--- Listening ports ---"
ss -tuln
