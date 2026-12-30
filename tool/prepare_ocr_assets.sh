#!/usr/bin/env bash
set -euo pipefail
mkdir -p assets/tessdata
curl --fail --location --retry 3 --retry-delay 2 \
  "https://raw.githubusercontent.com/tesseract-ocr/tessdata_fast/main/eng.traineddata" \
  --output assets/tessdata/eng.traineddata
test -s assets/tessdata/eng.traineddata
echo "Lenora offline English OCR data is ready."
