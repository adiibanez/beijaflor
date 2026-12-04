defmodule Beijaflor.Vivo do
  @moduledoc """
  Lo que llega en directo desde la página de captura (y, más adelante, desde la app):
  pulso, movimiento (`imu`) y lugar.

  Cada medida se reparte al momento a quien esté mirando:

    * **en privado** (`suscribir_privado/0`, solo con el token): todo, tal cual llega;
    * **en público** (`suscribir_publico/0`, la portada): solo el pulso y cuánto movimiento
      hay, y solo si no hay pausa ni retraso. **El lugar no sale nunca en público.**

  Además, las medidas de movimiento y de lugar marcadas con `"guardar"` se guardan en la
  tabla `sensores` (la página manda una por segundo). El pulso se guarda por su camino de
  siempre (`Beijaflor.Pulso`), que aguanta estar sin conexión.
  """
  import Ecto.Query
  alias Beijaflor.{Pulso, Repo}
  alias Beijaflor.Pulso.Estado
  alias Beijaflor.Vivo.Medida

  @privado "vivo:privado"
  @publico "vivo:publico"
  # Por debajo de esto (m/s², sin contar la gravedad) cuenta como estar quieto.
  @umbral_movimiento 0.6

  # Los estados del sensor de pulso, en el orden en que se suelen recorrer.
  #   offline       no hay sensor conectado
  #   connecting    conectando con el sensor por primera vez
  #   reconnecting  se cortó y se está volviendo a conectar
  #   no_contact    conectado, pero el sensor no toca la piel
  #   buffering     hay pulso, pero se está guardando en el dispositivo y aún no ha subido
  #   streaming     el pulso llega en directo
  # Y dos que pone el servidor:
  #   lost          la página de captura dejó de dar señales sin decir adiós
  #   paused        la publicación está en pausa
  @estados ~w(offline connecting reconnecting no_contact buffering streaming)
  @caduca_ms 35_000

  def estados, do: @estados ++ ~w(lost paused)

  @doc """
  La página de captura dice en qué estado está su sensor (lo repite cada pocos segundos
  mientras esté abierta). Se avisa a la portada si cambia.
  """
  def decir_estado(estado, ahora \\ System.system_time(:millisecond)) when estado in @estados do
    antes = estado_publico(ahora)

    Repo.insert!(%Estado{k: "sensor", v: "#{estado}|#{ahora}"},
      on_conflict: {:replace, [:v]},
      conflict_target: :k
    )

    despues = estado_publico(ahora)

    if despues != antes,
      do: Phoenix.PubSub.broadcast(Beijaflor.PubSub, @publico, {:estado_sensor, despues})

    :ok
  end

  @doc """
  El estado del sensor que puede ver cualquiera. `nil` si el pulso se publica con retraso:
  entonces tampoco se dice qué pasa ahora mismo.
  """
  def estado_publico(ahora \\ System.system_time(:millisecond)) do
    cond do
      Pulso.retraso_min() > 0 -> nil
      Pulso.pausado?() -> "paused"
      true -> estado_dicho(ahora)
    end
  end

  defp estado_dicho(ahora) do
    with %Estado{v: v} <- Repo.get(Estado, "sensor"),
         [estado, t] <- String.split(v, "|"),
         {t, ""} <- Integer.parse(t) do
      cond do
        ahora - t <= @caduca_ms -> estado
        estado == "offline" -> "offline"
        true -> "lost"
      end
    else
      _ -> "offline"
    end
  end

  def suscribir_privado, do: Phoenix.PubSub.subscribe(Beijaflor.PubSub, @privado)
  def suscribir_publico, do: Phoenix.PubSub.subscribe(Beijaflor.PubSub, @publico)

  @doc """
  Recibe una medida en directo: `%{"t" => ms, "hr" => n, "imu" => %{…}, "lugar" => %{…}}`,
  con las partes que haya. Lo que no tiene buena pinta se descarta sin más.
  """
  def publicar(medida, ahora \\ System.system_time(:millisecond)) when is_map(medida) do
    t =
      if is_integer(medida["t"]) and abs(medida["t"] - ahora) < 60_000,
        do: medida["t"],
        else: ahora

    limpia = %{
      t: t,
      hr: pulso(medida["hr"]),
      imu: imu(medida["imu"]),
      lugar: lugar(medida["lugar"])
    }

    if limpia.hr || limpia.imu || limpia.lugar do
      Phoenix.PubSub.broadcast(Beijaflor.PubSub, @privado, {:vivo, limpia})
      if medida["guardar"] == true, do: guardar(limpia)
      al_publico(limpia)
    end

    :ok
  end

  defp al_publico(%{hr: hr, imu: imu, t: t}) do
    movimiento = imu && imu[:mov]

    if (hr || movimiento) && Pulso.retraso_min() == 0 && not Pulso.pausado?() do
      Phoenix.PubSub.broadcast(
        Beijaflor.PubSub,
        @publico,
        {:vivo_publico,
         %{t: t, hr: hr, moviendose: movimiento && movimiento >= @umbral_movimiento}}
      )
    end
  end

  defp guardar(%{t: t} = m) do
    filas =
      for {tipo, datos} <- [{"imu", m.imu}, {"lugar", m.lugar}], datos != nil do
        %{t: t, tipo: tipo, datos: Jason.encode!(datos)}
      end

    if filas != [], do: Repo.insert_all(Medida, filas, on_conflict: :nothing)
  end

  @doc "Las medidas guardadas de un tipo (`\"imu\"` o `\"lugar\"`) de las últimas `horas`."
  def recientes(tipo, horas \\ 1, ahora \\ System.system_time(:millisecond))
      when tipo in ~w(imu lugar) do
    desde = ahora - min(max(horas, 1), 48) * 3_600_000

    from(m in Medida,
      where: m.tipo == ^tipo and m.t >= ^desde,
      order_by: m.t,
      select: {m.t, m.datos}
    )
    |> Repo.all()
    |> Enum.map(fn {t, datos} -> Map.put(Jason.decode!(datos), "t", t) end)
  end

  # ---------- limpiar lo que llega ----------

  defp pulso(hr) when is_integer(hr) and hr >= 20 and hr <= 250, do: hr
  defp pulso(_), do: nil

  # a: aceleración con gravedad (m/s²); g: giro (°/s); o: orientación (°);
  # mov: cuánto se ha movido en el último segundo (m/s², sin gravedad).
  defp imu(%{} = i) do
    limpio =
      %{a: trio(i["a"]), g: trio(i["g"]), o: trio(i["o"]), mov: numero(i["mov"], 0, 200)}
      |> Map.reject(fn {_, v} -> is_nil(v) end)

    if limpio == %{}, do: nil, else: limpio
  end

  defp imu(_), do: nil

  defp lugar(%{} = l) do
    with lat when is_number(lat) <- numero(l["lat"], -90, 90),
         lon when is_number(lon) <- numero(l["lon"], -180, 180) do
      %{
        lat: lat,
        lon: lon,
        prec: numero(l["prec"], 0, 100_000),
        alt: numero(l["alt"], -1000, 20_000),
        vel: numero(l["vel"], 0, 400),
        rumbo: numero(l["rumbo"], 0, 360)
      }
      |> Map.reject(fn {_, v} -> is_nil(v) end)
    else
      _ -> nil
    end
  end

  defp lugar(_), do: nil

  defp trio([x, y, z]) when is_number(x) and is_number(y) and is_number(z),
    do: Enum.map([x, y, z], &Float.round(&1 / 1, 2))

  defp trio(_), do: nil

  defp numero(n, minimo, maximo) when is_number(n) and n >= minimo and n <= maximo, do: n
  defp numero(_, _, _), do: nil
end
