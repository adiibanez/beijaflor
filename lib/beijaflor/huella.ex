defmodule Beijaflor.Huella do
  @moduledoc """
  Las consecuencias de usar el servidor de modelos, en números: dinero, electricidad y CO2.
  Solo cuentas, sin base de datos, para que se puedan comprobar a mano.

  Las tres salen del tiempo que el servidor estuvo ocupado:

    * dinero = tiempo × (precio del mes ÷ segundos de un mes de 30 días)
    * electricidad = tiempo × vatios del servidor × PUE (lo que añade el centro de datos)
    * CO2 = electricidad × gramos de CO2 por kWh

  Si falta un dato (por ejemplo, todavía nadie ha medido los vatios), ese resultado es `nil`:
  no se inventa.
  """

  @segundos_mes 30 * 24 * 3600

  @doc """
  `ms` es el tiempo ocupado en milisegundos. `datos` lleva lo que se sepa del servidor:
  `:eur_mes`, `:vatios`, `:pue` y `:g_co2_kwh`.
  Devuelve `%{eur: _, kwh: _, g_co2: _}`.
  """
  def calcular(ms, datos) when is_integer(ms) and ms >= 0 do
    segundos = ms / 1000
    kwh = kwh(segundos, datos[:vatios], datos[:pue])

    %{
      eur: por(segundos / @segundos_mes, datos[:eur_mes]),
      kwh: kwh,
      g_co2: por(kwh, datos[:g_co2_kwh])
    }
  end

  defp kwh(segundos, vatios, pue) when is_number(vatios) and is_number(pue),
    do: segundos * vatios * pue / 3_600_000

  defp kwh(_, _, _), do: nil

  defp por(a, b) when is_number(a) and is_number(b), do: a * b
  defp por(_, _), do: nil
end
