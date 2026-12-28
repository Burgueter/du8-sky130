# Entorno EDA local para DU8-SKY130 (sin requerir sudo)
# Uso: source /home/burguete/Documentos/Proyectos_Programacion/DU8_SKY130/env.sh

if [ -f "/home/burguete/.local/opt/oss-cad-suite/environment" ]; then
    source "/home/burguete/.local/opt/oss-cad-suite/environment"
fi

if [ -d "/home/burguete/.local/opt/du8-venv/bin" ]; then
    export PATH="/home/burguete/.local/opt/du8-venv/bin:$PATH"
fi

export PDK_ROOT="${HOME}/.volare"
export PDK="sky130A"
export STD_CELL_LIBRARY="sky130_fd_sc_hd"
