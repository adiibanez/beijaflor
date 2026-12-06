defmodule Beijaflor.Mensajes do
  @moduledoc """
  Lo que la gente deja en la página sin necesidad de teléfono ni de cuenta: un mensaje escrito
  de voz o de vídeo para Beija Flor, o el nombre de un idioma que le falta a la página.

  Todo se guarda en la misma base de datos SQLite, el audio incluido. Es deliberadamente
  sencillo: sin usuarios, sin colas. Para que no lo llenen de basura hay tres frenos: tamaños
  máximos, un tope de mensajes guardados y un límite de envíos por dirección cada diez minutos.

  Lo que una persona escribe no se recorta nunca. Si el mensaje o el contacto no caben, el
  envío se rechaza entero (`:largo`) y la página lo deja como estaba, con el contador a la
  vista. Antes se cortaba en silencio a las 2.000 letras, y alguien perdió así el final de lo
  que había escrito.
  """
  import Ecto.Query
  alias Beijaflor.Mensajes.Mensaje
  alias Beijaflor.Repo

  # Un millón de letras para el mensaje. Y sitio de sobra para el contacto: es lo que permite
  # responder.
  @max_texto 1_000_000
  @max_idioma 120
  @max_contacto 2_000
  @max_transcripcion 20_000
  # Hasta aquí (en bytes) un escrito entra siempre. Los más largos comparten sitio con lo grabado.
  @texto_corto 20_000
  # La trastienda enseña el principio de cada escrito; el resto se pide aparte (`texto/1`).
  @vista 20_000
  # Diez minutos de voz (24 kbps) o de vídeo pequeño (unos 130 kbps), con holgura.
  @max_audio 2_500_000
  @max_video 14_000_000
  # Lo grabado y los escritos largos, todo junto, no pasa de aquí: el disco del servidor es pequeño.
  @max_grabado 600_000_000
  @max_guardados 5_000
  @audios ~w(audio/webm audio/ogg audio/mp4 audio/mpeg audio/wav audio/x-wav audio/aac video/webm video/mp4)
  @freno :mensajes_freno
  @ventana_ms 600_000
  @por_ventana 6

  def max_audio, do: @max_audio
  def max_video, do: @max_video
  def max_texto, do: @max_texto
  def max_contacto, do: @max_contacto
  def vista, do: @vista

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
  Devuelve `{:ok, mensaje}` o `{:error, motivo}`. Un mensaje o un contacto que no cabe da
  `{:error, :largo}` y no se guarda nada: ni entero ni un trozo.
  """
  def guardar(datos) do
    tipo = datos[:tipo]

    # El nombre de un idioma es corto y se recorta. Un mensaje y su contacto, nunca.
    texto =
      if tipo == "idioma", do: limpio(datos[:texto], @max_idioma), else: entero(datos[:texto])

    contacto = entero(datos[:contacto])
    audio = if is_binary(datos[:audio]) and datos[:audio] != "", do: datos[:audio]
    audio_tipo = audio && datos[:audio_tipo] |> to_string() |> String.split(";") |> hd()

    cond do
      tipo not in ~w(mensaje idioma) ->
        {:error, :tipo}

      tipo == "idioma" and (is_nil(texto) or audio) ->
        {:error, :vacio}

      is_nil(texto) and is_nil(audio) ->
        {:error, :vacio}

      largo?(texto, @max_texto) or largo?(contacto, @max_contacto) ->
        {:error, :largo}

      audio && audio_tipo not in @audios ->
        {:error, :audio_tipo}

      audio && byte_size(audio) > if(video?(audio_tipo), do: @max_video, else: @max_audio) ->
        {:error, :audio_grande}

      # Un escrito corto entra siempre. Lo grabado y los escritos largos comparten el sitio.
      ocupa_sitio?(audio, texto) and ocupado() + pesa(audio) + pesa(texto) > @max_grabado ->
        {:error, :lleno}

      Repo.aggregate(Mensaje, :count) >= @max_guardados ->
        {:error, :lleno}

      true ->
        Repo.insert(%Mensaje{
          tipo: tipo,
          texto: texto,
          contacto: contacto,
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

  # Cuántos bytes hay guardados entre lo grabado y lo escrito.
  defp ocupado do
    Repo.one(
      from m in Mensaje,
        select:
          sum(
            fragment(
              "coalesce(length(?), 0) + coalesce(length(cast(? as blob)), 0)",
              m.audio,
              m.texto
            )
          )
    ) || 0
  end

  defp pesa(dato) when is_binary(dato), do: byte_size(dato)
  defp pesa(_), do: 0

  # ¿Cuenta para el sitio compartido? Lo grabado, siempre; lo escrito, solo si es largo.
  defp ocupa_sitio?(audio, texto), do: is_binary(audio) or pesa(texto) > @texto_corto

  # Sin espacios en los bordes y recortado a `max` letras; lo vacío es nil. Solo para lo que no
  # es la palabra de alguien: el nombre de un idioma, el código de la página, lo que transcribe
  # la máquina (la grabación se guarda entera).
  defp limpio(texto, max) when is_binary(texto) do
    case texto |> String.trim() |> String.slice(0, max) do
      "" -> nil
      t -> t
    end
  end

  defp limpio(_, _), do: nil

  # Sin espacios en los bordes; lo vacío es nil. No recorta nada.
  defp entero(texto) when is_binary(texto) do
    case String.trim(texto) do
      "" -> nil
      t -> t
    end
  end

  defp entero(_), do: nil

  # ¿Tiene más de `max` letras? Mirar antes los bytes evita contarlas casi siempre.
  defp largo?(texto, max) when is_binary(texto),
    do: byte_size(texto) > max and String.length(texto) > max

  defp largo?(_, _), do: false

  @doc """
  Los mensajes de un tipo, los más nuevos primero, sin lo grabado (solo si lo hay). De cada
  escrito viene el principio (`texto`, hasta `vista/0` letras) y cuántas letras tiene entero
  (`letras`): uno muy largo no debe pesar en la lista. El resto se pide con `texto/1`.
  """
  def listar(tipo, cuantos \\ 200) do
    vista = @vista

    Repo.all(
      from m in Mensaje,
        where: m.tipo == ^tipo,
        order_by: [desc: m.creado, desc: m.id],
        limit: ^cuantos,
        select: %{
          id: m.id,
          texto: fragment("substr(?, 1, ?)", m.texto, ^vista),
          letras: fragment("length(?)", m.texto),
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

  @doc "Lo escrito en un mensaje, entero, o nil. La lista solo trae el principio de los muy largos."
  def texto(id), do: Repo.one(from m in Mensaje, where: m.id == ^id, select: m.texto)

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
