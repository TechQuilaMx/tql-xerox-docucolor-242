#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Valores por defecto
PRINTER_IP="192.168.1.242"
PRINTER_NAME="Xerox_DocuColor_242_252_260_PS"
PROTOCOL="socket"
PORT=""
LPD_QUEUE="print"
PPD_LANG="es"
PPD_PATH=""
INPUT_SLOT="Tray5"
PAGE_SIZE="Tabloid"
MEDIA_TYPE="Any"
PDFTOPS_RENDERER="gs"
PDFTOPS_MAX_RES="300"
FIT_TO_PAGE="false"
SET_DEFAULT="false"
CONFIG_FILE="${SCRIPT_DIR}/printer.conf"
SKIP_CHECK="false"
DRY_RUN="false"

usage() {
  cat <<EOF
Uso: $(basename "$0") [opciones]

Configura la impresora Xerox DocuColor 242/252/260 PS en CUPS (Linux y macOS).

Opciones:
  -c, --config FILE       Archivo de configuración (por defecto: ./printer.conf si existe)
  -i, --ip IP             IP de la impresora (default: ${PRINTER_IP})
  -n, --name NAME         Nombre de la cola en CUPS (default: ${PRINTER_NAME})
  -p, --protocol PROTO    socket | lpd | ipp (default: ${PROTOCOL})
      --port PORT         Puerto TCP (default: 9100/socket, 515/lpd, 631/ipp)
      --lpd-queue QUEUE   Cola LPD (default: ${LPD_QUEUE})
  -l, --lang LANG         Idioma del PPD incluido: es | en (default: ${PPD_LANG})
      --ppd FILE          Ruta a un archivo .ppd personalizado
      --tray TRAY         InputSlot por defecto (default: ${INPUT_SLOT})
      --size SIZE         PageSize por defecto (default: ${PAGE_SIZE})
      --media-type TYPE   EFMediaType por defecto (default: ${MEDIA_TYPE})
      --renderer REND     [Linux] pdftops-renderer-default: gs | pdftops (default: ${PDFTOPS_RENDERER})
      --max-res DPI       [Linux] pdftops-max-image-resolution-default (default: ${PDFTOPS_MAX_RES})
      --fit-to-page       Activa fit-to-page-default=true
      --default           Marca esta impresora como predeterminada del sistema
      --no-check          Omite la comprobación de puerto con nc
      --dry-run           Muestra los comandos sin ejecutarlos
  -h, --help              Muestra esta ayuda
EOF
}

# Pre-escaneo de --config para cargar el archivo antes de aplicar flags CLI
args=("$@")
for ((idx=0; idx<${#args[@]}; idx++)); do
  if [[ "${args[$idx]}" == "-c" || "${args[$idx]}" == "--config" ]] && (( idx + 1 < ${#args[@]} )); then
    CONFIG_FILE="${args[$((idx+1))]}"
  fi
done

if [[ -f "${CONFIG_FILE}" ]]; then
  # shellcheck disable=SC1090
  source "${CONFIG_FILE}"
fi

while [[ $# -gt 0 ]]; do
  case "$1" in
    -c|--config) shift 2 ;;
    -i|--ip) PRINTER_IP="$2"; shift 2 ;;
    -n|--name) PRINTER_NAME="$2"; shift 2 ;;
    -p|--protocol) PROTOCOL="$2"; shift 2 ;;
    --port) PORT="$2"; shift 2 ;;
    --lpd-queue) LPD_QUEUE="$2"; shift 2 ;;
    -l|--lang) PPD_LANG="$2"; shift 2 ;;
    --ppd) PPD_PATH="$2"; shift 2 ;;
    --tray) INPUT_SLOT="$2"; shift 2 ;;
    --size) PAGE_SIZE="$2"; shift 2 ;;
    --media-type) MEDIA_TYPE="$2"; shift 2 ;;
    --renderer) PDFTOPS_RENDERER="$2"; shift 2 ;;
    --max-res) PDFTOPS_MAX_RES="$2"; shift 2 ;;
    --fit-to-page) FIT_TO_PAGE="true"; shift ;;
    --default) SET_DEFAULT="true"; shift ;;
    --no-check) SKIP_CHECK="true"; shift ;;
    --dry-run) DRY_RUN="true"; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Opción desconocida: $1" >&2; usage; exit 1 ;;
  esac
