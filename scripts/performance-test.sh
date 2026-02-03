#!/bin/bash
# scripts/performance-test.sh
# ------------------------------------------------------------------
# Purpose: Benchmark API latency and catch performance regressions
# Usage:   ./performance-test.sh <url> [iterations] [threshold_ms]
# ------------------------------------------------------------------

set -euo pipefail

URL="${1:-http://localhost:3000/}"
ITERATIONS="${2:-50}"
THRESHOLD_MS="${3:-500}"
DEGRADATION_LIMIT=1.2 # 20% allowed degradation over threshold

echo "📊 Starting Performance Baseline Test..."
echo "🔗 Target: $URL"
echo "🔄 Iterations: $ITERATIONS"
echo "⏱️  Threshold: ${THRESHOLD_MS}ms"

# Warmup
echo "🩹 Warming up..."
curl -s "$URL" > /dev/null

LATencies=()
TOTAL=0

for ((i=1; i<=ITERATIONS; i++)); do
    # Measure time for a single request in seconds
    LATENCY=$(curl -o /dev/null -s -w "%{time_total}\n" "$URL")
    # Convert to milliseconds
    LATENCY_MS=$(echo "$LATENCY * 1000" | bc -l)
    
    LATencies+=("$LATENCY_MS")
    TOTAL=$(echo "$TOTAL + $LATENCY_MS" | bc -l)
    
    if (( i % 10 == 0 )); then
        echo "   Progress: $i/$ITERATIONS..."
    fi
done

AVG=$(echo "$TOTAL / $ITERATIONS" | bc -l)
AVG_ROUNDED=$(printf "%.2f" "$AVG")

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "📈 Performance Results"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "   Average Latency: ${AVG_ROUNDED}ms"
echo "   Limit:           ${THRESHOLD_MS}ms"

# Result Check
if (( $(echo "$AVG > $THRESHOLD_MS * $DEGRADATION_LIMIT" | bc -l) )); then
    echo -e "\033[0;31m❌ REGRESSION DETECTED!\033[0m"
    echo "   Latency is significantly higher than the baseline."
    exit 1
elif (( $(echo "$AVG > $THRESHOLD_MS" | bc -l) )); then
    echo -e "\033[1;33m⚠️  DEGRADATION WARNING\033[0m"
    echo "   Latency is slightly above the baseline."
    exit 0
else
    echo -e "\033[0;32m✅ PERFORMANCE STABLE\033[0m"
    exit 0
fi
