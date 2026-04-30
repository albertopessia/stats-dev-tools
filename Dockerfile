# Codename of the chosen Debian release
ARG DEBIAN_RELEASE=trixie

FROM docker.io/library/debian:${DEBIAN_RELEASE}

# we need to define this again because the FROM instruction resets arguments
ARG DEBIAN_RELEASE=trixie

# Date and time when the image was built, conforming to RFC 3339
ARG LABEL_CREATED=1970-01-01T00:00:00Z

# Version of the packaged software:
# - MAY match a label or tag in the source code repository
# - MAY be Semantic versioning-compatible
ARG LABEL_VERSION=00.00

# Source control revision identifier for the packaged software
ARG LABEL_REVISION=local

LABEL org.opencontainers.image.created="${LABEL_CREATED}"
LABEL org.opencontainers.image.authors="Alberto Pessia <alberto.pessia@bayer.com>"
LABEL org.opencontainers.image.url="https://github.com/albertopessia/stats-dev-tools"
LABEL org.opencontainers.image.documentation="https://github.com/albertopessia/stats-dev-tools/wiki"
LABEL org.opencontainers.image.source="https://github.com/albertopessia/stats-dev-tools"
LABEL org.opencontainers.image.version="${LABEL_VERSION}"
LABEL org.opencontainers.image.revision="${LABEL_REVISION}"
LABEL org.opencontainers.image.vendor="Alberto Pessia"
LABEL org.opencontainers.image.ref.name="albertopessia/stats-dev-tools:${LABEL_VERSION}"
LABEL org.opencontainers.image.title="Statistical Development Tools"
LABEL org.opencontainers.image.description="Ready-to-use development tools for statisticians."
LABEL org.opencontainers.image.licenses="MIT"
LABEL org.opencontainers.image.base.name="debian:${DEBIAN_RELEASE}"

USER root

ARG DEBIAN_FRONTEND=noninteractive
ARG LANG=C.UTF-8
ARG LANGUAGE=C.UTF-8
ARG TZ=Etc/UTC

# Update and install required packages
RUN set -euo pipefail && \
    echo 'debconf debconf/frontend select teletype' | \
      debconf-set-selections && \
    echo "deb http://deb.debian.org/debian ${DEBIAN_RELEASE}-backports main" | \
      tee /etc/apt/sources.list.d/debian-backports.list && \
    apt-get update && \
    apt-get full-upgrade --yes && \
    apt-get install --yes \
      build-essential cmake \
      libx11-dev libxt-dev libice-dev libsm-dev libxau-dev libxdmcp-dev \
      libxpm-dev libcurl4-openssl-dev libssl-dev libxml2-dev libharfbuzz-dev \
      libfreetype-dev libtiff-dev libuv1-dev libgit2-dev libfribidi-dev \
      libwebp-dev libfontconfig-dev libnlopt-dev librsb-dev libgsl-dev \
      libgmp3-dev libarmadillo-dev libeigen3-dev libmpfr-dev libmpfi-dev \
      libglpk-dev \
      locales locales-all \
      ca-certificates gnupg \
      curl git wget \
      python3 python3-pip python3-venv \
      jq \
      tini \
      pandoc \
      xvfb xfonts-100dpi && \
      apt-get autoremove --yes && \
      apt-get autoclean --yes && \
      apt-get clean --yes && \
      rm -rf /var/lib/apt/lists/*

ARG CRAN_PUBLIC_KEY=95C0FAF38DB3CCAD0C080A7BDC78B2DDEABC47B7
ARG CRAN_VERSION=cran40
ARG DEB_ENTRY="deb http://cloud.r-project.org/bin/linux/debian ${DEBIAN_RELEASE}-${CRAN_VERSION}/"
ARG PPM_URL="https://packagemanager.posit.co/cran/latest/bin/linux/${DEBIAN_RELEASE}-%s/%s"

# Install R and recommended tools
RUN set -euo pipefail && \
    gpg --keyserver keyserver.ubuntu.com --recv-key "${CRAN_PUBLIC_KEY}" && \
    gpg --armor --export "${CRAN_PUBLIC_KEY}" | \
      tee /etc/apt/trusted.gpg.d/cran_key.asc && \
    echo "${DEB_ENTRY}" | tee /etc/apt/sources.list.d/r-backports.list && \
    apt-get update && \
    apt-get full-upgrade --yes && \
    apt-get install --yes r-base-dev && \
    /usr/bin/Rscript --no-echo --vanilla -e \
      "update.packages(ask = FALSE, repos = sprintf(\"${PPM_URL}\", R.version['arch'], substr(getRversion(), 1, 3)))" && \
    apt-get autoremove --yes && \
    apt-get autoclean --yes && \
    apt-get clean --yes && \
    rm -rf /var/lib/apt/lists/* && \
    rm -rf /tmp/Rtmp*

# Install Quarto
ARG QUARTO_URL="https://api.github.com/repos/quarto-dev/quarto-cli/releases/latest"
RUN set -euo pipefail && \
    curl -Ls "$QUARTO_URL" | \
      jq --raw-output '.assets[] | select(.name | endswith("-linux-amd64.deb")) | .browser_download_url' | \
      xargs curl -fsSL -o /tmp/quarto.deb && \
    dpkg -i /tmp/quarto.deb && \
    rm -rf /tmp/quarto.deb

# Install Air
ARG AIR_URL="https://api.github.com/repos/posit-dev/air/releases/latest"
RUN set -euo pipefail && \
    curl -Ls "$AIR_URL" | \
      jq --raw-output '.assets[] | select(.name == "air-x86_64-unknown-linux-gnu.tar.gz") | .browser_download_url' | \
      xargs curl -fsSL -o /tmp/air.tar.gz && \
    tar xzf /tmp/air.tar.gz --transform='s:.*/::' --directory /usr/local/bin air-x86_64-unknown-linux-gnu/air && \
    rm -rf /tmp/air.tar.gz

