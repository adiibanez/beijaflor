defmodule BeijaflorWeb.Router do
  use BeijaflorWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {BeijaflorWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug BeijaflorWeb.Plugs.Idioma
    plug BeijaflorWeb.Plugs.Tema
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/api", BeijaflorWeb do
    pipe_through :api

    get "/salud", PulsoController, :salud
    # Público: media por minuto, con retraso.
    get "/pulso", PulsoController, :publico
    # Con token: subir un lote, ver el estado real, pausar.
    post "/pulso", PulsoController, :subir
    get "/pulso/yo", PulsoController, :yo
    get "/pulso/yo/minutos", PulsoController, :minutos
    get "/pulso/yo/dias", PulsoController, :dias
    post "/pulso/pausa", PulsoController, :pausa
  end

  # Lo que la gente deja en la página (mensaje escrito o de voz, o un idioma que falta).
  # Sin cuenta y sin sesión: se manda desde la propia página.
  pipeline :buzon do
    plug :accepts, ["json", "html"]
  end

  scope "/", BeijaflorWeb do
    pipe_through :buzon
    post "/mensajes", MensajeController, :crear
  end

  scope "/", BeijaflorWeb do
    pipe_through :browser

    live_session :publica do
      live "/", InicioLive
      live "/yo", YoLive
      live "/admin", AdminLive
      live "/cockpit", CockpitLive
    end

    # La clave de la trastienda se mete una vez y este navegador se queda dentro.
    post "/admin/entrar", AdminController, :entrar
    post "/admin/salir", AdminController, :salir
    get "/admin/medio/:id", AdminController, :medio

    # Entrar: enlace mágico al correo o Google. Ver BeijaflorWeb.EntrarController.
    post "/entrar", EntrarController, :pedir
    get "/entrar/google", EntrarController, :google
    get "/entrar/google/vuelta", EntrarController, :google_vuelta
    get "/entrar/:ficha", EntrarController, :llegar
    post "/salir", EntrarController, :salir
  end
end
