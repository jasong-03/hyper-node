FROM ubuntu:24.04

RUN apt-get update && apt-get install -y \
    curl \
    ca-certificates \
    jq \
    gnupg \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /root

# Download Visor
RUN curl -sL "https://binaries.hyperliquid.xyz/Mainnet/hl-visor" -o hl-visor && chmod a+x hl-visor

# Configure Chain
RUN echo '{"chain": "Mainnet"}' > visor.json

# Download and Import GPG Key
RUN curl -sL https://raw.githubusercontent.com/hyperliquid-dex/node/main/pub_key.asc -o pub_key.asc && \
    gpg --import pub_key.asc

# Create data directory
RUN mkdir -p /root/hl/data

# Entrypoint
CMD ["./hl-visor", "run-non-validator"]
