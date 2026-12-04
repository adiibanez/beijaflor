# Beija Flor — Phoenix LiveView. Imagen en dos etapas: compilar el release y ejecutarlo.
FROM elixir:1.18-otp-27-slim AS build
RUN apt-get update -y && apt-get install -y build-essential git && apt-get clean && rm -rf /var/lib/apt/lists/*
WORKDIR /app
ENV MIX_ENV=prod
RUN mix local.hex --force && mix local.rebar --force
COPY mix.exs mix.lock* ./
RUN mix deps.get --only prod
COPY config/config.exs config/prod.exs config/
RUN mix deps.compile
COPY priv priv
COPY lib lib
# El JavaScript de Phoenix y LiveView, tomado de las mismas dependencias.
RUN mix assets.vendor && mix compile
COPY config/runtime.exs config/
RUN mix release

FROM debian:bookworm-slim
RUN apt-get update -y && apt-get install -y libstdc++6 openssl libncurses6 locales ca-certificates && apt-get clean && rm -rf /var/lib/apt/lists/*
RUN sed -i '/en_US.UTF-8/s/^# //g' /etc/locale.gen && locale-gen
ENV LANG=en_US.UTF-8 LANGUAGE=en_US:en LC_ALL=en_US.UTF-8
WORKDIR /app
ENV MIX_ENV=prod PHX_SERVER=true
COPY --from=build /app/_build/prod/rel/beijaflor ./
EXPOSE 8080
CMD ["/app/bin/beijaflor", "start"]
