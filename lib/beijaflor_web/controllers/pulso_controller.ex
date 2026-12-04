defmodule BeijaflorWeb.PulsoController do
  use BeijaflorWeb, :controller
  alias Beijaflor.Pulso

  plug :sin_cache
  plug :con_token when action in [:subir, :yo, :minutos, :dias, :pausa]

  def salud(conn, _), do: json(conn, %{ok: true})

  def publico(conn, params) do
    horas =
      case Integer.parse(params["horas"] || "") do
        {n, ""} -> n
        _ -> 6
      end

    datos = Pulso.publico(horas)

    json(
      conn,
      datos
      |> Map.drop([:desde, :hasta])
      |> Map.update!(:puntos, &Enum.map(&1, fn {t, hr} -> [t, hr] end))
    )
  end

  def subir(conn, %{"muestras" => muestras}) do
    case Pulso.guardar_lote(muestras) do
      {:ok, r} -> json(conn, Map.put(r, :ok, true))
      {:error, motivo} -> conn |> put_status(400) |> json(%{error: motivo})
    end
  end

  def subir(conn, _), do: conn |> put_status(400) |> json(%{error: "Se espera \"muestras\""})

  def yo(conn, _), do: json(conn, Pulso.resumen())

  # Media y variabilidad de cada minuto de las últimas horas, sin retraso.
  def minutos(conn, params) do
    puntos = params["horas"] |> entero(24) |> Pulso.minutos()
    json(conn, %{puntos: Enum.map(puntos, &Tuple.to_list/1)})
  end

  # Un resumen de cada día. `desfase_min`: minutos de quien pregunta respecto a UTC.
  def dias(conn, params) do
    json(conn, %{dias: Pulso.dias(entero(params["dias"], 14), entero(params["desfase_min"], 0))})
  end

  defp entero(texto, defecto) do
    case Integer.parse(texto || "") do
      {n, ""} -> n
      _ -> defecto
    end
  end

  def pausa(conn, %{"pausado" => pausado}) when is_boolean(pausado) do
    :ok = Pulso.pausar(pausado)
    json(conn, %{ok: true, pausado: pausado})
  end

  def pausa(conn, _),
    do: conn |> put_status(400) |> json(%{error: "Se espera \"pausado\": true o false"})

  defp sin_cache(conn, _), do: put_resp_header(conn, "cache-control", "no-store")

  defp con_token(conn, _) do
    esperado = Pulso.token()

    dado =
      case get_req_header(conn, "authorization") do
        ["Bearer " <> t | _] -> t
        _ -> ""
      end

    cond do
      esperado in [nil, ""] ->
        conn
        |> put_status(503)
        |> json(%{error: "Falta BEIJAFLOR_TOKEN en el servidor"})
        |> halt()

      Plug.Crypto.secure_compare(dado, esperado) ->
        conn

      true ->
        conn |> put_status(401) |> json(%{error: "Token incorrecto"}) |> halt()
    end
  end
end
