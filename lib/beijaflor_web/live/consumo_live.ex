defmodule BeijaflorWeb.ConsumoLive do
  @moduledoc """
  La cuenta a la vista de todos: cuánto se han usado los modelos propios y qué ha costado en
  dinero, electricidad y CO2 (`Beijaflor.Consumo`). Lo que no se sabe se dice que no se sabe.
  Se actualiza sola cuando alguien usa el modelo.
  """
  use BeijaflorWeb, :live_view
  alias Beijaflor.{Consumo, Modelos}

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Consumo.suscribir()
    {:ok, socket |> assign(page_title: "Beija Flor — lo que cuesta") |> cargar()}
  end

  @impl true
  def handle_info(:consumo_cambio, socket), do: {:noreply, cargar(socket)}

  defp cargar(socket) do
    assign(socket,
      total: Consumo.resumen(),
      servidor: Consumo.servidor(),
      modelo: Modelos.nombre(),
      hay_modelo: Modelos.configurado?()
    )
  end

  @doc "Un número con coma decimal, o «sin dato todavía» si no se puede calcular."
  def num(nil, _decimales), do: "sin dato todavía"
  def num(n, 0), do: n |> round() |> to_string()

  def num(n, decimales),
    do: (n * 1.0) |> :erlang.float_to_binary(decimals: decimales) |> String.replace(".", ",")

  defp tiempo(ms) when ms < 60_000, do: "#{num(ms / 1000, 1)} segundos"
  defp tiempo(ms) when ms < 3_600_000, do: "#{num(ms / 60_000, 1)} minutos"
  defp tiempo(ms), do: "#{num(ms / 3_600_000, 1)} horas"

  @impl true
  def render(assigns) do
    ~H"""
    <main class="yo">
      <h1>Lo que cuesta</h1>
      <p>
        Beija Flor quiere pensar con modelos abiertos, en un servidor propio y en Europa.
        Usarlo tiene consecuencias: dinero, electricidad y CO2. Aquí se cuentan, a la vista de todos.
      </p>

      <div class="caja" id="consumo-total">
        <strong>Hasta ahora</strong>
        <p :if={@total.veces == 0} class="gris">Todavía no se ha usado ni una vez.</p>
        <p>Veces que se ha usado: <b>{@total.veces}</b></p>
        <p>
          Palabras que entraron y salieron (tokens):
          <b>{@total.tokens_entrada}</b> y <b>{@total.tokens_salida}</b>
        </p>
        <p>Tiempo que tuvo ocupado el servidor: <b>{tiempo(@total.ms)}</b></p>
        <p>Dinero: <b>{num(@total.eur, 4)}</b> <span :if={@total.eur}>€</span></p>
        <p>Electricidad: <b>{num(@total.kwh, 4)}</b> <span :if={@total.kwh}>kWh</span></p>
        <p>CO2: <b>{num(@total.g_co2, 2)}</b> <span :if={@total.g_co2}>gramos</span></p>
      </div>

      <div class="caja" id="consumo-servidor">
        <strong>El servidor</strong>
        <p :if={!@hay_modelo and !@servidor[:nombre]} class="gris">
          Todavía no hay servidor. Cuando lo haya, aquí saldrán sus datos y las cuentas de arriba.
        </p>
        <p :if={@servidor[:nombre]}>
          {@servidor[:nombre]}<span :if={@servidor[:lugar]}>, en {@servidor[:lugar]}</span>
        </p>
        <p :if={@modelo}>Modelo: <b>{@modelo}</b></p>
        <p>
          Precio al mes, se use o no: <b>{num(@servidor[:eur_mes], 2)}</b>
          <span :if={@servidor[:eur_mes]}>€</span>
        </p>
        <p>
          Lo que gasta trabajando: <b>{num(@servidor[:vatios], 0)}</b>
          <span :if={@servidor[:vatios]}>vatios</span>
        </p>
        <p>Lo que añade el centro de datos (PUE): <b>{num(@servidor[:pue], 2)}</b></p>
        <p>
          CO2 de su electricidad: <b>{num(@servidor[:g_co2_kwh], 0)}</b>
          <span :if={@servidor[:g_co2_kwh]}>gramos por kWh</span>
        </p>
      </div>

      <div class="caja">
        <strong>Cómo se hace la cuenta</strong>
        <p>Todo sale del tiempo que el servidor está ocupado con cada petición.</p>
        <p>Dinero = tiempo × precio del mes ÷ los segundos de un mes de 30 días.</p>
        <p>Electricidad = tiempo × vatios × PUE.</p>
        <p>CO2 = electricidad × gramos de CO2 por kWh.</p>
        <p class="gris">
          Se apunta el modelo, los tokens y el tiempo. Nunca lo que se dijo ni quién lo dijo.
        </p>
      </div>

      <div class="caja" id="consumo-agua">
        <strong>Agua y refrigeración</strong>
        <p>
          El plan es alquilar el servidor en Hetzner (Alemania o Finlandia). Esto es lo que Hetzner
          publica; no lo hemos medido nosotros:
        </p>
        <p>
          Enfría sus servidores solo con aire de fuera, sin refrigeración por agua. El PUE de sus
          centros está entre 1,10 y 1,16, con 1,13 de media. La electricidad de sus centros de
          Alemania y Finlandia viene de fuentes renovables. Y dice ella misma que todavía no es
          del todo neutra para el clima.
        </p>
        <p>
          <a href="https://www.hetzner.com/unternehmen/nachhaltigkeit/" rel="noopener">
            Sostenibilidad en Hetzner
          </a>
          ·
          <a
            href="https://docs.hetzner.com/general/company-and-policy/sustainability-at-hetzner/"
            rel="noopener"
          >
            sus datos
          </a>
        </p>
      </div>

      <div class="caja">
        <strong>Lo que esta cuenta no ve</strong>
        <p>
          Fabricar el servidor. La electricidad que gasta mientras espera sin hacer nada. La red
          entre tu aparato y el servidor. Eso también existe y aquí todavía no se cuenta.
        </p>
      </div>

      <p><a href="/">Volver a Beija Flor</a></p>
    </main>
    """
  end
end
