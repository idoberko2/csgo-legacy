# CS:GO Legacy Server Image
# Based on the Pterodactyl SteamRT3 image which handles the CS:GO
# execution environment natively without 32-bit dependency hacks.
FROM ghcr.io/1zc/steamrt3-pterodactyl:latest

# The base image sets USER to 'container' which doesn't exist outside Pterodactyl.
# Switch to root first (always resolvable), then create the user.
USER root
RUN useradd -m -d /home/container -s /bin/bash container

# Download plugins at build time into a staging directory.
# They are extracted at runtime after SteamCMD creates the game directory.
RUN mkdir -p /opt/csgo-plugins && \
    # MetaMod:Source 1.12 stable
    curl -sSL -o /opt/csgo-plugins/metamod.tar.gz \
    "https://mms.alliedmods.net/mmsdrop/1.12/mmsource-1.12.0-git1219-linux.tar.gz" && \
    # SourceMod 1.12 stable
    curl -sSL -o /opt/csgo-plugins/sourcemod.tar.gz \
    "https://sm.alliedmods.net/smdrop/1.12/sourcemod-1.12.0-git7223-linux.tar.gz" && \
    # NoLobbyReservation plugin (compiled .smx from vanz666 0.0.2)
    curl -sSL -o /opt/csgo-plugins/nolobby.zip \
    "https://github.com/vanz666/NoLobbyReservation/releases/download/0.0.2/nolobbyreservation.zip" && \
    apt-get update && apt-get install -y unzip && \
    unzip /opt/csgo-plugins/nolobby.zip -d /opt/csgo-plugins/ext && \
    mv /opt/csgo-plugins/ext/addons/sourcemod/plugins/nolobbyreservation.smx /opt/csgo-plugins/nolobbyreservation.smx && \
    rm -rf /opt/csgo-plugins/nolobby.zip /opt/csgo-plugins/ext && \
    # Fixed gamedata from eldoradoel fork for CS:GO Legacy
    curl -sSL -o /opt/csgo-plugins/nolobbyreservation.games.txt \
    "https://github.com/eldoradoel/NoLobbyReservation/raw/refs/heads/master/csgo/addons/sourcemod/gamedata/nolobbyreservation.games.txt" && \
    apt-get purge -y unzip && apt-get autoremove -y && rm -rf /var/lib/apt/lists/*

# Custom entrypoint that handles SteamCMD, plugin install, steam.inf patch, and server launch
COPY entrypoint-csgo.sh /entrypoint-csgo.sh
RUN chmod +x /entrypoint-csgo.sh && \
    chown -R container:container /home/container /entrypoint-csgo.sh /opt/csgo-plugins

# Switch back to the container user to run SteamCMD and the server
USER container
WORKDIR /home/container

CMD ["/bin/bash", "/entrypoint-csgo.sh"]
