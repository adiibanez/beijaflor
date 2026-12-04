defmodule BeijaflorWeb.Presencia do
  @moduledoc """
  Los colibrís de la página: quién está mirando ahora mismo, y por dónde vuela cada uno.

  Cada persona conectada a la portada es un colibrí con un color. No se sabe quién es nadie:
  el nombre es un número al azar que dura lo que dura la visita, y lo único que viaja es la
  posición del ratón, dicha como «tal sitio dentro de tal parte de la página». No se guarda nada.
  """
  use Phoenix.Presence, otp_app: :beijaflor, pubsub_server: Beijaflor.PubSub

  @tema "colibries"
  @colores 8

  @doc """
  Entra quien llama (un LiveView ya conectado): se apunta, se suscribe y recibe un color
  que no lleve nadie, mientras queden. Devuelve `{id, color}`.
  """
  def entrar do
    id = 6 |> :crypto.strong_rand_bytes() |> Base.url_encode64(padding: false)
    color = color_libre()
    Phoenix.PubSub.subscribe(Beijaflor.PubSub, @tema)
    {:ok, _} = track(self(), @tema, id, %{color: color})
    {id, color}
  end

  @doc "Los colibrís que hay ahora: `%{id => color}`."
  def presentes do
    for {id, %{metas: [meta | _]}} <- list(@tema), into: %{}, do: {id, meta.color}
  end

  @doc "Cuenta a los demás (no a quien llama) dónde vuela ese colibrí."
  def contar(id, sitio) do
    color = Map.get(presentes(), id, 0)
    colibri = Map.merge(sitio, %{id: id, c: color})
    Phoenix.PubSub.broadcast_from(Beijaflor.PubSub, self(), @tema, {:vuelo, colibri})
  end

  @doc """
  Lo que manda el navegador, comprobado: fracciones entre 0 y 1 y, si viene, el nombre de una
  parte de la página. Cualquier otra cosa se descarta.
  """
  def sitio(%{"px" => px, "py" => py} = crudo) when is_number(px) and is_number(py) do
    sitio = %{px: entre(px), py: entre(py), rtl: crudo["rtl"] == true}

    case crudo do
      %{"a" => a, "fx" => fx, "fy" => fy} when is_binary(a) and is_number(fx) and is_number(fy) ->
        if a =~ ~r/\A[a-z][a-z0-9-]{0,39}\z/,
          do: {:ok, Map.merge(sitio, %{a: a, fx: entre(fx), fy: entre(fy)})},
          else: {:ok, sitio}

      _ ->
        {:ok, sitio}
    end
  end

  def sitio(_), do: :error

  defp entre(n), do: n |> max(0) |> min(1) |> Kernel.*(1.0) |> Float.round(4)

  defp color_libre do
    usados = Map.values(presentes())
    Enum.find(0..(@colores - 1), &(&1 not in usados)) || rem(length(usados), @colores)
  end
end
