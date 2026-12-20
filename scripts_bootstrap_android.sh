#!/usr/bin/env bash
set -euo pipefail
# Flutter'ın kurulu olduğu bir geliştirme makinesinde proje kökünden çalıştırın.
# Flutter, eksik Android Gradle Wrapper dosyalarını proje şablonundan üretir.
flutter create --platforms=android --org com.example --project-name ev_asistanim .
