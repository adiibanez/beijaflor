import Config

if System.get_env("PHX_SERVER") do
  config :beijaflor, BeijaflorWeb.Endpoint, server: true
end

# El pulso se puede ajustar por entorno en cualquier modo.
pulso = Application.get_env(:beijaflor, :pulso, [])

pulso =
  case System.get_env("BEIJAFLOR_TOKEN") do
    t when t in [nil, ""] -> pulso
    t -> Keyword.put(pulso, :token, t)
  end

pulso =
  case Integer.parse(System.get_env("RETRASO_MINUTOS") || "") do
    {n, ""} when n >= 0 -> Keyword.put(pulso, :retraso_min, n)
    _ -> pulso
  end

config :beijaflor, :pulso, pulso

# El servidor de modelos propios (DeepSeek u otro modelo abierto) y lo que se sabe de él para
# hacer las cuentas de /consumo. Todo es opcional: lo que falta, la página lo dice.
texto = fn nombre ->
  case System.get_env(nombre) do
    v when v in [nil, ""] -> nil
    v -> String.trim(v)
  end
end

numero = fn nombre ->
  case Float.parse(texto.(nombre) || "") do
    {n, ""} when n >= 0 -> n
    _ -> nil
  end
end

config :beijaflor, :modelos,
  url: texto.("MODELO_URL"),
  nombre: texto.("MODELO_NOMBRE"),
  clave: texto.("MODELO_CLAVE")

config :beijaflor, :consumo,
  nombre: texto.("SERVIDOR_NOMBRE"),
  lugar: texto.("SERVIDOR_LUGAR"),
  # Lo que cuesta el servidor al mes, en euros, se use o no.
  eur_mes: numero.("SERVIDOR_EUR_MES"),
  # Lo que gasta trabajando, en vatios. Hay que medirlo; no se supone.
  vatios: numero.("SERVIDOR_VATIOS"),
  # Lo que el centro de datos añade encima. Hetzner publica 1,13 de media.
  pue: numero.("SERVIDOR_PUE") || 1.13,
  # Gramos de CO2 por kWh de la electricidad que usa. Con fuente, o sin poner.
  g_co2_kwh: numero.("SERVIDOR_G_CO2_KWH")

if config_env() == :prod do
  database_path =
    System.get_env("DATABASE_PATH") ||
      raise "Falta DATABASE_PATH, por ejemplo /data/beijaflor.db"

  config :beijaflor, Beijaflor.Repo,
    database: database_path,
    pool_size: String.to_integer(System.get_env("POOL_SIZE") || "5")

  secret_key_base =
    System.get_env("SECRET_KEY_BASE") ||
      raise "Falta SECRET_KEY_BASE. Genera uno con: mix phx.gen.secret"

  host = System.get_env("PHX_HOST") || "#{System.get_env("FLY_APP_NAME") || "beijaflor"}.fly.dev"
  port = String.to_integer(System.get_env("PORT") || "8080")

  # IPv6 (también acepta IPv4), como pide fly. BIND_IPV4=1 para máquinas sin IPv6.
  ip = if System.get_env("BIND_IPV4"), do: {0, 0, 0, 0}, else: {0, 0, 0, 0, 0, 0, 0, 0}

  config :beijaflor, BeijaflorWeb.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [ip: ip, port: port],
    secret_key_base: secret_key_base
end
