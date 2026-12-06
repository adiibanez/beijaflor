defmodule Beijaflor.Cockpits do
  @moduledoc """
  Los cockpits: los temas delicados de la vida de Adrián donde quiere gente de confianza a los
  mandos con él. Él es el capitán; los demás, copilotos.

  Cómo funciona: cualquiera entra con su correo (enlace mágico) o con Google, y dice «me
  gustaría ser copiloto de tal tema». Eso es una solicitud. Adrián la ve en la trastienda y
  decide: crea un cockpit para ese tema, sienta a la persona en uno que ya existe, o dice que no.
  Los cockpits no se enseñan en la página: cada persona solo ve los suyos.

  De momento se guarda en el SQLite de siempre, detrás de este módulo, para poder pasarlo a
  CozoDB (la base de grafos que quiere Adrián) sin tocar el resto.
  """
  import Ecto.Query
  alias Beijaflor.Repo
  alias Beijaflor.Cockpits.{Cockpit, Copiloto, Persona, Solicitud}

  @enlace_dura 15 * 60
  @pendientes :beijaflor_enlaces_pendientes

  @doc "Se llama al arrancar: los enlaces que aún no se pudieron mandar viven solo en memoria."
  def preparar do
    if :ets.whereis(@pendientes) == :undefined,
      do: :ets.new(@pendientes, [:named_table, :public, :set])

    :ok
  end

  # ---------- entrar ----------

  @doc "El correo, limpio, o nil si no lo parece."
  def correo(texto) when is_binary(texto) do
    limpio = texto |> String.trim() |> String.downcase()
    if String.length(limpio) <= 160 and limpio =~ ~r/\A[^\s@]+@[^\s@]+\.[^\s@]{2,}\z/u, do: limpio
  end

  def correo(_), do: nil

  @doc "El enlace mágico para ese correo: una ficha firmada que vale un cuarto de hora."
  def ficha(correo), do: Phoenix.Token.sign(BeijaflorWeb.Endpoint, "enlace magico", correo)

  @doc "Quien llega con una ficha buena entra (y se le crea la cuenta si no la tenía)."
  def entrar_con_ficha(ficha) when is_binary(ficha) do
    case Phoenix.Token.verify(BeijaflorWeb.Endpoint, "enlace magico", ficha,
           max_age: @enlace_dura
         ) do
      {:ok, correo} ->
        :ets.delete(@pendientes, correo)
        {:ok, persona(correo)}

      _ ->
        :error
    end
  end

  def entrar_con_ficha(_), do: :error

  @doc "Quien llega de Google con su correo comprobado."
  def entrar_con_google(%{correo: dado, sub: sub} = datos) do
    case correo(dado) do
      nil -> :error
      limpio -> {:ok, persona(limpio, %{nombre: datos[:nombre], google: sub})}
    end
  end

  defp persona(correo, mas \\ %{}) do
    case Repo.get_by(Persona, correo: correo) do
      nil ->
        Repo.insert!(struct(Persona, Map.merge(mas, %{correo: correo, creado: ahora()})))

      p ->
        nuevo = mas |> Enum.reject(fn {_, v} -> is_nil(v) end) |> Map.new()
        if nuevo == %{}, do: p, else: Repo.update!(Ecto.Changeset.change(p, nuevo))
    end
  end

  def buscar(id) when is_integer(id), do: Repo.get(Persona, id)
  def buscar(_), do: nil

  @doc """
  Mientras no haya servicio de correo, el enlace no se puede mandar: se apunta aquí, en
  memoria, y Adrián lo ve en la trastienda para pasárselo él a la persona.
  """
  def apuntar_pendiente(correo, url) do
    :ets.insert(@pendientes, {correo, url, ahora()})
    :ok
  end

  def pendientes do
    limite = ahora() - @enlace_dura * 1000
    :ets.select_delete(@pendientes, [{{:_, :_, :"$1"}, [{:<, :"$1", limite}], [true]}])
    @pendientes |> :ets.tab2list() |> Enum.sort_by(&elem(&1, 2), :desc)
  end

  # ---------- pedir sitio ----------

  @doc "«Me gustaría ser copiloto de…». Como mucho cinco pendientes por persona."
  def solicitar(%Persona{id: id}, tema, texto) do
    tema = limpio(tema, 80)

    cond do
      is_nil(tema) ->
        {:error, :vacio}

      Repo.aggregate(
        from(s in Solicitud, where: s.persona_id == ^id and s.estado == "pendiente"),
        :count
      ) >= 5 ->
        {:error, :muchas}

      true ->
        {:ok,
         Repo.insert!(%Solicitud{
           persona_id: id,
           tema: tema,
           texto: limpio(texto, 2000),
           creado: ahora()
         })}
    end
  end

  @doc "Lo que ve una persona de lo suyo: los cockpits donde se sienta y lo que ha pedido."
  def de_persona(%Persona{id: id}) do
    %{
      cockpits:
        Repo.all(
          from c in Cockpit,
            join: k in Copiloto,
            on: k.cockpit_id == c.id,
            where: k.persona_id == ^id,
            order_by: c.nombre,
            select: c.nombre
        ),
      solicitudes:
        Repo.all(
          from s in Solicitud,
            where: s.persona_id == ^id,
            order_by: [desc: s.creado],
            select: %{id: s.id, tema: s.tema, estado: s.estado, creado: s.creado}
        )
    }
  end

  # ---------- lo que decide Adrián ----------

  def solicitudes_pendientes do
    Repo.all(
      from s in Solicitud,
        join: p in Persona,
        on: p.id == s.persona_id,
        where: s.estado == "pendiente",
        order_by: [desc: s.creado],
        select: %{
          id: s.id,
          tema: s.tema,
          texto: s.texto,
          creado: s.creado,
          correo: p.correo,
          nombre: p.nombre
        }
    )
  end

  @doc "Los cockpits con sus copilotos."
  def todos do
    copilotos =
      Repo.all(
        from k in Copiloto,
          join: p in Persona,
          on: p.id == k.persona_id,
          order_by: k.desde,
          select: {k.cockpit_id, %{id: k.id, correo: p.correo, nombre: p.nombre}}
      )
      |> Enum.group_by(&elem(&1, 0), &elem(&1, 1))

    Repo.all(from c in Cockpit, order_by: c.nombre)
    |> Enum.map(&%{id: &1.id, nombre: &1.nombre, copilotos: Map.get(copilotos, &1.id, [])})
  end

  def crear(nombre) do
    case limpio(nombre, 80) do
      nil -> {:error, :vacio}
      n -> {:ok, Repo.insert!(%Cockpit{nombre: n, creado: ahora()})}
    end
  end

  @doc "Sí: la persona se sienta en ese cockpit; `:nuevo` crea uno con el tema que pidió."
  def aceptar(solicitud_id, cockpit) do
    with %Solicitud{estado: "pendiente"} = s <- Repo.get(Solicitud, solicitud_id),
         %Cockpit{} = c <- cockpit_para(cockpit, s.tema) do
      Repo.insert!(%Copiloto{cockpit_id: c.id, persona_id: s.persona_id, desde: ahora()},
        on_conflict: :nothing
      )

      Repo.update!(Ecto.Changeset.change(s, estado: "aceptada", cockpit_id: c.id))
      {:ok, c}
    else
      _ -> :error
    end
  end

  defp cockpit_para(:nuevo, tema), do: Repo.insert!(%Cockpit{nombre: tema, creado: ahora()})
  defp cockpit_para(id, _tema) when is_integer(id), do: Repo.get(Cockpit, id)
  defp cockpit_para(_, _), do: nil

  def rechazar(solicitud_id) do
    from(s in Solicitud, where: s.id == ^solicitud_id and s.estado == "pendiente")
    |> Repo.update_all(set: [estado: "rechazada"])

    :ok
  end

  @doc "Un copiloto sale del cockpit (a tomarse su zumo de tomate)."
  def sacar(copiloto_id) do
    Repo.delete_all(from k in Copiloto, where: k.id == ^copiloto_id)
    :ok
  end

  def borrar(cockpit_id) do
    Repo.delete_all(from c in Cockpit, where: c.id == ^cockpit_id)
    :ok
  end

  def cuantas_pendientes,
    do: Repo.aggregate(from(s in Solicitud, where: s.estado == "pendiente"), :count)

  defp limpio(texto, max) when is_binary(texto) do
    case texto |> String.trim() |> String.slice(0, max) do
      "" -> nil
      t -> t
    end
  end

  defp limpio(_, _), do: nil
  defp ahora, do: System.system_time(:millisecond)
end
