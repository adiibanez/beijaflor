defmodule BeijaflorWeb.CockpitLive do
  @moduledoc """
  `/cockpit`: donde alguien entra (correo o Google) y dice de qué tema le gustaría ser
  copiloto de Adrián. Cada persona ve solo lo suyo. Decide Adrián, en la trastienda.
  """
  use BeijaflorWeb, :live_view
  alias Beijaflor.{Cockpits, Google, I18n}

  @impl true
  def mount(params, session, socket) do
    lang = session["lang"] || I18n.defecto()
    persona = Cockpits.buscar(session["persona"])

    {:ok,
     socket
     |> assign(
       page_title: "Beija Flor — cockpit",
       lang: lang,
       t: I18n.textos(lang),
       persona: persona,
       aviso: params["aviso"],
       google: Google.configurado?(),
       csrf: Plug.CSRFProtection.get_csrf_token(),
       fallo: nil
     )
     |> cargar()}
  end

  defp cargar(%{assigns: %{persona: nil}} = socket), do: assign(socket, mio: nil)
  defp cargar(socket), do: assign(socket, mio: Cockpits.de_persona(socket.assigns.persona))

  @impl true
  def handle_event("pedir", _datos, %{assigns: %{persona: nil}} = socket), do: {:noreply, socket}

  def handle_event("pedir", %{"tema" => tema} = datos, socket) do
    case Cockpits.solicitar(socket.assigns.persona, tema, datos["texto"]) do
      {:ok, _} -> {:noreply, socket |> assign(fallo: nil, aviso: "pedido") |> cargar()}
      {:error, motivo} -> {:noreply, assign(socket, fallo: motivo)}
    end
  end

  defp aviso(t, "enviado"), do: t["kEnviado"]
  defp aviso(t, "apuntado"), do: t["kApuntado"]
  defp aviso(t, "caducado"), do: t["kCaducado"]
  defp aviso(t, "correo"), do: t["kCorreoMal"]
  defp aviso(t, "espera"), do: t["kEspera"]
  defp aviso(t, "google"), do: t["kGoogleMal"]
  defp aviso(t, "pedido"), do: t["kPedido"]
  defp aviso(_, _), do: nil

  defp estado(t, "pendiente"), do: t["kPendiente"]
  defp estado(t, "aceptada"), do: t["kAceptada"]
  defp estado(t, _), do: t["kRechazada"]

  @impl true
  def render(assigns) do
    ~H"""
    <main class="yo cockpit" lang={@lang}>
      <p><a href={"/?lang=#{@lang}"}>← Beija Flor</a></p>
      <h1>{@t["kH"]}</h1>
      <p>{@t["kP"]}</p>
      <p :if={aviso(@t, @aviso)} class="caja" role="status">{aviso(@t, @aviso)}</p>

      <div :if={!@persona} class="caja">
        <strong>{@t["kEntrar"]}</strong>
        <form method="post" action="/entrar" class="cockpit-fila">
          <input type="hidden" name="_csrf_token" value={@csrf} />
          <label for="correo">{@t["kCorreo"]}</label>
          <input id="correo" name="correo" type="email" autocomplete="email" required />
          <button type="submit" class="idioma">{@t["kEnlace"]}</button>
        </form>
        <p :if={@google}><a class="idioma" href="/entrar/google">{@t["kGoogle"]}</a></p>
        <p class="gris">{@t["kGuardamos"]}</p>
      </div>

      <div :if={@persona} class="admin-dentro">
        <div class="fila">
          <span>{@persona.nombre || @persona.correo}</span>
          <form method="post" action="/salir">
            <input type="hidden" name="_csrf_token" value={@csrf} />
            <button type="submit" class="idioma">{@t["kSalir"]}</button>
          </form>
        </div>

        <div :if={@mio.cockpits != []} class="caja">
          <strong>{@t["kTuyos"]}</strong>
          <ul>
            <li :for={nombre <- @mio.cockpits} dir="auto">{nombre}</li>
          </ul>
        </div>

        <form phx-submit="pedir" class="caja cockpit-pedir">
          <strong>{@t["kPedirH"]}</strong>
          <label for="tema">{@t["kTema"]}</label>
          <input id="tema" name="tema" type="text" maxlength="80" required dir="auto" />
          <label for="texto">{@t["kPorQue"]}</label>
          <textarea id="texto" name="texto" rows="4" maxlength="2000" dir="auto"></textarea>
          <p :if={@fallo == :muchas} role="alert">{@t["kMuchas"]}</p>
          <button type="submit" class="idioma">{@t["kPedirBoton"]}</button>
        </form>

        <div :if={@mio.solicitudes != []} class="caja">
          <strong>{@t["kPedidas"]}</strong>
          <ul>
            <li :for={s <- @mio.solicitudes}>
              <span dir="auto">{s.tema}</span> · <b>{estado(@t, s.estado)}</b>
            </li>
          </ul>
        </div>
      </div>
    </main>
    """
  end
end
