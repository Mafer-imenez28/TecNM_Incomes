#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Gestor interactivo del servicio TecNM_Incomes (Reiniciar / Recrear / Detener)
# Soporta Docker Compose (si el usuario tiene acceso a docker) y modo nativo
# ==============================================================================

APP_DIR="$HOME/tecnm_app"
NATIVE_SCRIPT="$HOME/run-native.sh"

detect_mode() {
  if docker info >/dev/null 2>&1 && [ -f "docker-compose.yml" ]; then
    echo "docker"
  elif [ -f "$NATIVE_SCRIPT" ] || [ -f "$APP_DIR/TecNM.Api.dll" ]; then
    echo "native"
  else
    echo "none"
  fi
}

MODE="$(detect_mode)"

echo "============================================================"
echo "   Control de Servicio - TecNM_Incomes (Modo: $MODE)"
echo "============================================================"
echo "  1) Reiniciar el servicio"
echo "  2) Recrear el servicio (recompilar / actualizar y levantar)"
echo "  3) Detener el servicio"
echo "  4) Ver estado y últimos logs"
echo "  5) Salir"
echo "============================================================"
read -r -p "Elige una opción [1-5]: " OPTION

case "$OPTION" in
  1)
    echo "[*] Reiniciando servicio ($MODE)..."
    if [ "$MODE" = "docker" ]; then
      docker compose restart
      docker compose ps
    elif [ "$MODE" = "native" ]; then
      if [ -f "$NATIVE_SCRIPT" ]; then
        bash "$NATIVE_SCRIPT"
      else
        pkill -f "TecNM.Api.dll" 2>/dev/null || true
        sleep 1
        cd "$APP_DIR"
        nohup dotnet TecNM.Api.dll > "$APP_DIR/app.log" 2>&1 &
        sleep 3
        curl -sS http://127.0.0.1:6030/api/health || true
        echo ""
      fi
    else
      echo "[ERROR] No se detectó ni Docker activo ni instalación nativa en $APP_DIR."
      exit 1
    fi
    ;;
  2)
    echo "[*] Recreando servicio ($MODE)..."
    if [ "$MODE" = "docker" ]; then
      docker compose down
      docker compose up -d --build --force-recreate
      docker compose ps
    elif [ "$MODE" = "native" ]; then
      pkill -f "TecNM.Api.dll" 2>/dev/null || true
      sleep 1
      if [ -f "$NATIVE_SCRIPT" ]; then
        bash "$NATIVE_SCRIPT"
      else
        echo "[ERROR] No se encontró $NATIVE_SCRIPT para recrear."
        exit 1
      fi
    else
      echo "[ERROR] No se detectó ni Docker activo ni instalación nativa en $APP_DIR."
      exit 1
    fi
    ;;
  3)
    echo "[*] Deteniendo servicio ($MODE)..."
    if [ "$MODE" = "docker" ]; then
      docker compose down
    elif [ "$MODE" = "native" ]; then
      pkill -f "TecNM.Api.dll" 2>/dev/null || true
      echo "Servicio nativo detenido."
    else
      echo "No hay servicio activo detectado."
    fi
    ;;
  4)
    if [ "$MODE" = "docker" ]; then
      docker compose ps
      docker compose logs --tail 25
    elif [ "$MODE" = "native" ]; then
      pgrep -af "TecNM.Api.dll" || echo "Proceso TecNM.Api.dll NO está corriendo."
      [ -f "$APP_DIR/app.log" ] && tail -n 25 "$APP_DIR/app.log"
    fi
    ;;
  5)
    echo "Saliendo."
    exit 0
    ;;
  *)
    echo "Opción inválida."
    exit 1
    ;;
esac
