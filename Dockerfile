# define the metamath-base container
FROM ubuntu:26.04 AS metamath-base
RUN apt-get update

# tools used as part of the build process and/or which may also come in handy while
# running or monitoring our metamath commands
RUN apt-get install -y bash
RUN apt-get install -y curl
RUN apt-get install -y zip
RUN apt-get install -y git
RUN apt-get install -y hyperfine

# checkmm-ts: install Node.js (which includes npm) from nodejs.org
RUN apt-get install -y libatomic1
ARG NODE_VERSION=v26.13.1
RUN case "$(dpkg --print-architecture)" in \
      amd64) NODE_ARCH=x64 ;; \
      arm64) NODE_ARCH=arm64 ;; \
      *) echo "unsupported architecture" && exit 1 ;; \
    esac && \
    curl -fsSL "https://nodejs.org/dist/$NODE_VERSION/node-$NODE_VERSION-linux-$NODE_ARCH.tar.gz" \
      | tar -xz -C /usr/local --strip-components=1 --exclude='*.md' --exclude=LICENSE

# upgrade the npm bundled with Node.js, due to advisories in the npm bundled with node
ARG NPM_VERSION=12.2.3
RUN npm install --global npm@$NPM_VERSION

# mmj2: add JRE
RUN apt-get install -y openjdk-25-jre

# mmverify.py: add Python
RUN apt-get install -y python3

# hmm: GHC's runtime links against libnuma
RUN apt-get install -y libnuma1

# versions: record platform and base packages
RUN { \
      echo "== Platform =="; \
      . /etc/os-release && echo "$PRETTY_NAME"; \
      echo; \
      echo "== apt packages =="; \
      dpkg-query -W -f='${Package} ${Version}\n' bash curl zip git hyperfine openjdk-25-jre python3; \
      echo; \
      echo "== Node.js (nodejs.org) =="; \
      echo "node $(node --version)"; \
      echo "npm $(npm --version)"; \
    } > /versions.txt

# define the metamath-build container
FROM metamath-base AS metamath-build
WORKDIR /build

# metamath.exe, checkmm, hmm: dependencies for building C/C++ and Haskell programs
RUN apt-get install -y build-essential

# hmm: dependencies for building Haskell programs
RUN apt-get install -y ghc

# metamath-knife: dependencies for building Rust programs
RUN curl https://sh.rustup.rs -sSf | sh -s -- -y

# metamath-knife: get and build
WORKDIR /build
RUN git clone --depth 1 https://github.com/david-a-wheeler/metamath-knife.git
WORKDIR /build/metamath-knife
RUN PATH="$HOME/.cargo/bin:$PATH" cargo build --release

# metamath.exe: get and build
WORKDIR /build
RUN curl https://us.metamath.org/downloads/metamath.zip -o metamath.zip
RUN unzip metamath.zip -d .
WORKDIR /build/metamath/src
RUN gcc m*.c -o metamath -O3 -funroll-loops -finline-functions -fomit-frame-pointer -Wall -pedantic

# mmverify.py: get
WORKDIR /build
RUN git clone --depth 1 https://github.com/david-a-wheeler/mmverify.py.git

# mmj2: get
WORKDIR /build
RUN git clone --depth 1 https://github.com/digama0/mmj2.git

# hmm: get and build
WORKDIR /build
RUN curl https://us.metamath.org/downloads/hmm.zip -o hmm.zip
RUN unzip hmm.zip -d .
WORKDIR /build/hmm
COPY hmm/Makefile Makefile
COPY hmm/Hmm.hs Hmm.hs
RUN make

# checkmm: get and build
WORKDIR /build/checkmm
RUN curl https://us.metamath.org/downloads/checkmm.cpp -o checkmm.cpp
RUN g++ checkmm.cpp -o checkmmc -O3 -funroll-loops -finline-functions -fomit-frame-pointer -Wall -pedantic -static -flto

