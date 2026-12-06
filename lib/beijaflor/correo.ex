defmodule Beijaflor.Correo do
  @moduledoc """
  Mandar correos (el enlace mágico), por SMTP2GO, igual que Sensocto y con sus mismos
  parámetros: la llave en `SMTP2GO_APIKEY` y el remitente en `MAILER_FROM_NAME` y
  `MAILER_FROM_EMAIL`. Sin bibliotecas: una petición a su API.

  Si no hay llave, `configurado?/0` dice que no y los enlaces se apuntan en la trastienda
  (`Beijaflor.Cockpits.apuntar_pendiente/2`).
  """
  require Logger

  @api ~c"https://api.smtp2go.com/v3/email/send"

  defp llave, do: System.get_env("SMTP2GO_APIKEY")
  def configurado?, do: llave() not in [nil, ""]

  @doc "El remitente, como lo quiere SMTP2GO: «Nombre <correo>»."
  def remitente do
    nombre = System.get_env("MAILER_FROM_NAME") || "Beija Flor"
    correo = System.get_env("MAILER_FROM_EMAIL") || "hello@adrianibanez.info"
    "#{nombre} <#{correo}>"
  end

  @doc "Lo que se le manda a SMTP2GO."
  def cuerpo(para, asunto, texto) do
    %{sender: remitente(), to: [para], subject: asunto, text_body: texto}
  end

  @doc "Manda un correo de solo texto. `:ok` o `{:error, motivo}`."
  def enviar(para, asunto, texto) do
    if configurado?() do
      cabeceras = [
        {~c"x-smtp2go-api-key", String.to_charlist(llave())},
        {~c"accept", ~c"application/json"}
      ]

      pedido =
        {@api, cabeceras, ~c"application/json",
         Jason.encode!(Map.put(cuerpo(para, asunto, texto), :api_key, llave()))}

      opciones = [
        ssl: [
          verify: :verify_peer,
          cacerts: :public_key.cacerts_get(),
          depth: 3,
          customize_hostname_check: [
            match_fun: :public_key.pkix_verify_hostname_match_fun(:https)
          ]
        ],
        timeout: 10_000
      ]

      case :httpc.request(:post, pedido, opciones, body_format: :binary) do
        {:ok, {{_, 200, _}, _, respuesta}} ->
          case Jason.decode(respuesta) do
            {:ok, %{"data" => %{"succeeded" => n}}} when n > 0 -> :ok
            _ -> fallo(:rechazado)
          end

        {:ok, {{_, codigo, _}, _, _}} ->
          fallo({:http, codigo})

        {:error, _} ->
          fallo(:sin_conexion)
      end
    else
      {:error, :sin_servicio}
    end
  end

  # Se apunta que falló, sin decir a quién se escribía.
  defp fallo(motivo) do
    Logger.warning("No se pudo mandar un correo: #{inspect(motivo)}")
    {:error, motivo}
  end
end