# user and group for the image
ARG IMG_USER="user"
ARG IMG_UID="9999"
ARG IMG_GID="9999"

# Generate the locale and create the user and their group
RUN set -euo pipefail && \
    echo "en_US.UTF-8 UTF-8" > /etc/locale.gen && \
    echo "en_GB.UTF-8 UTF-8" >> /etc/locale.gen && \
    echo "C.UTF-8 UTF-8" >> /etc/locale.gen && \
    locale-gen && \
    groupadd --gid "${IMG_GID}" "${IMG_USER}" && \
    useradd --uid "${IMG_UID}" --gid "${IMG_GID}" \
      --shell /bin/bash --create-home --no-log-init \
      --inactive -1 "${IMG_USER}" && \
    chown --recursive "${IMG_USER}":"${IMG_USER}" "/home/${IMG_USER}"

USER user
WORKDIR /home/user

ENV USER="user"
ENV HOME="/home/${USER}"
ENV LANG="C.UTF-8"
ENV LANGUAGE="C.UTF-8"
ENV LC_ALL="C.UTF-8"
ENV TZ="Etc/UTC"
ENV MAMBA_EXE="${HOME}/.local/bin/micromamba"
ENV MAMBA_ROOT_PREFIX="/apps/mamba"
ENV MAMBARC="${HOME}/.mambarc"
ENV PIP_DISABLE_PIP_VERSION_CHECK=1
ENV R_LIBS_USER="/apps/R/library"
ENV CMDSTAN="/apps/cmdstan"

COPY --chown=user:user <<'EOT' "${HOME}/.Rprofile"
.First <- function() {
  options(
    repos = c(
      CRAN = PLACEHOLDER,
      ROPENSCI = "https://ropensci.r-universe.dev",
      RHUB = "https://r-hub.r-universe.dev",
      STAN = "https://stan-dev.r-universe.dev"
    )
  )
}
EOT

ARG PPM_URL="https://packagemanager.posit.co/cran/latest/bin/linux/${DEBIAN_RELEASE}-%s/%s"

RUN set -euo pipefail && \
    CRAN_URL_R=$(/usr/bin/Rscript --no-echo --vanilla -e \
      "cat(sprintf(\"${PPM_URL}\", R.version['arch'], substr(getRversion(), 1, 3)))") && \
    sed -i "s|PLACEHOLDER|\"${CRAN_URL_R}\"|" "${HOME}/.Rprofile"

ARG F1="${HOME}/.fricas"
ARG F2="${F1}/usr/local"
ARG FRICAS_URL="https://api.github.com/repos/fricas/fricas/releases/latest"

RUN set -euo pipefail && \
    mkdir --parents "${HOME}/.local/bin" && \
    mkdir --parents "${F2}" && \
    curl -Ls "${FRICAS_URL}" | \
      jq --raw-output '.assets[] | select(.name | endswith(".amd64.tar.bz2")) | .browser_download_url' | \
      xargs curl -fsSL -o /tmp/fricas.tar.bz2 && \
    tar xjf /tmp/fricas.tar.bz2 --directory "${F1}" && \
    sed -i "s|^exec_prefix=|FRICAS_PREFIX=\"${F2}\"\nexport FRICAS_PREFIX\nexec_prefix=|" "${F2}/bin/fricas" && \
    sed -i "s|^exec_prefix=|FRICAS_PREFIX=\"${F2}\"\nexport FRICAS_PREFIX\nexec_prefix=|;s|/usr/local/|${F2}/|" "${F2}/bin/efricas" && \
    chmod +x "${F2}/bin/fricas" && \
    chmod +x "${F2}/bin/efricas" && \
    ln -s "${F2}/bin/fricas" "${HOME}/.local/bin/fricas" && \
    ln -s "${F2}/bin/efricas" "${HOME}/.local/bin/efricas" && \
    rm -rf /tmp/fricas.tar.bz2

COPY --chown=user:user <<'EOT' "${MAMBARC}"
channels:
  - conda-forge
channel_priority: strict
EOT

ARG MICROMAMBA_URL="https://micro.mamba.pm/api/micromamba/linux-64/latest"

RUN set -euo pipefail && \
    curl -Ls "${MICROMAMBA_URL}" | \
      tar xj --directory "${HOME}/.local" bin/micromamba && \
    chmod +x "${MAMBA_EXE}" && \
    rm -rf /tmp/micromamba.tar.bz2

ENV PATH="${HOME}/.local/bin:${PATH}"

ENTRYPOINT ["tini", "--", "/bin/bash"]