# versions: record build tools and the sources built in this stage
WORKDIR /build
RUN { \
      echo; \
      echo "== Build tools =="; \
      dpkg-query -W -f='${Package} ${Version}\n' build-essential ghc; \
      gcc --version | head -n 1; \
      g++ --version | head -n 1; \
      $HOME/.cargo/bin/rustc --version; \
      $HOME/.cargo/bin/cargo --version; \
      echo; \
      echo "== Verifiers built from source =="; \
      echo "metamath.exe: $(./metamath/src/metamath 'exit' | grep -m 1 -i version | sed 's/ *Type HELP.*//')"; \
      echo "metamath-knife: $(./metamath-knife/target/release/metamath-knife --version) (git $(git -C metamath-knife log -1 --format='%h %cs'))"; \
      echo "mmverify.py: git $(git -C mmverify.py log -1 --format='%h %cs')"; \
      echo "mmj2: git $(git -C mmj2 log -1 --format='%h %cs')"; \
      echo "hmm: hmm.zip sha256 $(sha256sum hmm.zip | cut -c 1-16)"; \
      echo "checkmm: checkmm.cpp sha256 $(sha256sum checkmm/checkmm.cpp | cut -c 1-16)"; \
    } > /build/versions.txt

# define the final container
FROM metamath-base

# metamath.exe: copy
COPY --from=metamath-build /build/metamath/src/metamath /usr/bin/metamath

# checkmm: copy
COPY --from=metamath-build /build/checkmm/checkmmc /usr/bin/checkmmc

# metamath-knife: copy
COPY --from=metamath-build /build/metamath-knife/target/release/metamath-knife /usr/bin/metamath-knife

# checkmm-ts
RUN npm install --global checkmm

# yamma-hl-cli
RUN npm install --global yamma-hl-cli

# prettier-plugin-mm (beta)
RUN npm install --global prettier
RUN npm install --global prettier-plugin-mm

# alt-mm (beta)
WORKDIR /git
RUN git clone --depth 1 --no-single-branch https://github.com/Antony74/alt-mm
WORKDIR /git/alt-mm
RUN npm install --omit=dev
RUN npm install --global .

# set.mm: shallow clone
WORKDIR /
RUN git clone --depth 1 https://github.com/metamath/set.mm.git

# metamath-test: shallow clone
RUN git clone --depth 1 https://github.com/david-a-wheeler/metamath-test.git
WORKDIR /metamath-test
COPY metamath-test/test-metamath test-metamath
RUN chmod +x test-metamath

# metamath-test: satisfy its expectations about where to find things

COPY metamath-test/metamath-knife /root/.cargo/bin/metamath-knife
RUN chmod +x /root/.cargo/bin/metamath-knife

COPY metamath-test/checkmm checkmm
RUN chmod +x checkmm

# Comment hmm from metamath-test DRIVERS file
RUN sed -i 's/.\/test-hmmverify/# .\/test-hmmverify/g' DRIVERS

# mmj2: copy
COPY --from=metamath-build /build/mmj2/mmj2jar/mmj2 /usr/bin/mmj2
COPY --from=metamath-build /build/mmj2/mmj2jar/mmj2.jar /usr/bin/mmj2.jar
COPY --from=metamath-build /build/mmj2/mmj2jar/mmj2.jar /metamath-test/mmj2.jar

# mmverify.py: copy
WORKDIR /
COPY --from=metamath-build /build/mmverify.py/mmverify.py /set.mm/mmverify.py
COPY --from=metamath-build /build/mmverify.py/mmverify.py /metamath-test/mmverify.py

# banner, verifier-commands, and benchmark-all
ENV ENV=/root/.bashrc
COPY verifier-commands /set.mm/verifier-commands
COPY banner.js /set.mm/banner.js
RUN echo node /set.mm/banner.js > /root/.bashrc

COPY benchmark-all /set.mm/benchmark-all
RUN chmod +x /set.mm/benchmark-all

# hmm: copy
COPY --from=metamath-build /build/hmm/hmmverify /usr/bin/hmmverify
COPY --from=metamath-build /build/hmm/hmmprint /usr/bin/hmmprint
COPY --from=metamath-build /build/hmm/hmmextract /usr/bin/hmmextract

# versions: combine with build-stage versions, add final-stage installs, and print
COPY --from=metamath-build /build/versions.txt /tmp/build-versions.txt
RUN { \
      cat /tmp/build-versions.txt; \
      echo; \
      echo "== npm global packages =="; \
      npm ls --global --depth=0; \
      echo; \
      echo "== git clones =="; \
      echo "alt-mm: git $(git -C /git/alt-mm log -1 --format='%h %cs')"; \
      echo "set.mm: git $(git -C /set.mm log -1 --format='%h %cs')"; \
      echo "metamath-test: git $(git -C /metamath-test log -1 --format='%h %cs')"; \
    } >> /versions.txt && rm /tmp/build-versions.txt

# When run, launch the shell in set.mm
WORKDIR /set.mm

# versions: print them as the last step of the build
RUN cat /versions.txt

CMD ["bash"]
