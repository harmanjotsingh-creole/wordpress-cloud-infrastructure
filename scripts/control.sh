#!/bin/bash
# scripts/control.sh
# ------------------------------------------------------------------
# Purpose: Manually control application capacity (Start/Stop/Scale)
# Usage:   ./control.sh [start|stop|scale <count>] [reader|writer|both]
# ------------------------------------------------------------------

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
REGION="${AWS_REGION:-us-east-1}"
PROJECT_NAME="wordpress-demo"

# Functions
log_info() {
    echo -e "${GREEN}ℹ️  $1${NC}"
}

log_warn() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

log_error() {
    echo -e "${RED}❌ $1${NC}"
}

# Get ASG names
READER_ASG_NAME=$(aws autoscaling describe-auto-scaling-groups \
    --region "$REGION" \
    --query "AutoScalingGroups[?contains(AutoScalingGroupName, 'reader') && contains(AutoScalingGroupName, 'wordpress-demo')].AutoScalingGroupName" \
    --output text | head -n1)

WRITER_ASG_NAME=$(aws autoscaling describe-auto-scaling-groups \
    --region "$REGION" \
    --query "AutoScalingGroups[?contains(AutoScalingGroupName, 'writer') && contains(AutoScalingGroupName, 'wordpress-demo')].AutoScalingGroupName" \
    --output text | head -n1)

if [ -z "$READER_ASG_NAME" ] || [ "$READER_ASG_NAME" = "None" ]; then
    log_error "Could not find Reader Auto Scaling Group"
    READER_ASG_NAME=""
fi

if [ -z "$WRITER_ASG_NAME" ] || [ "$WRITER_ASG_NAME" = "None" ]; then
    log_error "Could not find Writer Auto Scaling Group"
    WRITER_ASG_NAME=""
fi

if [ -z "$READER_ASG_NAME" ] && [ -z "$WRITER_ASG_NAME" ]; then
    log_error "No Auto Scaling Groups found"
    exit 1
fi

COMMAND=$1
COUNT=$2
TARGET=${3:-both}  # reader, writer, or both (default)

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🔄 Runtime Control Script"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Command: $COMMAND"
echo "Target: $TARGET"
echo "Region: $REGION"
echo ""

if [ -n "$READER_ASG_NAME" ]; then
    echo "Reader ASG: $READER_ASG_NAME"
fi
if [ -n "$WRITER_ASG_NAME" ]; then
    echo "Writer ASG: $WRITER_ASG_NAME"
fi
echo ""

# Function to control ASG
control_asg() {
    local ASG_NAME=$1
    local ASG_TYPE=$2
    local ACTION=$3
    local DESIRED=$4

    if [ -z "$ASG_NAME" ] || [ "$ASG_NAME" = "None" ]; then
        log_warn "$ASG_TYPE ASG not found - skipping"
        return 0
    fi

    case "$ACTION" in
        "start")
            log_info "🟢 Starting $ASG_TYPE ASG (Setting capacity to default)..."
            if [ "$ASG_TYPE" = "Reader" ]; then
                aws autoscaling update-auto-scaling-group \
                    --auto-scaling-group-name "$ASG_NAME" \
                    --min-size 2 --desired-capacity 2 --max-size 5 \
                    --region "$REGION"
            else
                aws autoscaling update-auto-scaling-group \
                    --auto-scaling-group-name "$ASG_NAME" \
                    --min-size 1 --desired-capacity 1 --max-size 1 \
                    --region "$REGION"
            fi
            log_info "✅ Start command issued for $ASG_TYPE ASG"
            ;;
        
        "stop")
            log_info "🔴 Stopping $ASG_TYPE ASG (Setting capacity to 0)..."
            aws autoscaling update-auto-scaling-group \
                --auto-scaling-group-name "$ASG_NAME" \
                --min-size 0 --desired-capacity 0 \
                --region "$REGION"
            log_info "✅ Stop command issued for $ASG_TYPE ASG"
            ;;
        
        "scale")
            if [ -z "$DESIRED" ]; then
                log_error "Please specify the number of nodes (e.g., ./control.sh scale 5)"
                exit 1
            fi
            log_info "⚖️  Scaling $ASG_TYPE ASG to $DESIRED nodes..."
            aws autoscaling update-auto-scaling-group \
                --auto-scaling-group-name "$ASG_NAME" \
                --desired-capacity "$DESIRED" \
                --region "$REGION"
            log_info "✅ Scale command issued for $ASG_TYPE ASG"
            ;;
        
        *)
            log_error "Invalid command: $ACTION"
            exit 1
            ;;
    esac
}

