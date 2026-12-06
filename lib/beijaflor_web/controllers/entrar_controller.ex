defmodule BeijaflorWeb.EntrarController do
  @moduledoc """
  Entrar en Beija Flor: con un enlace mágico al correo o con Google. Quien entra queda
  recordado en la sesión de ese navegador (la misma cookie firmada de siempre).
  """
  use BeijaflorWeb, :controller
  alias Beijaflor.{Cockpits, Correo, Google, Mensajes}

  @doc "Pide el enlace mágico."
  def pedir(conn, datos) do
    correo = Cockpits.correo(datos["correo"])

    cond do
      not Mensajes.deja_pasar?("entrar:" <> quien(conn)) ->
        redirect(conn, to: "/cockpit?aviso=espera")

      is_nil(correo) ->
        redirect(conn, to: "/cockpit?aviso=correo")

      true ->
        enlace = url(~p"/entrar/#{Cockpits.ficha(correo)}")

        t = Beijaflor.I18n.textos(get_session(conn, :lang) || Beijaflor.I18n.defecto())

        # Si no hay servicio de correo, o falla, el enlace no se pierde: queda en la trastienda.
        case Correo.enviar(correo, t["kCorreoAsunto"], t["kCorreoTexto"] <> "\n\n" <> enlace) do
          :ok ->
            redirect(conn, to: "/cockpit?aviso=enviado")

          {:error, _} ->
            Cockpits.apuntar_pendiente(correo, enlace)
            redirect(conn, to: "/cockpit?aviso=apuntado")
        end
    end
  end

  @doc "Llega con el enlace mágico."
  def llegar(conn, %{"ficha" => ficha}) do
    case Cockpits.entrar_con_ficha(ficha) do
      {:ok, persona} -> dentro(conn, persona)
      :error -> redirect(conn, to: "/cockpit?aviso=caducado")
    end
  end

  def google(conn, _datos) do
    if Google.configurado?() do
      estado = Base.url_encode64(:crypto.strong_rand_bytes(18), padding: false)

      conn
      |> put_session(:google_estado, estado)
      |> redirect(external: Google.url(estado, url(~p"/entrar/google/vuelta")))
    else
      redirect(conn, to: "/cockpit")
    end
  end

  def google_vuelta(conn, datos) do
    esperado = get_session(conn, :google_estado)
    conn = delete_session(conn, :google_estado)

    with true <- is_binary(esperado) and is_binary(datos["state"]),
         true <- Plug.Crypto.secure_compare(esperado, datos["state"]),
         codigo when is_binary(codigo) <- datos["code"],
         {:ok, de_google} <- Google.canjear(codigo, url(~p"/entrar/google/vuelta")),
         {:ok, persona} <- Cockpits.entrar_con_google(de_google) do
      dentro(conn, persona)
    else
      _ -> redirect(conn, to: "/cockpit?aviso=google")
    end
  end

  def salir(conn, _datos), do: conn |> delete_session(:persona) |> redirect(to: "/cockpit")

  defp dentro(conn, persona) do
    lang = get_session(conn, :lang)

    conn
    |> configure_session(renew: true)
    |> put_session(:lang, lang)
    |> put_session(:persona, persona.id)
    |> redirect(to: "/cockpit")
  end

  defp quien(conn) do
    case get_req_header(conn, "fly-client-ip") do
      [ip | _] -> ip
      _ -> conn.remote_ip |> :inet.ntoa() |> to_string()
    end
  end
end
