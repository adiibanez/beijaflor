defmodule BeijaflorWeb.AdminController do
  @moduledoc """
  La puerta de la trastienda. Comprueba la clave una vez y deja el sello en la sesión, para no
  tener que meterla cada vez (ver `BeijaflorWeb.AdminLive`). Seis intentos cada diez minutos por
  dirección, para que nadie pruebe claves a lo loco.
  """
  use BeijaflorWeb, :controller
  alias Beijaflor.{Mensajes, Pulso}
  alias BeijaflorWeb.AdminLive

  def entrar(conn, datos) do
    dada = datos["clave"]
    esperada = Pulso.token()

    cond do
      not Mensajes.deja_pasar?("admin:" <> quien(conn)) ->
        redirect(conn, to: "/admin?fallo=espera")

      is_binary(dada) and esperada not in [nil, ""] and
          Plug.Crypto.secure_compare(String.trim(dada), esperada) ->
        conn
        |> configure_session(renew: true)
        |> put_session(:admin, AdminLive.sello())
        |> redirect(to: "/admin")

      true ->
        redirect(conn, to: "/admin?fallo=clave")
    end
  end

  def salir(conn, _datos) do
    conn |> delete_session(:admin) |> redirect(to: "/admin")
  end

  @doc "La voz o el vídeo de un mensaje, solo para quien ya entró."
  def medio(conn, %{"id" => id}) do
    with true <- AdminLive.sello_bueno?(get_session(conn, :admin)),
         {n, ""} <- Integer.parse(id),
         {tipo, bytes} <- Mensajes.medio(n) do
      conn
      |> put_resp_content_type(tipo, nil)
      |> put_resp_header("cache-control", "private, no-store")
      |> put_resp_header("accept-ranges", "bytes")
      |> trozo(bytes)
    else
      _ -> send_resp(conn, 404, "")
    end
  end

  @doc "Lo escrito en un mensaje, entero: la lista solo enseña el principio de los muy largos."
  def texto(conn, %{"id" => id}) do
    with true <- AdminLive.sello_bueno?(get_session(conn, :admin)),
         {n, ""} <- Integer.parse(id),
         escrito when is_binary(escrito) <- Mensajes.texto(n) do
      conn
      |> put_resp_content_type("text/plain")
      |> put_resp_header("cache-control", "private, no-store")
      |> send_resp(200, escrito)
    else
      _ -> send_resp(conn, 404, "")
    end
  end

  # Entero, o el trozo que pida el reproductor (Safari no reproduce vídeo sin esto).
  defp trozo(conn, bytes) do
    total = byte_size(bytes)

    with [rango] <- get_req_header(conn, "range"),
         [_, de, a] <- Regex.run(~r/\Abytes=(\d*)-(\d*)\z/, rango),
         {desde, hasta} when desde <= hasta and desde < total <- limites(de, a, total) do
      conn
      |> put_resp_header("content-range", "bytes #{desde}-#{hasta}/#{total}")
      |> send_resp(206, binary_part(bytes, desde, hasta - desde + 1))
    else
      _ -> send_resp(conn, 200, bytes)
    end
  end

  defp limites("", "", _total), do: nil
  defp limites("", ultimos, total), do: {max(total - String.to_integer(ultimos), 0), total - 1}
  defp limites(de, "", total), do: {String.to_integer(de), total - 1}
  defp limites(de, a, total), do: {String.to_integer(de), min(String.to_integer(a), total - 1)}

  defp quien(conn) do
    case get_req_header(conn, "fly-client-ip") do
      [ip | _] -> ip
      _ -> conn.remote_ip |> :inet.ntoa() |> to_string()
    end
  end
end