# Main execution
case "$COMMAND" in
    "start")
        if [ "$TARGET" = "both" ] || [ "$TARGET" = "reader" ]; then
            control_asg "$READER_ASG_NAME" "Reader" "start" ""
        fi
        if [ "$TARGET" = "both" ] || [ "$TARGET" = "writer" ]; then
            control_asg "$WRITER_ASG_NAME" "Writer" "start" ""
        fi
        echo ""
        log_info "✅ Start command completed"
        ;;
    
    "stop")
        if [ "$TARGET" = "both" ] || [ "$TARGET" = "reader" ]; then
            control_asg "$READER_ASG_NAME" "Reader" "stop" ""
        fi
        if [ "$TARGET" = "both" ] || [ "$TARGET" = "writer" ]; then
            control_asg "$WRITER_ASG_NAME" "Writer" "stop" ""
        fi
        echo ""
        log_info "✅ Stop command completed"
        ;;
    
    "scale")
        if [ -z "$COUNT" ]; then
            log_error "Please specify the number of nodes (e.g., ./control.sh scale 5 [reader|writer|both])"
            exit 1
        fi
        
        if [ "$TARGET" = "both" ] || [ "$TARGET" = "reader" ]; then
            control_asg "$READER_ASG_NAME" "Reader" "scale" "$COUNT"
        fi
        if [ "$TARGET" = "both" ] || [ "$TARGET" = "writer" ]; then
            log_warn "Writer ASG: Scaling to $COUNT (Note: Writer typically should remain at 1)"
            control_asg "$WRITER_ASG_NAME" "Writer" "scale" "$COUNT"
        fi
        echo ""
        log_info "✅ Scale command completed"
        ;;
    
    "status")
        echo "📊 Current ASG Status:"
        echo ""
        if [ -n "$READER_ASG_NAME" ]; then
            echo "Reader ASG: $READER_ASG_NAME"
            aws autoscaling describe-auto-scaling-groups \
                --auto-scaling-group-names "$READER_ASG_NAME" \
                --region "$REGION" \
                --query 'AutoScalingGroups[0].{Min:MinSize,Desired:DesiredCapacity,Max:MaxSize,Instances:length(Instances)}' \
                --output table || echo "   ⚠️  Could not get status"
        fi
        if [ -n "$WRITER_ASG_NAME" ]; then
            echo ""
            echo "Writer ASG: $WRITER_ASG_NAME"
            aws autoscaling describe-auto-scaling-groups \
                --auto-scaling-group-names "$WRITER_ASG_NAME" \
                --region "$REGION" \
                --query 'AutoScalingGroups[0].{Min:MinSize,Desired:DesiredCapacity,Max:MaxSize,Instances:length(Instances)}' \
                --output table || echo "   ⚠️  Could not get status"
        fi
        ;;
    
    *)
        echo "Usage: $0 {start|stop|scale <number>|status} [reader|writer|both]"
        echo ""
        echo "Commands:"
        echo "  start              Start application (sets capacity to default)"
        echo "  stop               Stop application (sets capacity to 0)"
        echo "  scale <number>     Scale to specified number of nodes"
        echo "  status             Show current ASG status"
        echo ""
        echo "Targets (optional, default: both):"
        echo "  reader             Control only Reader ASG"
        echo "  writer             Control only Writer ASG"
        echo "  both               Control both ASGs (default)"
        echo ""
        echo "Examples:"
        echo "  $0 start                    # Start both ASGs"
        echo "  $0 stop reader              # Stop only Reader ASG"
        echo "  $0 scale 5                  # Scale both ASGs to 5 nodes"
        echo "  $0 scale 3 reader           # Scale only Reader ASG to 3 nodes"
        echo "  $0 status                   # Show current status"
        exit 1
        ;;
esac
