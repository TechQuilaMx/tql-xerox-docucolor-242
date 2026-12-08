# tql-xerox-docucolor-242

Guía y archivos PPD para configurar e imprimir en una **Xerox DocuColor 242 / 252 / 260 PS** (controlador **EFI Fiery**) desde Linux con **CUPS**.

Debido a que los drivers antiguos de Xerox/Fiery no vienen incluidos en `gutenprint` ni en `cups-filters` y la impresora no soporta IPP Everywhere (`driverless`), aquí se documentan los archivos PPD adaptados para Linux y las soluciones a los problemas más comunes al imprimir (especialmente en **Bandeja 5 / Tabloide `11x17`**).

---

## Archivos incluidos

- [`ppd/DocuColor_242_252_260_PS_es.ppd`](ppd/DocuColor_242_252_260_PS_es.ppd) — PPD oficial de Xerox/Fiery en español adaptado para CUPS en Linux y macOS.
- [`ppd/DocuColor_242_252_260_PS_en.ppd`](ppd/DocuColor_242_252_260_PS_en.ppd) — PPD oficial de Xerox/Fiery en inglés adaptado para CUPS en Linux y macOS.
- [`setup_printer.sh`](setup_printer.sh) — Script automatizado para instalar y configurar la impresora en CUPS (Linux y macOS).
- [`printer.conf.example`](printer.conf.example) — Plantilla de configuración con las opciones y valores por defecto.

---

## Instalación rápida con script (`setup_printer.sh`)

Puedes copiar `printer.conf.example` a `printer.conf` y editar tus valores por defecto (IP, bandeja, tamaño, protocolo, etc.), o pasar los parámetros por línea de comandos:

```bash
cp printer.conf.example printer.conf
./setup_printer.sh --ip 192.168.1.242 --tray Tray5 --size Tabloid
```

Para ver todas las opciones o previsualizar los comandos sin aplicar cambios:
```bash
./setup_printer.sh --help
./setup_printer.sh --dry-run --no-check --ip 192.168.1.242
```

---

## Compatibilidad con macOS y Windows

- **macOS:** Usa CUPS igual que Linux, por lo que `setup_printer.sh` funciona directamente (omitiendo automáticamente las opciones `pdftops-*` de Linux `cups-filters`). En versiones antiguas de macOS también puedes usar el instalador original `OSX.dmg` servido por la impresora en `http://<IP_IMPRESORA>/xjutil/Mac/ppd_files/OSX.dmg`.
- **Windows:** No usa CUPS ni archivos `.ppd` sueltos; requiere un driver INF (como `PRNTDRVE.EXE` en `http://<IP_IMPRESORA>/xjutil/Win/ppd_files/E/PRNTDRVE.EXE` o el **Xerox Global Print Driver PostScript**) junto con un puerto TCP/IP estándar al puerto `9100` (o LPR cola `print`), lo cual puede automatizarse con PowerShell (`Add-PrinterPort`, `Add-PrinterDriver`, `Add-Printer`).

### Cómo se obtuvieron y adaptaron los PPD
Los archivos originales venían en el paquete `OSX.dmg` servido por la propia interfaz web del controlador Fiery (`http://<IP_IMPRESORA>/xjutil/Mac/ppd_files/OSX.dmg`). Para usarlos en Linux se extrajeron con `7z`, se convirtieron los saltos de línea clásicos de Mac (`\r`) a Unix (`\n`) y se eliminaron las directivas exclusivas de macOS (`*cupsFilter` hacia `/Library/Printers/Xerox/Filters/fierycupsfilter` y `*APDialogExtension`):

```bash
7z x -y -o/tmp/xerox_dmg OSX.dmg
tr '\r' '\n' < "/tmp/xerox_dmg/OSX/Printer Driver/Espanol/DocuColor 242-252-260 PS" \
  | grep -v -E '^\*(cupsFilter|APDialogExtension):' \
  > DocuColor_242_252_260_PS_es.ppd
```

---

## Instalación y configuración inicial en CUPS

Reemplaza `192.168.1.242` por la IP de tu impresora.

### 1. Verificar conectividad y puertos de impresión
```bash
nc -zv -w 2 192.168.1.242 9100
nc -zv -w 2 192.168.1.242 515
nc -zv -w 2 192.168.1.242 631
```

### 2. Crear o reconfigurar la impresora con el PPD
```bash
lpadmin -p Xerox_DocuColor_242_252_260_PS \
  -E \
  -v socket://192.168.1.242:9100 \
  -P ppd/DocuColor_242_252_260_PS_es.ppd
```

Asegúrate de que la cola acepte trabajos y esté habilitada:
```bash
cupsaccept Xerox_DocuColor_242_252_260_PS
cupsenable Xerox_DocuColor_242_252_260_PS
```

*(Opcional) Dejarla como impresora predeterminada:*
```bash
lpadmin -d Xerox_DocuColor_242_252_260_PS
```

### 3. Configurar opciones recomendadas (Bandeja 5, Tabloide y Ghostscript)
```bash
# Bandeja 5 y tamaño Tabloide (11x17) por defecto
lpadmin -p Xerox_DocuColor_242_252_260_PS -o InputSlot=Tray5 -o PageSize=Tabloid

# Usar Ghostscript en lugar de Poppler para evitar errores PostScript / archivos gigantes
lpadmin -p Xerox_DocuColor_242_252_260_PS \
  -o pdftops-renderer-default=gs \
  -o pdftops-max-image-resolution-default=300
```

### 4. Comprobar estado y opciones cargadas
```bash
lpstat -t
lpoptions -p Xerox_DocuColor_242_252_260_PS -l | grep -E "InputSlot|PageSize|EFMediaType"
```

