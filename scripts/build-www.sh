#!/bin/sh
# Copies the web app into www/, the folder the iPhone app is built from.
set -e
cd "$(dirname "$0")/.."
rm -rf www && mkdir www
cp index.html manifest.webmanifest apple-touch-icon.png www/
cp -R fonts icons www/
