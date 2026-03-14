#!/bin/bash
set -e

cd /home/container

# ============================================================
# 1. SteamCMD: Download / update CS:GO dedicated server
# ============================================================
if [ ! -d "./steamcmd" ]; then
    echo ">> Installing SteamCMD..."
    mkdir -p ./steamcmd
    curl -sSL -o /tmp/steamcmd.tar.gz https://steamcdn-a.akamaihd.net/client/installer/steamcmd_linux.tar.gz
    tar -xzf /tmp/steamcmd.tar.gz -C ./steamcmd
    rm /tmp/steamcmd.tar.gz
fi

# If SRCDS_STOP_UPDATE is 0, OR if the server binary is missing, we must update/download.
if [ "${SRCDS_STOP_UPDATE:-0}" -eq 0 ] || [ ! -f "./srcds_run" ]; then
    if [ ! -f "./srcds_run" ]; then
        echo ">> srcds_run not found. Forcing update even if SRCDS_STOP_UPDATE=1..."
    fi
    echo ">> Updating CS:GO server files (AppID: 740)..."
    mkdir -p ./steamapps
    ./steamcmd/steamcmd.sh \
        +force_install_dir /home/container \
        +login anonymous \
        +app_update 740 validate \
        +quit

    # Copy steamclient libraries
    mkdir -p ./.steam/sdk32 ./.steam/sdk64
    cp -f ./steamcmd/linux32/steamclient.so ./.steam/sdk32/steamclient.so 2>/dev/null || true
    cp -f ./steamcmd/linux64/steamclient.so ./.steam/sdk64/steamclient.so 2>/dev/null || true
else
    echo ">> Skipping SteamCMD update (SRCDS_STOP_UPDATE=1)"
fi

# ============================================================
# 2. Install plugins (MetaMod, SourceMod, NoLobbyReservation)
# ============================================================
PLUGINS_DIR="/opt/csgo-plugins"
CSGO_DIR="/home/container/csgo"

if [ -d "${CSGO_DIR}" ]; then
    # Install MetaMod if not already present
    if [ ! -d "${CSGO_DIR}/addons/metamod" ]; then
        echo ">> Installing MetaMod:Source..."
        tar -xzf ${PLUGINS_DIR}/metamod.tar.gz -C ${CSGO_DIR}
    else
        echo ">> MetaMod already installed, skipping."
    fi

    # Install SourceMod if not already present
    if [ ! -d "${CSGO_DIR}/addons/sourcemod" ]; then
        echo ">> Installing SourceMod..."
        tar -xzf ${PLUGINS_DIR}/sourcemod.tar.gz -C ${CSGO_DIR}
    else
        echo ">> SourceMod already installed, skipping."
    fi

    # Install NoLobbyReservation plugin
    if [ -f "${PLUGINS_DIR}/nolobbyreservation.smx" ]; then
        echo ">> Installing NoLobbyReservation plugin..."
        mkdir -p ${CSGO_DIR}/addons/sourcemod/plugins
        mkdir -p ${CSGO_DIR}/addons/sourcemod/gamedata
        cp -f ${PLUGINS_DIR}/nolobbyreservation.smx ${CSGO_DIR}/addons/sourcemod/plugins/
        
        # Fixed gamedata from eldoradoel fork for CS:GO Legacy
        if [ -f "${PLUGINS_DIR}/nolobbyreservation.games.txt" ]; then
            mkdir -p ${CSGO_DIR}/addons/sourcemod/gamedata
            cp -f ${PLUGINS_DIR}/nolobbyreservation.games.txt ${CSGO_DIR}/addons/sourcemod/gamedata/
        fi
    fi
else
    echo ">> WARNING: ${CSGO_DIR} not found. Plugins cannot be installed."
fi

# ============================================================
# 3. Patch steam.inf: Change appID from 730 to 4465480
# ============================================================
STEAM_INF="${CSGO_DIR}/steam.inf"
if [ -f "${STEAM_INF}" ]; then
    echo ">> Patching steam.inf (appID 730 -> 4465480)..."
    sed -i 's/appID=730/appID=4465480/g' "${STEAM_INF}"
else
    echo ">> WARNING: steam.inf not found at ${STEAM_INF}. Skipping patch."
fi

# ============================================================
# 4. Launch srcds (CS:GO dedicated server)
# ============================================================
echo ">> Starting CS:GO server..."

exec ./srcds_run \
    -game csgo \
    -console \
    -port ${SRCDS_PORT:-27015} \
    -ip 0.0.0.0 \
    -usercon \
    +sv_lan 0 \
    -tickrate ${SRCDS_TICKRATE:-128} \
    +map ${SRCDS_STARTMAP:-de_dust2} \
    +mapgroup ${SRCDS_MAPGROUP:-mg_active} \
    +hostname "${SRCDS_HOSTNAME:-[MBR] Counter-Strike}" \
    +mp_match_end_restart 1 \
    +maxplayers ${SRCDS_MAXPLAYERS:-14} \
    -maxplayers_override ${SRCDS_MAXPLAYERS:-14} \
    +sv_setsteamaccount ${SRCDS_TOKEN} \
    +rcon_password ${SRCDS_RCONPW} \
    +sv_password ${SRCDS_PW} \
    -norestart \
    +tv_port ${SRCDS_TV_PORT:-27020}
