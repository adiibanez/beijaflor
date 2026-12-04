defmodule BeijaflorWeb.InicioLive do
  @moduledoc """
  La portada. Los paneles de «Quién está detrás» se abren aquí, y el del pulso se actualiza solo.

  Los corazones de la página (el del torito y el de la firma) laten al ritmo del pulso de
  Adrián cuando hay un dato que se pueda ver desde fuera (`Beijaflor.Pulso.pulso_visible/0`:
  con su retraso, y nada en pausa). Si no lo hay, laten tranquilos.
  """
  use BeijaflorWeb, :live_view
  alias Beijaflor.{I18n, Pulso, Temas, Vivo}
  alias BeijaflorWeb.Presencia

  @paneles ~w(chispa pequeno torito bateria dinero hipersexualidad pulso)
  @cada_ms 60_000

  @impl true
  def mount(_params, session, socket) do
    lang = if I18n.valido?(session["lang"]), do: session["lang"], else: I18n.defecto()
    t = I18n.textos(lang)
    tema = if Temas.valido?(session["tema"]), do: session["tema"], else: Temas.defecto()

    # Con la página ya conectada: enterarse de cuando llega pulso nuevo o cambia la pausa, y
    # volver a mirar cada minuto, porque con el retraso lo visible va cambiando aunque no llegue nada.
    if connected?(socket) do
      Pulso.suscribir()
      Vivo.suscribir_publico()
      Process.send_after(self(), :tic, @cada_ms)
    end

    # Cada persona que mira la página es un colibrí con su color, y los demás lo ven volar.
    {colibri, socket} =
      if connected?(socket) do
        {id, color} = Presencia.entrar()
        {id, push_event(socket, "colibri-yo", %{c: color})}
      else
        {nil, socket}
      end

    {:ok,
     assign(socket,
       colibri: colibri,
       lang: lang,
       t: t,
       idiomas: I18n.idiomas(),
       sugeridos: Enum.filter(session["sugeridos"] || [], &(I18n.valido?(&1) and &1 != lang)),
       tema: tema,
       temas: Temas.ofrecidos(),
       portada: Temas.imagen(tema, "portada"),
       panel: nil,
       largo: 1,
       quien: false,
       pulso: nil,
       vivo: nil,
       sensor: Vivo.estado_publico(),
       latido: if(connected?(socket), do: Pulso.pulso_visible()),
       page_title: "Beija Flor — " <> t["h1"]
     )}
  end

  @impl true
  def handle_event("panel", %{"id" => id}, socket) when id in @paneles do
    panel = if socket.assigns.panel == id, do: nil, else: id
    socket = assign(socket, panel: panel)
    {:noreply, if(panel == "pulso", do: abrir_pulso(socket), else: socket)}
  end

  def handle_event("quien", _params, socket) do
    {:noreply, assign(socket, quien: not socket.assigns.quien)}
  end

  def handle_event("largo", %{"largo" => n}, socket) when n in ~w(1 2 3 4) do
    {:noreply, assign(socket, largo: String.to_integer(n))}
  end

  # Dónde tiene el ratón quien mira: se les cuenta a los demás, y nada más. No se guarda.
  def handle_event("vuelo", sitio, socket) do
    ahora = System.monotonic_time(:millisecond)

    with id when is_binary(id) <- socket.assigns.colibri,
         true <- ahora - Process.get(:vuelo, ahora - 1000) >= 80,
         {:ok, sitio} <- Presencia.sitio(sitio) do
      Process.put(:vuelo, ahora)
      Presencia.contar(id, sitio)
    end

    {:noreply, socket}
  end

  @impl true
  def handle_info(:pulso_cambio, socket), do: {:noreply, refrescar(socket)}

  def handle_info({:vuelo, colibri}, socket),
    do: {:noreply, push_event(socket, "colibri", colibri)}

  # Alguien entra o se va. A quien se va se le despide; si entra alguien, se le dice dónde
  # está uno, para que lo vea sin esperar a que se mueva.
  def handle_info(%Phoenix.Socket.Broadcast{event: "presence_diff", payload: cambio}, socket) do
    yo = socket.assigns.colibri
    idos = Map.keys(cambio.leaves) -- [yo | Map.keys(cambio.joins)]
    socket = Enum.reduce(idos, socket, &push_event(&2, "colibri-fuera", %{id: &1}))
    nuevos? = Enum.any?(Map.keys(cambio.joins), &(&1 != yo))
    {:noreply, if(nuevos?, do: push_event(socket, "colibri-nuevo", %{}), else: socket)}
  end

  def handle_info(:tic, socket) do
    Process.send_after(self(), :tic, @cada_ms)
    {:noreply, refrescar(socket)}
  end

  def handle_info({:estado_sensor, estado}, socket),
    do: {:noreply, assign(socket, sensor: estado)}

  # Lo que llega en directo: se guarda lo último de cada cosa. Los corazones cambian de
  # ritmo solo si el pulso se ha movido de verdad, para que no den saltos a cada latido.
  def handle_info({:vivo_publico, nuevo}, socket) do
    antes = socket.assigns.vivo || %{hr: nil, moviendose: nil}

    vivo = %{
      t: nuevo.t,
      hr: nuevo.hr || antes.hr,
      moviendose: if(is_nil(nuevo.moviendose), do: antes.moviendose, else: nuevo.moviendose)
    }

    latido = socket.assigns.latido

    latido =
      if vivo.hr && (is_nil(latido) or abs(vivo.hr - latido) >= 3), do: vivo.hr, else: latido

    {:noreply, assign(socket, vivo: vivo, latido: latido)}
  end

  defp abrir_pulso(socket), do: assign(socket, pulso: Pulso.publico(6))

  # El ritmo de los corazones se pone al día siempre; el panel del pulso, solo si está abierto.
  defp refrescar(socket) do
    # Si lo último en directo es de hace más de dos minutos, ya no es «ahora».
    ahora = System.system_time(:millisecond)
    vivo = socket.assigns.vivo
    vivo = if vivo && ahora - vivo.t < 120_000, do: vivo
    latido = if vivo && vivo.hr, do: socket.assigns.latido, else: Pulso.pulso_visible()
    socket = assign(socket, latido: latido, vivo: vivo, sensor: Vivo.estado_publico(ahora))
    if socket.assigns.panel == "pulso", do: assign(socket, pulso: Pulso.publico(6)), else: socket
  end

  # ---------- un nombre con enlace ----------

  @doc """
  Un texto traducido en el que un nombre propio lleva enlace. El nombre se escribe igual en
  todos los idiomas; si en alguno no apareciera, el texto sale tal cual, sin enlace.
  El enlace se abre en otra pestaña, para no perder el sitio en esta página.
  """
  attr :texto, :string, required: true
  attr :nombre, :string, required: true
  attr :href, :string, required: true

  def con_enlace(assigns) do
    assigns = assign(assigns, :trozos, String.split(assigns.texto, assigns.nombre, parts: 2))

    ~H"""
    <%= case @trozos do %>
      <% [antes, despues] -> %>
        {antes}<a href={@href} target="_blank" rel="noopener noreferrer" lang="en">{@nombre}</a>{despues}
      <% _ -> %>
        {@texto}
    <% end %>
    """
  end

  # ---------- el corazón ----------

  @doc """
  Un corazón dibujado como es, visto de frente, que late como late uno de verdad: primero se
  encogen las aurículas, después los ventrículos (que giran un poco hacia la base) y con
  ellos se hinchan la aorta y la arteria pulmonar.

  `pulso` son los latidos por minuto. Sin él late tranquilo, a unos 65.
  """
  attr :etiqueta, :string, required: true
  attr :pulso, :integer, default: nil
  attr :apagado, :boolean, default: false

  def corazon(assigns) do
    ~H"""
    <svg
      class={if @apagado, do: "corazon cz-apagado", else: "corazon"}
      role="img"
      aria-label={@etiqueta}
      viewBox="0 0 300 330"
      style={duracion_del_latido(@pulso)}
      fill="none"
      stroke="#2A2440"
      stroke-width="2.4"
      stroke-linejoin="round"
      stroke-linecap="round"
    >
      <.corazon_piezas detalle />
    </svg>
    """
  end

  @doc """
  Las piezas del corazón, para meter dentro de un `<svg viewBox="0 0 300 330">`.
  Con `detalle` lleva todo (venas pulmonares, coronarias, brillos); sin él queda lo
  justo para que se reconozca dibujado en pequeño, como en el pecho del torito.
  """
  attr :detalle, :boolean, default: false

  def corazon_piezas(assigns) do
    ~H"""
    <%!-- Lo que queda detrás y no se mueve: venas cavas, arteria pulmonar derecha y venas pulmonares. --%>
    <g>
      <g :if={@detalle}>
        <path d="M46 70 C60 68 100 70 150 78 L150 98 C100 92 62 92 46 94 Z" fill="#8E9BDD" />
        <ellipse cx="46" cy="82" rx="4.5" ry="12" fill="#5E6CC0" />
        <path d="M40 112 C52 112 66 115 80 120 L78 134 C64 129 52 126 40 126 Z" fill="#F09A82" />
        <ellipse cx="40" cy="119" rx="3" ry="7" fill="#C2413A" />
        <path d="M42 136 C54 136 66 139 78 144 L76 158 C64 153 52 150 42 150 Z" fill="#F09A82" />
        <ellipse cx="42" cy="143" rx="3" ry="7" fill="#C2413A" />
        <path
          d="M226 116 C240 112 256 110 270 108 L272 122 C258 124 244 126 230 130 Z"
          fill="#F09A82"
        />
        <ellipse cx="271" cy="115" rx="3" ry="7" fill="#C2413A" />
        <path
          d="M230 134 C244 132 258 130 272 130 L273 144 C259 144 246 146 234 148 Z"
          fill="#F09A82"
        />
        <ellipse cx="272.5" cy="137" rx="3" ry="7" fill="#C2413A" />
        <path d="M74 150 C71 166 70 182 70 196 L96 200 C96 186 98 172 102 158 Z" fill="#8E9BDD" />
        <ellipse cx="83" cy="198" rx="13" ry="4.5" fill="#5E6CC0" transform="rotate(8 83 198)" />
      </g>
      <path d="M76 14 C76 40 78 70 82 104 L106 104 C104 70 102 40 102 14 Z" fill="#8E9BDD" />
      <ellipse :if={@detalle} cx="89" cy="14" rx="13" ry="4.5" fill="#5E6CC0" />
    </g>
    <%!-- La aorta, con sus tres ramas. --%>
    <g class="cz-arterias">
      <path
        d="M124 128 C118 96 124 64 148 48 C152 44 154 34 153 14 L173 14 C173 30 174 36 178 40 C180 39 182 39 184 38 C185 28 185 18 185 8 L198 8 C198 18 198 30 200 40 C202 40 204 41 206 42 C208 32 212 22 216 12 L230 16 C226 26 224 38 224 48 C238 58 244 76 242 100 C242 110 241 120 240 128 L214 128 C217 112 215 94 205 84 C191 70 166 72 157 86 C151 96 150 112 152 128 Z"
        fill="#E86A52"
      />
      <g :if={@detalle}>
        <ellipse cx="163" cy="14" rx="10" ry="3.4" fill="#A8323A" />
        <ellipse cx="191.5" cy="8" rx="6.5" ry="2.8" fill="#A8323A" />
        <ellipse cx="223" cy="14" rx="7.2" ry="3" fill="#A8323A" transform="rotate(16 223 14)" />
        <path d="M132 112 C130 90 136 68 152 58" stroke="#FFFFFF" stroke-width="3" opacity="0.28" />
      </g>
    </g>
    <%!-- La aurícula derecha. --%>
    <g class="cz-auriculas" style="transform-origin: 92px 130px">
      <path
        d="M96 176 C72 172 56 150 56 124 C56 102 70 88 90 86 C104 84 116 90 122 102 C130 118 126 142 114 158 C108 166 102 172 96 176 Z"
        fill="#BF4A38"
      />
      <path
        :if={@detalle}
        d="M66 120 C66 106 74 96 86 94"
        stroke="#FFFFFF"
        stroke-width="3"
        opacity="0.22"
      />
    </g>
    <%!-- Los ventrículos, con las arterias coronarias y una vena encima. --%>
    <g class="cz-ventriculos">
      <path
        d="M88 166 C80 204 96 248 132 278 C156 298 186 314 204 304 C232 288 264 234 264 188 C264 162 252 142 234 134 C216 126 196 120 178 120 C150 120 112 138 88 166 Z"
        fill="#D05A3C"
      />
      <path
        d="M204 304 C232 288 264 234 264 188 C264 170 258 154 248 144 C252 180 240 250 204 304 Z"
        fill="#2A2440"
        stroke="none"
        opacity="0.12"
      />
      <%!-- En pequeño basta el surco de delante, entre los dos ventrículos. --%>
      <path
        :if={!@detalle}
        d="M200 136 C192 160 186 190 188 222 C190 252 196 278 202 296"
        stroke-width="5"
      />
      <g :if={@detalle}>
        <path
          d="M118 178 C130 158 160 154 176 168 C170 176 150 172 138 182 C128 192 124 214 126 236 C116 220 112 196 118 178 Z"
          fill="#FFFFFF"
          stroke="none"
          opacity="0.16"
        />
        <path
          d="M100 222 C106 240 118 258 134 272 M108 214 C112 228 120 242 130 254 M214 286 C226 272 238 254 246 236 M222 270 C230 258 238 244 242 230 M160 296 C172 302 184 306 196 304"
          stroke-width="1"
          opacity="0.55"
        />
        <path d="M206 140 C198 164 193 192 195 222 C197 250 202 272 206 290" stroke-width="4.6" />
        <path
          d="M206 140 C198 164 193 192 195 222 C197 250 202 272 206 290"
          stroke="#6F7CD0"
          stroke-width="2.4"
        />
        <path
          d="M200 136 C192 160 186 190 188 222 C190 252 196 278 202 296 M192 168 C204 176 218 184 232 188 M188 206 C200 216 212 228 222 240 M190 186 C180 190 172 196 166 204 M190 236 C182 240 176 246 172 254 M132 126 C118 138 104 150 94 166 C90 180 92 196 98 212 C108 238 128 262 156 284 M96 190 C110 200 124 212 136 228"
          stroke-width="5"
        />
        <path
          d="M200 136 C192 160 186 190 188 222 C190 252 196 278 202 296 M192 168 C204 176 218 184 232 188 M188 206 C200 216 212 228 222 240 M190 186 C180 190 172 196 166 204 M190 236 C182 240 176 246 172 254 M132 126 C118 138 104 150 94 166 C90 180 92 196 98 212 C108 238 128 262 156 284 M96 190 C110 200 124 212 136 228"
          stroke="#F4B8A6"
          stroke-width="2.6"
        />
      </g>
    </g>
    <%!-- El tronco pulmonar y la arteria pulmonar izquierda, por delante de la aorta. --%>
    <g class="cz-arterias">
      <path
        d="M148 134 C146 112 158 94 176 86 C192 79 210 80 226 84 L268 90 L268 112 L232 108 C216 106 203 111 198 121 C195 127 194 131 194 137 C180 143 162 142 148 134 Z"
        fill="#8E9BDD"
      />
      <g :if={@detalle}>
        <ellipse cx="268" cy="101" rx="4" ry="11" fill="#5E6CC0" />
        <path d="M160 124 C160 110 168 98 182 93" stroke="#FFFFFF" stroke-width="3" opacity="0.3" />
      </g>
    </g>
    <%!-- Las dos orejuelas: la derecha sobre la raíz de la aorta, la izquierda junto al tronco pulmonar. --%>
    <g class="cz-auriculas" style="transform-origin: 124px 112px">
      <path
        d="M97 106 C102 93 119 87 134 93 C147 98 154 109 150 121 C146 118 141 120 140 126 C135 122 130 124 129 130 C124 126 119 128 118 134 C113 130 108 131 106 136 C101 128 97 118 97 106 Z"
        fill="#BF4A38"
      />
    </g>
    <g class="cz-auriculas" style="transform-origin: 222px 130px">
      <path
        d="M196 134 C198 120 212 112 228 114 C242 116 250 126 246 136 C241 134 237 137 235 142 C230 138 225 141 223 146 C218 142 213 144 211 148 C204 146 198 142 196 134 Z"
        fill="#BF4A38"
      />
    </g>
    """
  end

  # Cuánto dura un latido, en segundos, para la animación. Sin pulso (o con uno imposible)
  # manda la hoja de estilos, que lo deja en un latido tranquilo.
  defp duracion_del_latido(pulso) when is_integer(pulso) and pulso >= 20 and pulso <= 250,
    do: "--latido: #{Float.round(60 / pulso, 2)}s"

  defp duracion_del_latido(_), do: nil

  # ---------- la voz ----------

  @doc """
  Una hoja del carrusel con un vídeo de YouTube, puesto directamente. Va por
  `youtube-nocookie.com` y con `loading="lazy"`: cada vídeo se pide al acercarse a su hoja.
  """
  attr :n, :integer, required: true
  attr :video, :string, required: true
  attr :t, :map, required: true

  def colibri_video(assigns) do
    ~H"""
    <figure class="carrusel-hoja">
      <div class="video">
        <iframe
          src={"https://www.youtube-nocookie.com/embed/#{@video}?rel=0&enablejsapi=1&playsinline=1"}
          title={@t["c#{@n}"]}
          loading="lazy"
          allow="encrypted-media; picture-in-picture; fullscreen"
          allowfullscreen
          referrerpolicy="strict-origin-when-cross-origin"
        ></iframe>
      </div>
      <figcaption><strong>{@t["c#{@n}"]}</strong> {@t["c#{@n}t"]}</figcaption>
    </figure>
    """
  end

  @doc """
  Botón de escuchar. Si hay grabación, suena: en español la voz de Beija Flor
  (`priv/static/audio/<clip>.mp3`), y en los demás idiomas la que se haya grabado con
  `voz/elevenlabs.py` (`priv/static/audio/<idioma>/<clip>.mp3`). Si no la hay (un idioma o un
  clip que aún no se ha grabado, o algo que cambia solo, como el pulso), el navegador lee en
  voz alta el texto de `leer`. El sonido lo maneja `priv/static/js/app.js`; por eso va con
  `phx-update="ignore"`.
  """
  attr :clip, :string, default: nil
  attr :etiqueta, :string, default: "Escuchar"
  attr :grande, :boolean, default: false
  attr :lang, :string, default: "es"
  attr :leer, :string, default: nil
  attr :t, :map, default: %{}

  def voz(assigns) do
    assigns = assign(assigns, :grabado, grabado(assigns.lang, assigns.clip))

    ~H"""
    <span
      id={"voz-" <> (@clip || String.replace(@leer || "", "#", "leer-"))}
      phx-update="ignore"
      class="voz-caja"
    >
      <button
        type="button"
        class={["voz", @grande && "voz-grande"]}
        data-voz={@grabado}
        data-leer={!@grabado && @leer}
        data-lang={@lang}
        aria-pressed="false"
      >
        <svg
          aria-hidden="true"
          class="voz-suena"
          width="26"
          height="26"
          viewBox="0 0 24 24"
          fill="none"
          stroke="currentColor"
          stroke-width="2.2"
          stroke-linecap="round"
          stroke-linejoin="round"
        >
          <path d="M4 9.5 v5 h3.5 l5 4 v-13 l-5 4 Z" fill="currentColor" />
          <path class="voz-onda" d="M16 9 a4.5 4.5 0 0 1 0 6" />
          <path class="voz-onda voz-onda2" d="M18.6 6.4 a8.2 8.2 0 0 1 0 11.2" />
        </svg>
        <span class="voz-en-reposo">{if @lang == "es", do: @etiqueta, else: @t["vozOir"]}</span>
        <span class="voz-sonando">{if @lang == "es", do: "Pausa", else: @t["vozPausa"]}</span>
      </button>
    </span>
    """
  end

  # La grabación de ese clip en ese idioma, tal como se pide a /audio/, o nil si no la hay.
  defp grabado(_lang, nil), do: nil

  defp grabado(lang, clip) do
    ruta = if lang == "es", do: clip, else: lang <> "/" <> clip
    if File.exists?(Path.join(carpeta_audio(), ruta <> ".mp3")), do: ruta
  end

  defp carpeta_audio, do: Application.app_dir(:beijaflor, "priv/static/audio")

  @doc """
  En ese idioma suena una voz de ElevenLabs: hay que decirlo al pie de la página.
  `voz/elevenlabs.py` deja la señal `elevenlabs.txt` junto a los clips que graba.
  """
  def voz_prestada?(lang),
    do: lang != "es" and File.exists?(Path.join([carpeta_audio(), lang, "elevenlabs.txt"]))

  @doc "En ese idioma hay clips grabados aquí con un modelo libre (Kokoro), no con ElevenLabs."
  def voz_libre?("es"), do: false

  def voz_libre?(lang) do
    case File.ls(Path.join(carpeta_audio(), lang)) do
      {:ok, clips} -> Enum.any?(clips, &String.ends_with?(&1, ".mp3")) and not voz_prestada?(lang)
      _ -> false
    end
  end

  # El clip de las pestañas de «Quién está detrás»: con una abierta, el suyo; sin ninguna,
  # el que las cuenta todas. El pulso cambia solo y no se puede grabar: lo lee el navegador.
  defp clip_de_pestanas(nil), do: "pestanas"
  defp clip_de_pestanas("pulso"), do: nil
  defp clip_de_pestanas("hipersexualidad"), do: nil
  defp clip_de_pestanas(panel), do: "pestana-" <> panel

  @doc """
  Los estudios de «Hipersexualidad»: publicados de verdad, y secos. Título y revista tal como
  salieron, sin traducir, con su DOI.
  """
  def estudios_hiper do
    [
      {"Hypersexuality and couple relationships in bipolar disorder: A review",
       "Journal of Affective Disorders, 2016; 195: 1–14", "10.1016/j.jad.2016.01.035"},
      {"Hypersexuality in bipolar disorder: an overlooked symptom",
       "The Lancet Psychiatry, 2024; 11(6): 405–406", "10.1016/S2215-0366(24)00093-2"},
      {"Bipolar disorder and sexuality: a preliminary qualitative pilot study",
       "International Journal of Bipolar Disorders, 2023; 11(1): 5",
       "10.1186/s40345-023-00285-9"},
      {"Hypersexuality in neurological disorders: A systematic review",
       "BMJ Mental Health, 2024; 27(1): e300998", "10.1136/bmjment-2024-300998"}
    ]
  end

  # ---------- el panel del pulso ----------

  @doc """
  Escribir a Adrián por WhatsApp, Telegram o Instagram: él le pasa el mensaje a Beija Flor,
  que aún no puede escuchar. Los sitios salen de `Beijaflor.Contacto.canales/1`.
  """
  attr :canales, :list, required: true
  attr :t, :map, required: true

  def escribir(assigns) do
    ~H"""
    <div
      :if={@canales != []}
      id="escribir"
      class="escribir"
      role="tabpanel"
      aria-labelledby="contacto-con"
    >
      <p>{@t["waP"]}</p>
      <div class="escribir-botones">
        <a
          :for={canal <- @canales}
          class={"escribir-" <> canal.id}
          href={canal.enlace}
          target="_blank"
          rel="noopener noreferrer"
        >
          <svg
            viewBox="0 0 32 32"
            width="26"
            height="26"
            aria-hidden="true"
            fill="none"
            stroke="currentColor"
            stroke-width="1.8"
            stroke-linejoin="round"
            stroke-linecap="round"
          >
            <g :if={canal.id == "whatsapp"}>
              <path
                d="M16 3.5 C9.1 3.5 3.5 9 3.5 15.8 c0 2.3 0.7 4.5 1.8 6.4 L3.5 28.5 l6.5 -1.7 c1.8 1 3.9 1.5 6 1.5 c6.9 0 12.5 -5.5 12.5 -12.3 S22.9 3.5 16 3.5 Z"
                fill="#FFFDF6"
              />
              <path
                d="M11.5 9.8 c-0.5 0 -1.2 0.3 -1.5 1.3 c-0.5 1.6 0.2 3.9 2.3 6.1 c2.2 2.3 4.7 3.4 6.4 3 c1.2 -0.3 1.8 -1.2 1.8 -2 l-2.7 -1.4 l-1.2 1.2 c-1.300 -0.5 -2.7 -1.9 -3.3 -3.2 l1.2 -1.2 l-1.3 -3.5 c-0.3 -0.2 -1.1 -0.3 -1.7 -0.3 Z"
                fill="currentColor"
                stroke="none"
              />
            </g>
            <g :if={canal.id == "telegram"}>
              <path d="M28 5 L3.5 14.5 L11 17.5 L13.5 26 L18 20.5 L24 25 Z" fill="#FFFDF6" />
              <path d="M11 17.5 L28 5 L13.500 20.500" />
            </g>
            <g :if={canal.id == "instagram"}>
              <rect x="4.500" y="4.500" width="23" height="23" rx="6.500" fill="#FFFDF6" />
              <circle cx="16" cy="16" r="5.200" />
              <circle cx="22.800" cy="9.200" r="1.300" fill="currentColor" stroke="none" />
            </g>
          </svg>
          {canal.nombre}
        </a>
      </div>
    </div>
    """
  end

  @doc """
  En qué estado está el sensor de pulso, dicho con palabras. Con `todos` enseña además el
  recorrido entero, con el estado de ahora marcado. Sin estado (pulso con retraso) no sale.
  """
  attr :estado, :string, default: nil
  attr :todos, :boolean, default: false
  attr :t, :map, required: true

  def estado_sensor(assigns) do
    ~H"""
    <div :if={@estado} class="sensor-estado" data-estado={@estado}>
      <p class="sensor-ahora" role="status">
        <span class="sensor-luz" aria-hidden="true"></span>
        <span>{@t["sLabel"]}: <strong>{@t["s_" <> @estado]}</strong></span>
      </p>
      <ol :if={@todos} class="sensor-recorrido" aria-label={@t["sTodos"]}>
        <li
          :for={e <- ~w(offline connecting reconnecting no_contact buffering streaming)}
          aria-current={e == @estado && "step"}
        >
          {@t["s_" <> e]}
        </li>
      </ol>
    </div>
    """
  end

  @doc "Los corazones se ven apagados (en gris) cuando se sabe que el pulso no llega en directo."
  def apagado?(estado), do: estado not in [nil, "streaming"]

  attr :pulso, :map, required: true
  attr :vivo, :map, default: nil
  attr :sensor, :string, default: nil
  attr :t, :map, required: true

  def panel_pulso(assigns) do
    ~H"""
    <div
      id="panel-pulso"
      class="vineta"
      style="padding: 26px; display: flex; flex-direction: column; gap: 14px"
    >
      <h3 style="margin: 0; font-family: 'Balsamiq Sans', 'Bricolage Grotesque', 'Trebuchet MS', sans-serif; font-weight: 700; font-size: 26px">
        {@t["qPulsoH"]}
      </h3>
      <.estado_sensor estado={@sensor} todos t={@t} />
      <%!-- En directo. Fuera de la zona que se lee sola: cambia cada segundo. --%>
      <p
        :if={@vivo && !@pulso.pausado && @sensor in [nil, "streaming"]}
        id="pulso-ahora"
        style="margin: 0; display: flex; flex-wrap: wrap; align-items: baseline; gap: 6px 12px; font-size: 19px; color: var(--tinta)"
      >
        <strong>{@t["qAhora"]}:</strong>
        <span
          :if={@vivo.hr}
          style="font-family: 'Balsamiq Sans', 'Trebuchet MS', sans-serif; font-weight: 700; font-size: 30px"
        >
          {@vivo.hr} {@t["qLpm"]}
        </span>
        <span :if={@vivo.moviendose != nil}>
          {if @vivo.moviendose, do: @t["qMoviendo"], else: @t["qQuieto"]}
        </span>
      </p>
      <div aria-live="polite" style="display: flex; flex-direction: column; gap: 14px">
        <%= cond do %>
          <% @pulso.pausado -> %>
            <p style="margin: 0; font-size: 19px; color: var(--tinta); text-wrap: pretty">
              {@t["qPulsoPausa"]}
            </p>
          <% @pulso.puntos == [] -> %>
            <p style="margin: 0; font-size: 19px; color: var(--tinta); text-wrap: pretty">
              {@t["qPulsoNada1"]}
            </p>
            <p style="margin: 0; font-size: 19px; color: var(--tinta); text-wrap: pretty">
              {@t["qPulsoNada2"]}
            </p>
          <% true -> %>
            <% {ultimo_t, ultimo_hr} = List.last(@pulso.puntos) %>
            <% {minimo, maximo} = @pulso.puntos |> Enum.map(&elem(&1, 1)) |> Enum.min_max() %>
            <p style="margin: 0; display: flex; align-items: center; gap: 14px; font-family: 'Balsamiq Sans', 'Bricolage Grotesque', 'Trebuchet MS', sans-serif; font-weight: 800; font-size: 44px; line-height: 1">
              <svg
                aria-hidden="true"
                class="latido"
                style={"--latido: #{Float.round(60 / ultimo_hr, 2)}s"}
                width="44"
                height="44"
                viewBox="0 0 40 40"
                stroke="#2A2440"
                stroke-width="1.6"
                stroke-linejoin="round"
              >
                <path
                  d="M20 34 C8 25 4 19 4 13 C4 8 8 5 12 5 C15 5 18 7 20 10 C22 7 25 5 28 5 C32 5 36 8 36 13 C36 19 32 25 20 34 Z"
                  fill="#C2413A"
                />
              </svg>
              <span>{ultimo_hr} {@t["qLpm"]}</span>
            </p>
            <p style="margin: 0; font-size: 19px; color: var(--tinta); text-wrap: pretty">
              {rellenar(@t["qPulsoUlt"],
                hace: hace(@pulso.ahora - ultimo_t, @t),
                min: minimo,
                max: maximo,
                horas: @pulso.horas
              )}
            </p>
            <svg
              viewBox="0 0 800 220"
              role="img"
              aria-label={rellenar(@t["qPulsoAria"], horas: @pulso.horas)}
              style="width: 100%; height: auto; display: block"
            >
              <path
                d={trazo(@pulso.puntos, @pulso.desde, @pulso.hasta)}
                fill="none"
                stroke="#C2413A"
                stroke-width="3"
                stroke-linecap="round"
                stroke-linejoin="round"
              />
            </svg>
            <p
              :if={@pulso.retraso_min > 0}
              style="margin: 0; font-size: 19px; color: var(--tinta); text-wrap: pretty"
            >
              {rellenar(@t["qPulsoRetraso"], min: @pulso.retraso_min)}
            </p>
        <% end %>
      </div>
    </div>
    """
  end

  # Sustituye %{clave} en un texto traducido.
  defp rellenar(texto, pares) do
    Enum.reduce(pares, texto, fn {k, v}, acc -> String.replace(acc, "%{#{k}}", to_string(v)) end)
  end

  defp hace(ms, t) do
    min = round(ms / 60_000)

    cond do
      min < 90 -> "#{min} min"
      min < 48 * 60 -> "#{round(min / 60)} h"
      true -> "#{round(min / 1440)} #{t["qDias"]}"
    end
  end

  # Línea del pulso. Un hueco de más de 3 minutos corta la línea: ahí no hubo datos.
  @doc false
  def trazo(puntos, desde, hasta) do
    valores = Enum.map(puntos, &elem(&1, 1))
    # Escala ajustada a los datos, con un mínimo de 30 latidos de alto para no exagerar.
    {lo, hi} = Enum.min_max(valores)
    falta = max(0, 30 - (hi - lo))
    minv = lo - 6 - falta / 2
    maxv = hi + 6 + falta / 2
    n = fn f -> :erlang.float_to_binary(f * 1.0, decimals: 1) end

    {d, _} =
      Enum.reduce(puntos, {[], nil}, fn {t, hr}, {acc, antes} ->
        cmd = if antes == nil or t - antes > 180_000, do: "M", else: "L"
        x = 8 + 784 * (t - desde) / (hasta - desde)
        y = 212 - 204 * (hr - minv) / (maxv - minv)
        {[acc, cmd, n.(x), " ", n.(y), " "], t}
      end)

    d |> IO.iodata_to_binary() |> String.trim()
  end
end
