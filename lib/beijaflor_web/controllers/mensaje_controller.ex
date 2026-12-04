defmodule BeijaflorWeb.MensajeController do
  @moduledoc """
  Recibe lo que la gente deja en la página: un mensaje escrito o de voz, o un idioma que falta.
  Es público y sin cuenta, para quien solo tiene un ordenador prestado. Ver `Beijaflor.Mensajes`.
  """
  use BeijaflorWeb, :controller
  alias Beijaflor.Mensajes

  def crear(conn, datos) do
    cond do
      # Un campo que la gente no ve y los robots rellenan.
      (datos["web"] || "") != "" ->
        json(conn, %{ok: true})

      not Mensajes.deja_pasar?(quien(conn)) ->
        conn |> put_status(429) |> json(%{error: "demasiados"})

      true ->
        case Mensajes.guardar(leer(datos)) do
          {:ok, _} -> json(conn, %{ok: true})
          {:error, motivo} -> conn |> put_status(422) |> json(%{error: to_string(motivo)})
        end
    end
  end

  defp leer(datos) do
    base = %{
      tipo: datos["tipo"],
      texto: datos["texto"],
      contacto: datos["contacto"],
      lang: datos["lang"],
      transcripcion: datos["transcripcion"]
    }

    case datos["audio"] do
      %Plug.Upload{path: ruta, content_type: tipo} ->
        Map.merge(base, %{audio: File.read!(ruta), audio_tipo: tipo})

      _ ->
        base
    end
  end

  # En Fly la dirección de quien escribe viene en una cabecera; fuera de Fly, la de la conexión.
  defp quien(conn) do
    case get_req_header(conn, "fly-client-ip") do
      [ip | _] -> ip
      _ -> conn.remote_ip |> :inet.ntoa() |> to_string()
    end
  end
end
