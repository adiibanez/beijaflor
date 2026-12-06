defmodule BeijaflorWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :beijaflor

  @session_options [
    store: :cookie,
    key: "_beijaflor",
    signing_salt: "colibri1",
    same_site: "Lax",
    max_age: 60 * 60 * 24 * 365
  ]

  socket "/live", Phoenix.LiveView.Socket,
    websocket: [connect_info: [session: @session_options]],
    longpoll: [connect_info: [session: @session_options]]

  # Sin paso de compilación de assets: se sirve priv/static tal cual, con ETag,
  # y el navegador siempre comprueba si hay versión nueva.
  plug Plug.Static,
    at: "/",
    from: :beijaflor,
    gzip: false,
    only: BeijaflorWeb.static_paths(),
    cache_control_for_etags: "no-cache"

  # Tidewave, solo en desarrollo: http://localhost:4000/tidewave
  if Code.ensure_loaded?(Tidewave) do
    plug Tidewave
  end

  if code_reloading? do
    socket "/phoenix/live_reload/socket", Phoenix.LiveReloader.Socket
    plug Phoenix.LiveReloader
    plug Phoenix.CodeReloader
    plug Phoenix.Ecto.CheckRepoStatus, otp_app: :beijaflor
  end

  plug Plug.RequestId
  plug Plug.Telemetry, event_prefix: [:phoenix, :endpoint]

  plug Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    # Lo más grande que llega es un vídeo de diez minutos dejado en el buzón, que puede venir
    # con un mensaje escrito de hasta un millón de letras (Beijaflor.Mensajes).
    length: 20_000_000,
    json_decoder: Phoenix.json_library()

  plug Plug.MethodOverride
  plug Plug.Head
  plug Plug.Session, @session_options
  plug BeijaflorWeb.Router
end
