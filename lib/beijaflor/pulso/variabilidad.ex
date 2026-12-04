defmodule Beijaflor.Pulso.Variabilidad do
  @moduledoc """
  Variabilidad del pulso (VFC): cuánto cambia el tiempo entre un latido y el siguiente.

  Se mide con el RMSSD, la medida habitual para ratos cortos: la raíz de la media de los
  cuadrados de las diferencias entre intervalos RR seguidos, en milisegundos.

  La app del móvil hace la misma cuenta, con las mismas reglas, en `Variabilidad.swift`.
  """

  # Intervalos que puede dar un corazón: de 30 a 200 latidos por minuto.
  @rr_min 300
  @rr_max 2000
  # Un salto de más del 20 % respecto al intervalo anterior es un latido perdido o de más
  # (o la banda que se mueve), no variabilidad: ese par no cuenta.
  @salto_maximo 0.2
  # Con menos pares que estos el número no dice nada.
  @pares_minimos 20

  @doc """
  Las diferencias que cuentan entre intervalos seguidos: `{cuántas, suma de sus cuadrados}`.
  Varios ratos se juntan sumando las dos cosas.
  """
  def pares(rr) when is_list(rr) do
    rr
    |> Enum.zip(Enum.drop(rr, 1))
    |> Enum.reduce({0, 0.0}, fn {antes, despues}, {n, cuadrados} = acumulado ->
      diferencia = despues - antes

      if antes in @rr_min..@rr_max and despues in @rr_min..@rr_max and
           abs(diferencia) <= @salto_maximo * antes do
        {n + 1, cuadrados + diferencia * diferencia}
      else
        acumulado
      end
    end)
  end

  @doc "RMSSD en milisegundos a partir de pares ya contados, o `nil` si no hay bastantes."
  def rmssd(pares, cuadrados) when is_integer(pares) and pares >= @pares_minimos,
    do: :math.sqrt(cuadrados / pares)

  def rmssd(_, _), do: nil
end
