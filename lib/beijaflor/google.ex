defmodule Beijaflor.Google do
  @moduledoc """
  Entrar con Google (OAuth 2, flujo de código), sin bibliotecas: dos peticiones.

  Solo funciona si están `GOOGLE_CLIENT_ID` y `GOOGLE_CLIENT_SECRET`; si no, el botón no sale.
  De Google solo se pide lo mínimo: el correo y el nombre.
  """

  def id, do: System.get_env("GOOGLE_CLIENT_ID")
  defp secreto, do: System.get_env("GOOGLE_CLIENT_SECRET")
  def configurado?, do: id() not in [nil, ""] and secreto() not in [nil, ""]

  @doc "Adónde mandar a la persona para que Google le pregunte."
  def url(estado, vuelta) do
    "https://accounts.google.com/o/oauth2/v2/auth?" <>
      URI.encode_query(%{
        client_id: id(),
        redirect_uri: vuelta,
        response_type: "code",
        scope: "openid email profile",
        state: estado,
        prompt: "select_account"
      })
  end

  @doc "Cambia el código por los datos de la persona: `{:ok, %{sub:, correo:, nombre:}}`."
  def canjear(codigo, vuelta) do
    cuerpo =
      URI.encode_query(%{
        code: codigo,
        client_id: id(),
        client_secret: secreto(),
        redirect_uri: vuelta,
        grant_type: "authorization_code"
      })

    pedido =
      {~c"https://oauth2.googleapis.com/token", [], ~c"application/x-www-form-urlencoded", cuerpo}

    opciones = [
      ssl: [
        verify: :verify_peer,
        cacerts: :public_key.cacerts_get(),
        depth: 3,
        customize_hostname_check: [match_fun: :public_key.pkix_verify_hostname_match_fun(:https)]
      ],
      timeout: 10_000
    ]

    with {:ok, {{_, 200, _}, _, respuesta}} <-
           :httpc.request(:post, pedido, opciones, body_format: :binary),
         {:ok, %{"id_token" => ficha}} <- Jason.decode(respuesta) do
      leer(ficha)
    else
      _ -> :error
    end
  end

  @doc """
  Lee la ficha de identidad. Viene directa de Google por una conexión segura, así que basta
  con leerla y comprobar que es para nosotros y que el correo está verificado.
  """
  def leer(ficha) do
    with [_, medio, _] <- String.split(ficha, "."),
         {:ok, json} <- Base.url_decode64(medio, padding: false),
         {:ok, %{"aud" => aud, "sub" => sub, "email" => correo} = datos} <- Jason.decode(json),
         true <- aud == id() and datos["email_verified"] in [true, "true"] do
      {:ok, %{sub: sub, correo: correo, nombre: datos["name"]}}
    else
      _ -> :error
    end
  end
end
