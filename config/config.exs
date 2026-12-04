import Config

config :beijaflor,
  ecto_repos: [Beijaflor.Repo],
  generators: [timestamp_type: :utc_datetime]

config :beijaflor, BeijaflorWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: BeijaflorWeb.ErrorHTML, json: BeijaflorWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: Beijaflor.PubSub,
  live_view: [signing_salt: "f4ropyVn"]

# El pulso: con cuántos minutos de retraso se publica (0 = en directo) y el
# secreto para subir datos. Sin token no se acepta ninguna subida.
config :beijaflor, :pulso, retraso_min: 60, token: nil

config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

config :phoenix, :json_library, Jason

import_config "#{config_env()}.exs"