done

if [[ -z "${PPD_PATH}" ]]; then
  PPD_PATH="${SCRIPT_DIR}/ppd/DocuColor_242_252_260_PS_${PPD_LANG}.ppd"
fi

if [[ ! -f "${PPD_PATH}" ]]; then
  echo "Error: no se encontró el archivo PPD en: ${PPD_PATH}" >&2
  exit 1
fi

case "${PROTOCOL}" in
  socket)
    PORT="${PORT:-9100}"
    DEVICE_URI="socket://${PRINTER_IP}:${PORT}"
    ;;
  lpd)
    PORT="${PORT:-515}"
    DEVICE_URI="lpd://${PRINTER_IP}/${LPD_QUEUE}"
    ;;
  ipp)
    PORT="${PORT:-631}"
    DEVICE_URI="ipp://${PRINTER_IP}/ipp/print"
    ;;
  *)
    echo "Protocolo no válido: ${PROTOCOL} (usa socket, lpd o ipp)" >&2
    exit 1
    ;;
esac

run_cmd() {
  if [[ "${DRY_RUN}" == "true" ]]; then
    printf '[dry-run] %q' "$1"
    shift
    for arg in "$@"; do printf ' %q' "$arg"; done
    printf '\n'
  else
    "$@"
  fi
}

echo "==> Configurando ${PRINTER_NAME} (${DEVICE_URI})"
echo "    PPD: ${PPD_PATH}"

if [[ "${SKIP_CHECK}" != "true" ]] && command -v nc >/dev/null 2>&1; then
  echo "==> Verificando conectividad a ${PRINTER_IP}:${PORT}..."
  if [[ "${DRY_RUN}" == "true" ]]; then
    echo "[dry-run] nc -zv -w 2 ${PRINTER_IP} ${PORT}"
  else
    nc -zv -w 2 "${PRINTER_IP}" "${PORT}" || {
      echo "Advertencia: no hubo respuesta en ${PRINTER_IP}:${PORT}. Usa --no-check si deseas continuar igual." >&2
      exit 1
    }
  fi
fi

# Construir opciones de lpadmin
LPADMIN_OPTS=(
  -o "InputSlot=${INPUT_SLOT}"
  -o "PageSize=${PAGE_SIZE}"
  -o "EFMediaType=${MEDIA_TYPE}"
)

if [[ "${FIT_TO_PAGE}" == "true" ]]; then
  LPADMIN_OPTS+=(-o "fit-to-page-default=true")
fi

if [[ "$(uname -s)" == "Linux" ]]; then
  [[ -n "${PDFTOPS_RENDERER}" ]] && LPADMIN_OPTS+=(-o "pdftops-renderer-default=${PDFTOPS_RENDERER}")
  [[ -n "${PDFTOPS_MAX_RES}" ]] && LPADMIN_OPTS+=(-o "pdftops-max-image-resolution-default=${PDFTOPS_MAX_RES}")
else
  echo "==> Sistema $(uname -s): se omiten opciones pdftops-* exclusivas de Linux cups-filters."
fi

run_cmd lpadmin -p "${PRINTER_NAME}" -E -v "${DEVICE_URI}" -P "${PPD_PATH}" "${LPADMIN_OPTS[@]}"
run_cmd cupsaccept "${PRINTER_NAME}"
run_cmd cupsenable "${PRINTER_NAME}"

if [[ "${SET_DEFAULT}" == "true" ]]; then
  run_cmd lpadmin -d "${PRINTER_NAME}"
fi

if [[ "${DRY_RUN}" != "true" ]]; then
  echo ""
  echo "==> Estado actual:"
  lpstat -t
  echo ""
  echo "==> Opciones principales:"
  lpoptions -p "${PRINTER_NAME}" -l | grep -E "InputSlot|PageSize|EFMediaType" || true
fi
