defmodule Beijaflor.Pulso do
  @moduledoc """
  El pulso de Adrián.

  Las medidas llegan en lotes desde la página de captura o la app del móvil, cada
  una con su hora real, así que lo que se midió sin conexión entra después sin
  problema. Subir dos veces lo mismo no duplica nada. Hacia fuera solo sale la
  media por minuto, con retraso, y nada mientras está en pausa.

  De cada minuto se guarda además un resumen (`Beijaflor.Pulso.Minuto`): cuántas
  medidas, el pulso medio, el más bajo, el más alto y la variabilidad. Con esos
  resúmenes se hacen los de cada día, que solo ve quien tiene el token.
  """
  import Ecto.Query
  alias Beijaflor.Repo
  alias Beijaflor.Pulso.{Estado, Minuto, Muestra, Variabilidad}

  @tema "pulso"
  @max_muestras 5000
  @t_min 1_577_836_800_000

  def max_muestras, do: @max_muestras
  def retraso_min, do: Application.get_env(:beijaflor, :pulso, [])[:retraso_min] || 0
  def token, do: Application.get_env(:beijaflor, :pulso, [])[:token]

  @doc "Para enterarse de datos nuevos o de un cambio de pausa: llega `:pulso_cambio`."
  def suscribir, do: Phoenix.PubSub.subscribe(Beijaflor.PubSub, @tema)
  defp avisar, do: Phoenix.PubSub.broadcast(Beijaflor.PubSub, @tema, :pulso_cambio)

  @doc """
  Guarda un lote. O entra entero o no entra nada.
  Devuelve `{:ok, %{recibidas: n, nuevas: n}}` o `{:error, motivo}`.
  """
  def guardar_lote(muestras, ahora \\ System.system_time(:millisecond))

  def guardar_lote(muestras, ahora)
      when is_list(muestras) and muestras != [] and length(muestras) <= @max_muestras do
    case Enum.count(muestras, &(not valida?(&1, ahora))) do
      0 ->
        filas =
          Enum.map(muestras, fn m ->
            %{t: m["t"], hr: m["hr"], rr: codificar_rr(m["rr"]), recibido: ahora}
          end)

        {:ok, nuevas} =
          Repo.transaction(fn ->
            nuevas =
              filas
              |> Enum.chunk_every(500)
              |> Enum.reduce(0, fn trozo, acc ->
                {n, _} =
                  Repo.insert_all(Muestra, trozo, on_conflict: :nothing, conflict_target: :t)

                acc + n
              end)

            if nuevas > 0, do: rehacer_minutos(Enum.map(filas, & &1.t))
            nuevas
          end)

        if nuevas > 0, do: avisar()
        {:ok, %{recibidas: length(muestras), nuevas: nuevas}}

      malas ->
        {:error, "#{malas} medidas no válidas; no se guardó ninguna"}
    end
  end

  def guardar_lote(_, _), do: {:error, "Se espera \"muestras\": de 1 a #{@max_muestras} medidas"}

  defp valida?(%{"t" => t, "hr" => hr} = m, ahora)
       when is_integer(t) and is_integer(hr) and t > @t_min and t <= ahora + 300_000 and
              hr >= 20 and hr <= 250 do
    case Map.get(m, "rr") do
      nil ->
        true

      rr when is_list(rr) and length(rr) <= 16 ->
        Enum.all?(rr, &(is_integer(&1) and &1 > 100 and &1 < 5000))

      _ ->
        false
    end
  end

  defp valida?(_, _), do: false

  defp codificar_rr(rr) when is_list(rr) and rr != [], do: Jason.encode!(rr)
  defp codificar_rr(_), do: nil

  @doc "Lo que puede ver cualquiera: media por minuto de las últimas `horas`, con retraso."
  def publico(horas \\ 6, ahora \\ System.system_time(:millisecond)) do
    horas = horas |> max(1) |> min(48)
    retraso = retraso_min()
    base = %{pausado: pausado?(), retraso_min: retraso, ahora: ahora, horas: horas}

    if base.pausado do
      Map.put(base, :puntos, [])
    else
      hasta = ahora - retraso * 60_000
      desde = hasta - horas * 3_600_000

      puntos =
        from(m in Muestra,
          where: m.t > ^desde and m.t <= ^hasta,
          group_by: fragment("(? / 60000) * 60000", m.t),
          order_by: fragment("(? / 60000) * 60000", m.t),
          select: {fragment("(? / 60000) * 60000", m.t), avg(m.hr)}
        )
        |> Repo.all()
        |> Enum.map(fn {minuto, media} -> {minuto, round(media)} end)

      base |> Map.put(:puntos, puntos) |> Map.put(:desde, desde) |> Map.put(:hasta, hasta)
    end
  end

  @doc """
  El pulso más reciente que se puede ver desde fuera, en latidos por minuto: la media del
  último minuto entero ya publicado (con el retraso de siempre). `nil` si está en pausa o
  si no hay datos de las últimas `horas`. Marca el ritmo de los corazones de la portada.
  """
  def pulso_visible(horas \\ 6, ahora \\ System.system_time(:millisecond)) do
    hasta = ahora - retraso_min() * 60_000
    desde = hasta - (horas |> max(1) |> min(48)) * 3_600_000

    ultimo =
      Repo.one(
        from m in Minuto,
          where: m.minuto > ^(desde - 60_000) and m.minuto <= ^(hasta - 60_000),
          order_by: [desc: m.minuto],
          limit: 1,
          select: {m.hr_suma, m.n}
      )

    case ultimo do
      {suma, n} -> if pausado?(), do: nil, else: round(suma / n)
      nil -> nil
    end
  end

  @doc "Estado real, sin retraso. Solo para quien tiene el token."
  def resumen do
    # El total sale de los resúmenes por minuto: contar las medidas una a una se hace
    # lento cuando hay meses de datos, y esto se pregunta cada minuto.
    total = Repo.one(from m in Minuto, select: coalesce(sum(m.n), 0))
    ultimo = Repo.one(from m in Muestra, select: max(m.t))
    %{total: total, ultimo: ultimo, pausado: pausado?(), retraso_min: retraso_min()}
  end

  # ---------- resúmenes ----------

  @doc """
  Para quien tiene el token: de cada minuto de las últimas `horas`, sin retraso,
  `{minuto, pulso medio, variabilidad}`. La variabilidad es `nil` si el sensor no dio
  bastantes intervalos RR en ese minuto.
  """
  def minutos(horas \\ 24, ahora \\ System.system_time(:millisecond)) do
    horas = horas |> max(1) |> min(72)
    desde = ahora - horas * 3_600_000

    from(m in Minuto,
      where: m.minuto > ^(desde - 60_000) and m.minuto <= ^ahora,
      order_by: m.minuto
    )
    |> Repo.all()
    |> Enum.map(&{&1.minuto, round(&1.hr_suma / &1.n), vfc(&1.rr_pares, &1.rr_cuadrados)})
  end

  @doc """
  Para quien tiene el token: un resumen de cada día con datos entre los últimos `cuantos`.

  El día va de medianoche a medianoche de quien pregunta: `desfase_min` son sus minutos
  de diferencia con UTC (60 en Madrid en invierno).

  De cada día: `minutos` con pulso, pulso `media`, `min` y `max`, pulso en `reposo`
  (el del 5 % de minutos más tranquilos; hacen falta 30 minutos de datos) y `vfc`.
  """
  def dias(cuantos \\ 14, desfase_min \\ 0, ahora \\ System.system_time(:millisecond)) do
    cuantos = cuantos |> max(1) |> min(92)
    desfase = (desfase_min |> max(-840) |> min(840)) * 60_000
    hoy = Integer.floor_div(ahora + desfase, 86_400_000)
    desde = (hoy - cuantos + 1) * 86_400_000 - desfase

    from(m in Minuto, where: m.minuto >= ^desde and m.minuto <= ^ahora, order_by: m.minuto)
    |> Repo.all()
    |> Enum.group_by(&Integer.floor_div(&1.minuto + desfase, 86_400_000))
    |> Enum.sort()
    |> Enum.map(fn {dia, minutos} -> resumir_dia(dia, minutos) end)
  end

  defp resumir_dia(dia, minutos) do
    medidas = Enum.sum(Enum.map(minutos, & &1.n))

    %{
      dia: ~D[1970-01-01] |> Date.add(dia) |> Date.to_iso8601(),
      minutos: length(minutos),
      media: round(Enum.sum(Enum.map(minutos, & &1.hr_suma)) / medidas),
      min: minutos |> Enum.map(& &1.hr_min) |> Enum.min(),
      max: minutos |> Enum.map(& &1.hr_max) |> Enum.max(),
      reposo: reposo(Enum.map(minutos, &(&1.hr_suma / &1.n))),
      vfc:
        vfc(
          Enum.sum(Enum.map(minutos, & &1.rr_pares)),
          Enum.sum(Enum.map(minutos, & &1.rr_cuadrados))
        )
    }
  end

  # El pulso del 5 % de minutos más tranquilos del día.
  defp reposo(medias) when length(medias) >= 30 do
    medias |> Enum.sort() |> Enum.at(ceil(0.05 * length(medias)) - 1) |> round()
  end

  defp reposo(_), do: nil

  defp vfc(pares, cuadrados) do
    case Variabilidad.rmssd(pares, cuadrados) do
      nil -> nil
      rmssd -> round(rmssd)
    end
  end

  @doc "Rehace el resumen de los minutos donde caen esos momentos, a partir de las medidas guardadas."
  def rehacer_minutos(momentos) do
    momentos
    |> Enum.map(&(Integer.floor_div(&1, 60_000) * 60_000))
    |> Enum.uniq()
    |> Enum.each(&rehacer_minuto/1)
  end

  @doc "Rehace todos los resúmenes desde cero. Se usa una vez, al crear la tabla de resúmenes."
  def rehacer_todo do
    Repo.delete_all(Minuto)

    from(m in Muestra, distinct: true, select: fragment("(? / 60000) * 60000", m.t))
    |> Repo.all()
    |> Enum.each(&rehacer_minuto/1)
  end

  defp rehacer_minuto(minuto) do
    medidas =
      Repo.all(
        from m in Muestra,
          where: m.t >= ^minuto and m.t < ^(minuto + 60_000),
          order_by: m.t,
          select: {m.hr, m.rr}
      )

    case medidas do
      [] ->
        Repo.delete_all(from m in Minuto, where: m.minuto == ^minuto)

      _ ->
        pulsos = Enum.map(medidas, &elem(&1, 0))

        {pares, cuadrados} =
          medidas |> Enum.flat_map(fn {_, rr} -> descodificar_rr(rr) end) |> Variabilidad.pares()

        Repo.insert!(
          %Minuto{
            minuto: minuto,
            n: length(pulsos),
            hr_suma: Enum.sum(pulsos),
            hr_min: Enum.min(pulsos),
            hr_max: Enum.max(pulsos),
            rr_pares: pares,
            rr_cuadrados: cuadrados
          },
          on_conflict: {:replace_all_except, [:minuto]},
          conflict_target: :minuto
        )
    end
  end

  defp descodificar_rr(nil), do: []

  defp descodificar_rr(texto) do
    case Jason.decode(texto) do
      {:ok, rr} when is_list(rr) -> rr
      _ -> []
    end
  end

  # ---------- pausa ----------

  def pausado? do
    case Repo.get(Estado, "pausado") do
      %Estado{v: "1"} -> true
      _ -> false
    end
  end

  def pausar(pausado) when is_boolean(pausado) do
    Repo.insert!(%Estado{k: "pausado", v: if(pausado, do: "1", else: "0")},
      on_conflict: {:replace, [:v]},
      conflict_target: :k
    )

    avisar()
    :ok
  end
end
