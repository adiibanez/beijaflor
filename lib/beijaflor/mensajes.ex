defmodule Beijaflor.Mensajes do
  @moduledoc """
  Lo que la gente deja en la página sin necesidad de teléfono ni de cuenta: un mensaje escrito
  de voz o de vídeo para Beija Flor, o el nombre de un idioma que le falta a la página.

  Todo se guarda en la misma base de datos SQLite, el audio incluido. Es deliberadamente
  sencillo: sin usuarios, sin colas. Para que no lo llenen de basura hay tres frenos: tamaños
  máximos, un tope de mensajes guardados y un límite de envíos por dirección cada diez minutos.
  """
  import Ecto.Query
  alias Beijaflor.Mensajes.Mensaje
  alias Beijaflor.Repo

  @max_texto 2_000
  @max_idioma 120
  @max_contacto 200
  @max_transcripcion 20_000
  # Diez minutos de voz (24 kbps) o de vídeo pequeño (unos 130 kbps), con holgura.
  @max_audio 2_500_000
  @max_video 14_000_000
  # Todo lo grabado junto no pasa de aquí: el disco del servidor es pequeño.
  @max_grabado 600_000_000
  @max_guardados 5_000
  @audios ~w(audio/webm audio/ogg audio/mp4 audio/mpeg audio/wav audio/x-wav audio/aac video/webm video/mp4)
  @freno :mensajes_freno
  @ventana_ms 600_000
  @por_ventana 6

  def max_audio, do: @max_audio
  def max_video, do: @max_video

  @doc "Crea la tabla del freno. Se llama una vez, al arrancar la aplicación."
  def preparar do
    if :ets.whereis(@freno) == :undefined,
      do: :ets.new(@freno, [:named_table, :public, :set])

    :ok
  end

  @doc """
  ¿Puede esta dirección dejar otro mensaje ahora? Cuenta los envíos de los últimos diez minutos.
  """
  def deja_pasar?(quien, ahora \\ System.system_time(:millisecond)) do
    preparar()

    recientes =
      case :ets.lookup(@freno, quien) do
        [{_, veces}] -> Enum.filter(veces, &(ahora - &1 < @ventana_ms))
        [] -> []
      end

    if length(recientes) < @por_ventana do
      :ets.insert(@freno, {quien, [ahora | recientes]})
      true
    else
      false
    end
  end

  @doc """
  Guarda un mensaje o una sugerencia de idioma. `datos` lleva `tipo` ("mensaje" o "idioma"),
  `texto`, `contacto`, `lang` y, si hay voz, `audio` (los bytes) y `audio_tipo`.
  Devuelve `{:ok, mensaje}` o `{:error, motivo}`.
  """
  def guardar(datos) do
    tipo = datos[:tipo]
    texto = limpio(datos[:texto], if(tipo == "idioma", do: @max_idioma, else: @max_texto))
    audio = if is_binary(datos[:audio]) and datos[:audio] != "", do: datos[:audio]
    audio_tipo = audio && datos[:audio_tipo] |> to_string() |> String.split(";") |> hd()

    cond do
      tipo not in ~w(mensaje idioma) ->
        {:error, :tipo}

      tipo == "idioma" and (is_nil(texto) or audio) ->
        {:error, :vacio}

      is_nil(texto) and is_nil(audio) ->
        {:error, :vacio}

      audio && audio_tipo not in @audios ->
        {:error, :audio_tipo}

      audio && byte_size(audio) > if(video?(audio_tipo), do: @max_video, else: @max_audio) ->
        {:error, :audio_grande}

      audio && grabado() + byte_size(audio) > @max_grabado ->
        {:error, :lleno}

      Repo.aggregate(Mensaje, :count) >= @max_guardados ->
        {:error, :lleno}

      true ->
        Repo.insert(%Mensaje{
          tipo: tipo,
          texto: texto,
          contacto: limpio(datos[:contacto], @max_contacto),
          lang: limpio(datos[:lang], 8),
          audio: audio,
          audio_tipo: audio_tipo,
          transcripcion: audio && limpio(datos[:transcripcion], @max_transcripcion),
          creado: System.system_time(:millisecond)
        })
    end
  end

  @doc "¿Es vídeo lo grabado? El vídeo va en la misma columna que la voz; lo distingue su tipo."
  def video?(tipo), do: is_binary(tipo) and String.starts_with?(tipo, "video/")

  # Cuántos bytes de voz y vídeo hay guardados.
  defp grabado do
    Repo.one(from m in Mensaje, select: sum(fragment("length(?)", m.audio))) || 0
  end

  defp limpio(texto, max) when is_binary(texto) do
    case texto |> String.trim() |> String.slice(0, max) do
      "" -> nil
      t -> t
    end
  end

  defp limpio(_, _), do: nil

  @doc "Los mensajes de un tipo, los más nuevos primero, sin lo grabado (solo si lo hay)."
  def listar(tipo, cuantos \\ 200) do
    Repo.all(
      from m in Mensaje,
        where: m.tipo == ^tipo,
        order_by: [desc: m.creado, desc: m.id],
        limit: ^cuantos,
        select: %{
          id: m.id,
          texto: m.texto,
          contacto: m.contacto,
          lang: m.lang,
          visto: m.visto,
          creado: m.creado,
          audio_tipo: m.audio_tipo,
          transcripcion: m.transcripcion,
          con_audio: not is_nil(m.audio)
        }
    )
    |> Enum.map(&Map.put(&1, :con_video, &1.con_audio and video?(&1.audio_tipo)))
  end

  @doc "Lo grabado en un mensaje, `{tipo, bytes}`, o nil. Lo sirve la trastienda."
  def medio(id) do
    case Repo.get(Mensaje, id) do
      %Mensaje{audio: bytes, audio_tipo: tipo} when is_binary(bytes) -> {tipo, bytes}
      _ -> nil
    end
  end

  @doc "Cuántos hay sin ver, por tipo: `%{\"mensaje\" => 2, \"idioma\" => 5}`."
  def sin_ver do
    Map.new(
      Repo.all(from m in Mensaje, where: not m.visto, group_by: m.tipo, select: {m.tipo, count()})
    )
  end

  @doc "Los idiomas pedidos, juntando mayúsculas y minúsculas, del más pedido al menos."
  def idiomas_pedidos do
    for(%{texto: t} <- listar("idioma", 5_000), do: String.downcase(t))
    |> Enum.frequencies()
    |> Enum.sort_by(fn {nombre, veces} -> {-veces, nombre} end)
  end

  @doc "El audio de un mensaje como `data:` para un reproductor, o nil."
  def audio(id) do
    case Repo.get(Mensaje, id) do
      %Mensaje{audio: audio, audio_tipo: tipo} when is_binary(audio) ->
        "data:#{tipo};base64," <> Base.encode64(audio)

      _ ->
        nil
    end
  end

  def marcar_visto(id, visto \\ true),
    do: Repo.update_all(from(m in Mensaje, where: m.id == ^id), set: [visto: visto])

  def borrar(id), do: Repo.delete_all(from m in Mensaje, where: m.id == ^id)
end
