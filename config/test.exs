import Config

config :beijaflor, Beijaflor.Repo,
  database: Path.expand("../beijaflor_test.db", __DIR__),
  pool_size: 5,
  pool: Ecto.Adapters.SQL.Sandbox

config :beijaflor, BeijaflorWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "zEn2jjasM+E29orH1Hat5cCla5/5tdbIux/C2qE+TefeBe6QJOob+gkxCJWHel3q",
  server: false

config :beijaflor, :pulso, retraso_min: 60, token: "secreto-test"

config :logger, level: :warning
config :phoenix, :plug_init_mode, :runtime
config :phoenix_live_view, enable_expensive_runtime_checks: true
