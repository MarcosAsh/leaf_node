#!/bin/bash
cd /Users/marcosash/leaf_node-2
source venv/bin/activate

echo "=== Waiting for houseplant collection to finish ==="
while pgrep -f "collect_houseplant_data.py" > /dev/null; do
    sleep 60
    count=$(find dataset/raw/houseplants -name "*.jpg" 2>/dev/null | wc -l)
    echo "$(date +%H:%M): $count images collected"
done

echo ""
echo "=== Collection complete! Starting training ==="
echo "$(date)"

python scripts/train_lightweight.py 2>&1 | tee logs/lightweight_training.log

echo ""
echo "=== Training complete! ==="
echo "$(date)"

echo ""
echo "=== Converting to CoreML ==="
python scripts/convert_to_coreml.py

echo ""
echo "=== ALL DONE ==="
echo "$(date)"
