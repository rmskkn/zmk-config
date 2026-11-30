#!/bin/bash

cd ~
wget https://github.com/zephyrproject-rtos/sdk-ng/releases/download/v0.17.0/zephyr-sdk-0.17.0_linux-x86_64.tar.xz && \
tar xvf zephyr-sdk-0.17.0_linux-x86_64.tar.xz && \
cd zephyr-sdk-0.17.0 && ./setup.sh && \
cd ~ && \
cat > ~/.zephyrrc <<'ZEPHYRRC'
export ZEPHYR_TOOLCHAIN_VARIANT=zephyr
export ZEPHYR_SDK_INSTALL_DIR=$HOME/zephyr-sdk-0.17.0
ZEPHYRRC

grep -qxF 'source ~/.zephyrrc' ~/.bashrc || echo 'source ~/.zephyrrc' >> ~/.bashrc
