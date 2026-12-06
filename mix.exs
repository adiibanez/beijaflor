defmodule Beijaflor.MixProject do
  use Mix.Project

  def project do
    [
      app: :beijaflor,
      version: "0.1.0",
      elixir: "~> 1.15",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      listeners: [Phoenix.CodeReloader]
    ]
  end

  def application do
    [
      mod: {Beijaflor.Application, []},
      extra_applications: [:logger, :runtime_tools, :inets, :ssl]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:phoenix, "~> 1.8.16"},
      {:phoenix_ecto, "~> 4.7"},
      {:ecto_sql, "~> 3.14"},
      {:ecto_sqlite3, "~> 0.26"},
      {:phoenix_html, "~> 4.4"},
      {:phoenix_live_view, "~> 1.2"},
      {:phoenix_live_reload, "~> 1.6", only: :dev},
      # Tidewave: el asistente ve la app en marcha (rutas, logs, base de datos). Solo en desarrollo.
      {:tidewave, "~> 0.9", only: :dev},
      {:jason, "~> 1.4"},
      {:bandit, "~> 1.14"}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get", "ecto.setup", "assets.vendor"],
      "ecto.setup": ["ecto.create", "ecto.migrate"],
      "ecto.reset": ["ecto.drop", "ecto.setup"],
      # Copia el JavaScript de Phoenix y LiveView desde deps/ a priv/static/vendor/.
      # No hay paso de compilación de assets: ni node, ni esbuild, ni tailwind.
      "assets.vendor": [
        "cmd mkdir -p priv/static/vendor",
        "cmd cp deps/phoenix/priv/static/phoenix.mjs priv/static/vendor/phoenix.mjs",
        "cmd cp deps/phoenix_live_view/priv/static/phoenix_live_view.esm.js priv/static/vendor/phoenix_live_view.esm.js"
      ],
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"]
    ]
  end
end
