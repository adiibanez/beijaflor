import Config

config :beijaflor, Beijaflor.Repo,
  database: Path.expand("../beijaflor_dev.db", __DIR__),
  pool_size: 5,
  stacktrace: true,
  show_sensitive_data_on_connection_error: true

config :beijaflor, BeijaflorWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: String.to_integer(System.get_env("PORT") || "4000")],
  check_origin: false,
  code_reloader: true,
  debug_errors: true,
  secret_key_base: "l7aLU/JqmwyYzZr0/on78GF1drGcBZ5I9vgUA11e7xt7RYocmXxe/QS2mlrEfes+",
  watchers: []

config :beijaflor, BeijaflorWeb.Endpoint,
  live_reload: [
    web_console_logger: true,
    patterns: [
      ~r"priv/static/(?!uploads/).*(js|css|png|jpeg|jpg|gif|svg)$",
      ~r"priv/i18n/.*(json)$",
      ~r"lib/beijaflor_web/(?:controllers|live|components|router)/?.*\.(ex|heex)$"
    ]
  ]

# En desarrollo el token es "prueba".
config :beijaflor, :pulso, retraso_min: 60, token: "prueba"

config :logger, :default_formatter, format: "[$level] $message\n"
config :phoenix, :stacktrace_depth, 20
config :phoenix, :plug_init_mode, :runtime

config :phoenix_live_view,
  debug_heex_annotations: true,
  debug_attributes: true,
  enable_expensive_runtime_checks: true
