defmodule Beijaflor.Modelos do
  @moduledoc """
  Hablar con un modelo abierto en un servidor propio (DeepSeek u otro), en vez de con el de una
  empresa. Sirve cualquier servidor que hable como la API de OpenAI (`/chat/completions`), que es
  lo que ofrecen vLLM, Ollama o llama.cpp: se cambia de modelo o de servidor sin tocar el código.

  Se configura por entorno: `MODELO_URL` (hasta `/v1`), `MODELO_NOMBRE` y, si el servidor la
  pide, `MODELO_CLAVE`. Sin `MODELO_URL` no hay modelo y `preguntar/2` lo dice.

  Aquí no se añade ningún filtro: llega lo que el modelo responde. Por eso, de momento, solo se
  usa desde la trastienda. Cada uso se apunta en `Beijaflor.Consumo`.
  """
  alias Beijaflor.Consumo

  @espera_ms 120_000

  def config, do: Application.get_env(:beijaflor, :modelos, [])

  @doc "¿Hay un servidor de modelos puesto?"
  def configurado?, do: config()[:url] not in [nil, ""]

  @doc "El nombre del modelo que se usa, o nil."
  def nombre, do: config()[:nombre]

  @doc """
  Manda `texto` al modelo. Devuelve `{:ok, respuesta}` o `{:error, motivo}`.
  `motivo`: `:sin_modelo`, `{:estado, 500}`, `:respuesta_rara` o el fallo de la conexión.
  """
  def preguntar(texto, config \\ config()) when is_binary(texto) do
    if config[:url] in [nil, ""] do
      {:error, :sin_modelo}
    else
      url = String.trim_trailing(config[:url], "/") <> "/chat/completions"
      modelo = config[:nombre] || "default"
      cuerpo = Jason.encode!(%{model: modelo, messages: [%{role: "user", content: texto}]})

      cabeceras =
        if config[:clave] in [nil, ""],
          do: [],
          else: [{"authorization", "Bearer " <> config[:clave]}]

      http = config[:http] || (&http/3)
      antes = System.monotonic_time(:millisecond)
      resultado = http.(url, cabeceras, cuerpo)
      ms = System.monotonic_time(:millisecond) - antes

      case resultado do
        {:ok, 200, respuesta} -> leer(respuesta, modelo, ms)
        {:ok, estado, _} when is_integer(estado) -> {:error, {:estado, estado}}
        {:error, motivo} -> {:error, motivo}
        _ -> {:error, :respuesta_rara}
      end
    end
  end

  # Saca lo dicho de la respuesta y apunta el uso. Si no es lo esperado, no se apunta nada.
  defp leer(respuesta, modelo, ms) do
    case Jason.decode(respuesta) do
      {:ok, %{"choices" => [%{"message" => %{"content" => dicho}} | _]} = todo}
      when is_binary(dicho) ->
        uso = todo["usage"] || %{}

        Consumo.apuntar(%{
          modelo: modelo,
          tokens_entrada: uso["prompt_tokens"],
          tokens_salida: uso["completion_tokens"],
          ms: ms
        })

        {:ok, dicho}

      _ ->
        {:error, :respuesta_rara}
    end
  end

  @doc false
  # La petición de verdad, con lo que trae Erlang: sin dependencias nuevas.
  def http(url, cabeceras, cuerpo) do
    cabeceras = for {k, v} <- cabeceras, do: {String.to_charlist(k), String.to_charlist(v)}
    pedido = {String.to_charlist(url), cabeceras, ~c"application/json", cuerpo}

    ssl = [
      verify: :verify_peer,
      cacerts: :public_key.cacerts_get(),
      depth: 10,
      customize_hostname_check: [match_fun: :public_key.pkix_verify_hostname_match_fun(:https)]
    ]

    opciones = [timeout: @espera_ms, connect_timeout: 10_000, ssl: ssl]

    case :httpc.request(:post, pedido, opciones, body_format: :binary) do
      {:ok, {{_, estado, _}, _, respuesta}} -> {:ok, estado, respuesta}
      {:error, motivo} -> {:error, motivo}
    end
  end
end
