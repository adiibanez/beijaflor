defmodule BeijaflorWeb.AdminLive do
  @moduledoc """
  La trastienda: lo que la gente ha dejado en la página (mensajes escritos o de voz) y los
  idiomas que pide. Se entra con la misma clave que la página del pulso (`BEIJAFLOR_TOKEN`).
  Sencilla a propósito: una lista, escuchar, marcar como visto y borrar.

  La clave se mete una vez: `BeijaflorWeb.AdminController` la comprueba y deja en la sesión
  (una cookie firmada que dura un año) un sello hecho con la clave. Mientras el sello valga,
  este navegador entra directo. Si se cambia `BEIJAFLOR_TOKEN`, todos los sellos caducan.
  """
  use BeijaflorWeb, :live_view
  alias Beijaflor.{Mensajes, Pulso}

  @impl true
  def mount(params, session, socket) do
    dentro = sello_bueno?(session["admin"])

    socket =
      assign(socket,
        page_title: "Beija Flor — trastienda",
        dentro: dentro,
        fallo: params["fallo"],
        csrf: Plug.CSRFProtection.get_csrf_token(),
        pestana: "mensaje",
        mensajes: [],
        pedidos: [],
        sin_ver: %{},
        sonando: nil
      )

    {:ok, if(dentro, do: cargar(socket), else: socket)}
  end

  @doc "El sello que se guarda en la sesión de quien metió bien la clave; `nil` si no hay clave."
  def sello do
    case Pulso.token() do
      vacia when vacia in [nil, ""] -> nil
      clave -> :crypto.hash(:sha256, "trastienda:" <> clave) |> Base.encode16(case: :lower)
    end
  end

  @doc "¿Es este el sello de la clave de ahora?"
  def sello_bueno?(dado) do
    bueno = sello()
    is_binary(dado) and is_binary(bueno) and Plug.Crypto.secure_compare(dado, bueno)
  end

  @impl true
  def handle_event(_evento, _datos, %{assigns: %{dentro: false}} = socket), do: {:noreply, socket}

  def handle_event("pestana", %{"id" => id}, socket) when id in ~w(mensaje idioma),
    do: {:noreply, socket |> assign(pestana: id, sonando: nil) |> cargar()}

  def handle_event("oir", %{"id" => id}, socket) do
    {:noreply, assign(socket, sonando: String.to_integer(id))}
  end

  def handle_event("visto", %{"id" => id, "visto" => visto}, socket) do
    Mensajes.marcar_visto(String.to_integer(id), visto == "true")
    {:noreply, cargar(socket)}
  end

  def handle_event("borrar", %{"id" => id}, socket) do
    Mensajes.borrar(String.to_integer(id))
    {:noreply, socket |> assign(sonando: nil) |> cargar()}
  end

  def handle_event("recargar", _datos, socket), do: {:noreply, cargar(socket)}

  defp cargar(socket) do
    assign(socket,
      mensajes: Mensajes.listar(socket.assigns.pestana),
      pedidos: Mensajes.idiomas_pedidos(),
      sin_ver: Mensajes.sin_ver()
    )
  end

  defp fecha(ms) do
    ms |> DateTime.from_unix!(:millisecond) |> Calendar.strftime("%d.%m.%Y %H:%M UTC")
  end

  @impl true
  def render(assigns) do
    ~H"""
    <main class="yo admin">
      <h1>Trastienda</h1>

      <form :if={!@dentro} method="post" action="/admin/entrar" class="caja">
        <input type="hidden" name="_csrf_token" value={@csrf} />
        <label for="clave">Clave</label>
        <input id="clave" name="clave" type="password" autocomplete="current-password" />
        <p :if={@fallo == "clave"} role="alert">Esa clave no vale.</p>
        <p :if={@fallo == "espera"} role="alert">Demasiados intentos. Espera diez minutos.</p>
        <p class="gris">Se mete una vez: este navegador se queda dentro.</p>
        <button type="submit" class="idioma">Entrar</button>
      </form>

      <div :if={@dentro} class="admin-dentro">
        <div class="fila">
          <button
            :for={{id, nombre} <- [{"mensaje", "Mensajes"}, {"idioma", "Idiomas que piden"}]}
            type="button"
            class="idioma"
            phx-click="pestana"
            phx-value-id={id}
            aria-pressed={to_string(@pestana == id)}
          >
            {nombre}
            <span :if={(@sin_ver[id] || 0) > 0} class="lenguas-cuenta">{@sin_ver[id]}</span>
          </button>
          <button type="button" class="idioma" phx-click="recargar">Recargar</button>
          <form method="post" action="/admin/salir">
            <input type="hidden" name="_csrf_token" value={@csrf} />
            <button type="submit" class="idioma">Salir</button>
          </form>
        </div>

        <div :if={@pestana == "idioma" and @pedidos != []} class="caja">
          <strong>Los más pedidos</strong>
          <p>
            <span :for={{nombre, veces} <- @pedidos} class="admin-pedido">
              {nombre} <b>×{veces}</b>
            </span>
          </p>
        </div>

        <p :if={@mensajes == []} class="gris">Todavía no hay nada.</p>

        <article :for={m <- @mensajes} id={"m-#{m.id}"} class={["caja", m.visto && "admin-visto"]}>
          <p class="gris">
            {fecha(m.creado)} · página en «{m.lang || "?"}»
            <span :if={m.contacto}>· responder a: <b>{m.contacto}</b></span>
          </p>
          <p :if={m.texto} dir="auto" class="admin-texto">{m.texto}</p>
          <p :if={is_integer(m.letras) and m.letras > Mensajes.vista()} class="gris">
            … sigue. Aquí se ve el principio: el mensaje tiene {m.letras} letras.
            <a href={"/admin/texto/#{m.id}"} target="_blank" rel="noopener">Ver entero</a>
          </p>
          <div :if={m.transcripcion}>
            <p class="gris">
              Lo que dice la grabación (escrito por la máquina, puede tener errores):
            </p>
            <p dir="auto" class="admin-trans">{m.transcripcion}</p>
          </div>
          <audio
            :if={m.con_audio and not m.con_video and @sonando == m.id}
            controls
            autoplay
            src={"/admin/medio/#{m.id}"}
          ></audio>
          <video
            :if={m.con_video and @sonando == m.id}
            controls
            autoplay
            playsinline
            src={"/admin/medio/#{m.id}"}
          ></video>
          <div class="fila">
            <button
              :if={m.con_audio}
              type="button"
              class="idioma"
              phx-click="oir"
              phx-value-id={m.id}
            >
              ▶ {if m.con_video, do: "Ver vídeo", else: "Escuchar"}
            </button>
            <button
              type="button"
              class="idioma"
              phx-click="visto"
              phx-value-id={m.id}
              phx-value-visto={to_string(!m.visto)}
            >
              {if m.visto, do: "Marcar sin ver", else: "Visto"}
            </button>
            <button
              type="button"
              class="idioma"
              phx-click="borrar"
              phx-value-id={m.id}
              data-confirm="¿Borrar para siempre?"
            >
              Borrar
            </button>
          </div>
        </article>
      </div>
    </main>
    """
  end
end