---

## Problemas encontrados y cómo se resolvieron

### 1. La impresora apunta a `///dev/null`, aparece `disabled` o `not accepting requests`
- **Síntoma:** Al ejecutar `lpstat -t` la impresora muestra `device for ...: ///dev/null`, `disabled` y `not accepting requests`.
- **Solución:**
  ```bash
  lpadmin -p Xerox_DocuColor_242_252_260_PS -E -v socket://192.168.1.242:9100
  cupsaccept Xerox_DocuColor_242_252_260_PS
  cupsenable Xerox_DocuColor_242_252_260_PS
  ```

### 2. No aparecen opciones de Bandeja 5 ni Tabloide (`Unable to get PPD file ... Not Found`)
- **Causa:** Sin PPD (cola *raw*), CUPS no envía comandos de bandeja ni tamaño, por lo que la máquina usa Bandeja 1. Con `generic.ppd` tampoco existen `Tray5` ni las opciones Fiery (`EFMediaType`).
- **Solución:** Cargar el PPD incluido en [`ppd/DocuColor_242_252_260_PS_es.ppd`](ppd/DocuColor_242_252_260_PS_es.ppd).

### 3. El trabajo se queda en espera pidiendo Bandeja 1 (`Ponga 11x17-R Común , band. 1`)
- **Causas posibles:**
  1. Hay un trabajo previo atascado en la pantalla física de la Xerox esperando papel en Bandeja 1, lo que bloquea los trabajos nuevos.
  2. El tipo de papel configurado en la pantalla física para la Bandeja 5 no coincide con el enviado (`Plain`, `Heavy`, `Coated`, etc.).
  3. Algunas aplicaciones ignoran la bandeja predeterminada y envían `AutoSelect`.
- **Solución:**
  1. En la pantalla táctil de la impresora, ve a **Estado de trabajos (*Job Status*) → Trabajos activos** y elimina los trabajos atascados en Bandeja 1.
  2. Al cargar papel en la **Bandeja 5**, confirma en la pantalla de la Xerox el tamaño (`11x17`) y el tipo de papel.
  3. Envía el trabajo directo desde terminal indicando bandeja, tamaño y tipo:
     ```bash
     lp -d Xerox_DocuColor_242_252_260_PS \
       -o InputSlot=Tray5 \
       -o PageSize=Tabloid \
       -o EFMediaType=Plain \
       documento.pdf
     ```
     *(En algunas configuraciones de Fiery, la bandeja lateral responde a `InputSlot=MultiPurposeTray` en lugar de `Tray5`).*

### 4. El documento (A4 / Carta) solo se imprime en una parte de la hoja Tabloide
- **Causa:** El PDF tiene un tamaño distinto a `11x17` (ej. A4 `210 × 297 mm`) y muchos diálogos de impresión en Linux no muestran la opción *Fit to page*.
- **Solución:** Escalar y ajustar el PDF a Tabloide (`11x17`) con Ghostscript antes de enviarlo (además aplana transparencias y optimiza imágenes a 300 DPI):
  ```bash
  gs -sDEVICE=pdfwrite \
    -dCompatibilityLevel=1.4 \
    -dPDFSETTINGS=/printer \
    -dFIXEDMEDIA \
    -sPAPERSIZE=11x17 \
    -dPDFFitPage \
    -o listo_tabloide.pdf \
    documento.pdf
  ```
  *(También se puede pasar `-o fit-to-page` directamente a `lp`, o fijar `-o fit-to-page-default=true` con `lpadmin`, aunque pre-convertirlo con `gs` suele ser más consistente).*

### 5. Transmisión muy lenta, trabajos de varios GB o error impreso: `ERROR: ioerror / OFFENDING COMMAND: image`
- **Síntoma:**
  - La impresión de PDFs con imágenes pesadas o varias páginas tarda minutos o se queda colgada en `Connected to printer.`.
  - Con LPD (`lpd://.../print`) puede fallar con `lpd_command returning -1` porque el filtro `pdftops` (Poppler) genera un archivo PostScript descomprimido gigante (se llegaron a observar **~20 GB** para un PDF de 3.8 MB).
  - La impresora saca hojas a la mitad o imprime:
    ```text
    ERROR: ioerror
    OFFENDING COMMAND : image
    STACK:
    --nostringval --
    -mark-
    -mark-
    -mark-
    ```
- **Solución:**
  1. Configurar Ghostscript (`ps2write`) como renderer de `pdftops` y limitar la resolución de imágenes a `300 DPI`:
     ```bash
     lpadmin -p Xerox_DocuColor_242_252_260_PS \
       -o pdftops-renderer-default=gs \
       -o pdftops-max-image-resolution-default=300
     ```
  2. Si un PDF sigue siendo muy pesado o tiene transparencias complejas, aplanarlo antes con el comando `gs -dPDFSETTINGS=/printer` de la sección anterior, o imprimir de 1 página por vez.

---

## Comandos útiles de depuración (Debug)

```bash
# Ver estado de la impresora y cola actual
lpstat -t

# Ver historial de trabajos (activos y completados)
lpstat -W all -o Xerox_DocuColor_242_252_260_PS

# Cancelar todos los trabajos pendientes / forzar limpieza de un trabajo colgado
cancel -a Xerox_DocuColor_242_252_260_PS
cancel -x <ID_TRABAJO>

# Activar logs detallados de CUPS y verlos en vivo
sudo cupsctl --debug-logging
journalctl -u cups -f

# Desactivar logs detallados al terminar
sudo cupsctl --no-debug-logging

# Monitorear la transmisión TCP hacia el puerto 9100 en tiempo real
watch -n 1 "ss -tin dst 192.168.1.242"
```
