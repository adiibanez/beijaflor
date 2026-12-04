defmodule BeijaflorWeb.YoLive do
  @moduledoc """
  Página de captura: lee el sensor por Web Bluetooth y sube el pulso.
  Todo el trabajo lo hace el hook `PulsoCaptura` (priv/static/js/pulso-captura.js):
  cola local en IndexedDB y subida por lotes a `/api/pulso` con el token.

  Además manda en directo, por la conexión de esta misma página, el pulso, el movimiento
  del dispositivo y el lugar (`Beijaflor.Vivo`). Primero el hook dice el token (`entrar`);
  desde entonces esta página puede mandar medidas (`vivo`) y recibe todo lo que llega al
  servidor desde cualquier dispositivo (`eco`), para verlo.
  """
  use BeijaflorWeb, :live_view
  alias Beijaflor.{Pulso, Vivo}

  @impl true
  def mount(_params, _session, socket),
    do: {:ok, assign(socket, page_title: "Beija Flor — mi pulso", dentro: false)}

  @impl true
  def handle_event("entrar", %{"token" => dado}, socket) when is_binary(dado) do
    esperado = Pulso.token()

    if esperado not in [nil, ""] and Plug.Crypto.secure_compare(dado, esperado) do
      if not socket.assigns.dentro and connected?(socket), do: Vivo.suscribir_privado()
      {:reply, %{ok: true}, assign(socket, dentro: true)}
    else
      {:reply, %{ok: false}, assign(socket, dentro: false)}
    end
  end

  def handle_event("vivo", %{} = medida, %{assigns: %{dentro: true}} = socket) do
    Vivo.publicar(medida)
    {:noreply, socket}
  end

  def handle_event("estado", %{"estado" => estado}, %{assigns: %{dentro: true}} = socket)
      when is_binary(estado) do
    if estado in ~w(offline connecting reconnecting no_contact buffering streaming),
      do: Vivo.decir_estado(estado)

    {:noreply, socket}
  end

  def handle_event(_evento, _datos, socket), do: {:noreply, socket}

  @impl true
  def handle_info({:vivo, medida}, socket), do: {:noreply, push_event(socket, "eco", medida)}

  @impl true
  def render(assigns) do
    ~H"""
    <main id="yo" class="yo" phx-hook="PulsoCaptura" phx-update="ignore">
      <h1>Mi pulso</h1>
      <p class="gris">
        Esta página lee tu sensor y lo sube a Beija Flor. Déjala abierta mientras lo llevas puesto.
      </p>

      <div class="caja">
        <div class="fila">
          <span class="grande" id="pulso">—</span><span>latidos/min</span>
        </div>
        <p id="sensor" role="status">Sin sensor.</p>
        <p id="estado" class="gris">Estado: sin conexión</p>
        <p class="gris">Batería del sensor: <span id="bateria">—</span></p>
        <div class="fila">
          <button type="button" id="conectar">Conectar sensor</button>
          <button type="button" id="soltar" class="suave" hidden>Soltar sensor</button>
        </div>
      </div>

      <div class="caja">
        <p><strong>Movimiento</strong> <span class="gris">(del móvil o la tableta)</span></p>
        <p id="imu" role="status">Sin activar.</p>
        <div class="barra">
          <div id="imu-barra"></div>
        </div>
        <div class="fila">
          <button type="button" id="imu-activar">Activar movimiento</button>
          <button type="button" id="imu-parar" class="suave" hidden>Parar</button>
        </div>
      </div>

      <div class="caja">
        <p><strong>Lugar</strong> <span class="gris">(solo lo ves tú, con el token)</span></p>
        <p id="lugar" role="status">Sin activar.</p>
        <div class="fila">
          <button type="button" id="lugar-activar">Activar lugar</button>
          <button type="button" id="lugar-parar" class="suave" hidden>Parar</button>
        </div>
      </div>

      <div class="caja">
        <p><strong>En directo</strong></p>
        <p id="directo" class="gris" role="status">Pon el token para mandar en directo.</p>
        <p class="gris">Lo que llega al servidor ahora, desde cualquier dispositivo:</p>
        <p id="eco-pulso">Pulso: —</p>
        <p id="eco-imu">Movimiento: —</p>
        <p id="eco-lugar">Lugar: —</p>
      </div>

      <div class="caja">
        <p><strong><span id="cola">0</span></strong> medidas guardadas aquí, esperando subir.</p>
        <p id="red" class="gris" role="status">—</p>
        <p id="servidor" class="gris">—</p>
      </div>

      <div class="caja">
        <p id="publico" role="status">—</p>
        <div class="fila">
          <button type="button" id="pausa" class="suave">Pausar publicación</button>
        </div>
      </div>

      <div class="caja">
        <label for="token">
          <strong>Token</strong> <span class="gris">(solo la primera vez en este dispositivo)</span>
        </label>
        <div class="fila">
          <input id="token" type="password" autocomplete="off" />
          <button type="button" id="guardar" class="suave">Guardar</button>
        </div>
      </div>
    </main>
    """
  end
end
