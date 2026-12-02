#!/bin/bash
ADB=/usr/local/bin/adb
$ADB shell 'find /vendor /system -type f 2>/dev/null | grep -iE "audioreach|libar|q6apm|spf" | head -200' | tr -d '\r'
