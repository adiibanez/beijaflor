defmodule Beijaflor.Consumo do
  @moduledoc """
  La cuenta de lo que se gasta al usar modelos propios. Cada uso se apunta (modelo, tokens y
  tiempo; nunca el texto ni la persona) y cualquiera puede ver el total en `/consumo`, con lo
  que cuesta en dinero, electricidad y CO2 (`Beijaflor.Huella`).

  Los datos del servidor llegan por entorno (ver `config/runtime.exs`). Lo que no se sabe se
  queda sin poner y la página lo dice.
  """
  import Ecto.Query
  alias Beijaflor.Consumo.Uso
  alias Beijaflor.{Huella, Repo}

  @doc "Lo que se sabe del servidor: nombre, lugar, precio, vatios, PUE y gramos de CO2 por kWh."
  def servidor, do: Application.get_env(:beijaflor, :consumo, [])

  @tema "consumo"

  @doc "Para enterarse de cada uso nuevo: llega `:consumo_cambio`."
  def suscribir, do: Phoenix.PubSub.subscribe(Beijaflor.PubSub, @tema)

  @doc "Apunta un uso. `uso` lleva `:modelo`, `:tokens_entrada`, `:tokens_salida` y `:ms`."
  def apuntar(uso) do
    apuntado =
      Repo.insert(%Uso{
        modelo: to_string(uso[:modelo] || "?"),
        tokens_entrada: entero(uso[:tokens_entrada]),
        tokens_salida: entero(uso[:tokens_salida]),
        ms: entero(uso[:ms]),
        creado: System.system_time(:millisecond)
      })

    Phoenix.PubSub.broadcast(Beijaflor.PubSub, @tema, :consumo_cambio)
    apuntado
  end

  @doc """
  El total desde `desde` (milisegundos desde 1970; 0 = desde siempre), con su huella:
  `%{veces: _, tokens_entrada: _, tokens_salida: _, ms: _, eur: _, kwh: _, g_co2: _}`.
  """
  def resumen(desde \\ 0) do
    suma =
      Repo.one(
        from u in Uso,
          where: u.creado >= ^desde,
          select: %{
            veces: count(),
            tokens_entrada: coalesce(sum(u.tokens_entrada), 0),
            tokens_salida: coalesce(sum(u.tokens_salida), 0),
            ms: coalesce(sum(u.ms), 0)
          }
      )

    Map.merge(suma, Huella.calcular(suma.ms, servidor()))
  end

  defp entero(n) when is_integer(n) and n >= 0, do: n
  defp entero(_), do: 0
end
