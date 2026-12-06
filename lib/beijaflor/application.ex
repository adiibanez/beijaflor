defmodule Beijaflor.Application do
  @moduledoc false
  use Application

  @impl true
  def start(_type, _args) do
    Beijaflor.Mensajes.preparar()
    Beijaflor.Cockpits.preparar()

    children = [
      Beijaflor.Repo,
      # En producción la base de datos vive en un volumen: se migra al arrancar.
      {Ecto.Migrator,
       repos: Application.fetch_env!(:beijaflor, :ecto_repos), skip: skip_migrations?()},
      {Phoenix.PubSub, name: Beijaflor.PubSub},
      # Quién está mirando la página ahora mismo: los colibrís de cada cual.
      BeijaflorWeb.Presencia,
      BeijaflorWeb.Endpoint
    ]

    Supervisor.start_link(children, strategy: :one_for_one, name: Beijaflor.Supervisor)
  end

  @impl true
  def config_change(changed, _new, removed) do
    BeijaflorWeb.Endpoint.config_change(changed, removed)
    :ok
  end

  # Solo dentro de un release; en desarrollo se usa `mix ecto.migrate`.
  defp skip_migrations?, do: System.get_env("RELEASE_NAME") == nil
end
