defmodule BeijaflorWeb.WebTest do
  use BeijaflorWeb.ConnCase
  import Phoenix.LiveViewTest, only: [render_component: 2]

  defp con_token(conn, t \\ "secreto-test"),
    do: put_req_header(conn, "authorization", "Bearer " <> t)

  test "la portada sale en español y en otros idiomas", %{conn: conn} do
    html = conn |> get("/") |> html_response(200)
    assert html =~ "Que todos estén bien."
    assert html =~ "Quién está detrás"
    assert html =~ ~s(lang="es")

    html = conn |> get("/?lang=de") |> html_response(200)
    assert html =~ ~s(<html lang="de" dir="ltr" data-tema="moebius">)
    refute html =~ "Que todos estén bien."

    assert conn |> get("/?lang=ar") |> html_response(200) =~ ~s(dir="rtl")
    assert conn |> get("/?lang=ur") |> html_response(200) =~ ~s(dir="rtl")
    assert conn |> get("/?lang=dv") |> html_response(200) =~ ~s(dir="rtl")
    assert conn |> get("/?lang=fa") |> html_response(200) =~ ~s(<html lang="fa" dir="rtl")
    assert conn |> get("/?lang=ckb") |> html_response(200) =~ ~s(<html lang="ckb" dir="rtl")
    assert conn |> get("/?lang=ku") |> html_response(200) =~ "Bila her kes baş be."
    assert conn |> get("/?lang=ro") |> html_response(200) =~ "Să fie toți bine."
    assert conn |> get("/?lang=mk") |> html_response(200) =~ "Сите да бидат добро."
    assert conn |> get("/?lang=ps") |> html_response(200) =~ ~s(<html lang="ps" dir="rtl")
    assert conn |> get("/?lang=prs") |> html_response(200) =~ ~s(<html lang="prs" dir="rtl")
    assert conn |> get("/?lang=tw") |> html_response(200) =~ "Obiara ho nyɛ no yiye."
    assert conn |> get("/?lang=uk") |> html_response(200) =~ "Щоб усім було добре."
    assert conn |> get("/?lang=xx") |> html_response(200) =~ "Que todos estén bien."
  end

  test "el carrusel del colibrí trae el dibujo y cuatro vídeos puestos, sin cookies y sin prisa",
       %{conn: conn} do
    html = conn |> get("/") |> html_response(200)
    assert html =~ ~s(id="colibries")

    for video <- ~w(fDyNekEz56A EZKPL_zJmJs QTceLKXwHLY 1Z_e23_Gn7g) do
      assert html =~ "https://www.youtube-nocookie.com/embed/#{video}?"
    end

    assert length(String.split(html, ~s(loading="lazy"))) == 5
    refute html =~ "www.youtube.com/embed"
    refute html =~ "autoplay"

    for {codigo, _nombre} <- Beijaflor.I18n.idiomas(),
        clave <- ~w(cLabel c1 c1t c2 c2t c3 c3t c4 c4t c5 c5t cAntes cDespues) do
      texto = Beijaflor.I18n.textos(codigo)[clave]
      assert is_binary(texto) and texto != "", "falta #{clave} en #{codigo}"

      if codigo != "es" and clave in ~w(c1t c2t c3t c4t c5t) do
        refute texto == Beijaflor.I18n.textos("es")[clave], "#{clave} sin traducir en #{codigo}"
      end
    end
  end

  test "solo hay un tema a la vista: no sale el selector y uno guardado no cuela", %{
    conn: conn
  } do
    html = conn |> get("/") |> html_response(200)
    assert html =~ ~s(data-tema="moebius")
    refute html =~ ~s(/?tema=)
    refute html =~ ~s(id="tema-elegir")

    conn = get(conn, "/?tema=van-gogh")
    assert html_response(conn, 200) =~ ~s(data-tema="moebius")
    assert conn |> get("/?tema=<script>") |> html_response(200) =~ ~s(data-tema="moebius")

    css = File.read!(Application.app_dir(:beijaflor, "priv/static/css/app.css"))

    for tema <- Beijaflor.Temas.ofrecidos(), tema.id != Beijaflor.Temas.defecto() do
      assert css =~ ~s([data-tema="#{tema.id}"]{--tinta:)
    end
  end

  test "sin imagen del tema sale el dibujo de siempre" do
    assert Beijaflor.Temas.imagen("moebius", "portada") == nil
    assert Beijaflor.Temas.imagen("moebius", "../../secreto") == nil
    assert Beijaflor.Temas.imagen("no-existe", "portada") == nil
  end

  test "WhatsApp, Telegram e Instagram salen en todos los idiomas", %{conn: conn} do
    alias Beijaflor.Contacto
    assert Contacto.canales("Hola", nil, nil) == []
    assert [%{id: "instagram"}] = Contacto.canales("Hola", "sin cifras", "alguien")

    assert [
             %{id: "whatsapp", enlace: "https://wa.me/34600112233?text=Hola%2C+Beija+Flor%3A"},
             %{id: "telegram", enlace: "https://t.me/+34600112233"},
             %{id: "instagram", enlace: "https://www.instagram.com/una.persona_/"}
           ] = Contacto.canales("Hola, Beija Flor:", "+34 600 11 22 33", "@una.persona_")

    for {codigo, _} <- Beijaflor.I18n.idiomas() do
      t = Beijaflor.I18n.textos(codigo)
      canales = Contacto.canales(t["waMsg"], "+34 600 11 22 33", "alguien")
      html = render_component(&BeijaflorWeb.InicioLive.escribir/1, canales: canales, t: t)
      assert html =~ "https://wa.me/34600112233?text="
      assert html =~ "https://t.me/+34600112233"
      assert html =~ "https://www.instagram.com/alguien/"
      assert length(String.split(html, ~s(rel="noopener noreferrer"))) == 4
      if codigo != "es", do: refute(t["waP"] == Beijaflor.I18n.textos("es")["waP"])
    end

    sin = render_component(&BeijaflorWeb.InicioLive.escribir/1, canales: [], t: %{})
    assert String.trim(sin) == ""

    # En la página de verdad salen los tres.
    html = conn |> get("/") |> html_response(200)
    assert html =~ ~s(id="escribir")

    assert html =~ "https://wa.me/" and html =~ "https://t.me/+" and
             html =~ "https://www.instagram.com/"
  end

  test "el idioma del navegador cuenta y el elegido se recuerda", %{conn: conn} do
    assert conn
           |> put_req_header("accept-language", "fr-FR,fr;q=0.9")
           |> get("/")
           |> html_response(200) =~ ~s(<html lang="fr")

    conn = get(conn, "/?lang=it")
    assert conn |> recycle() |> get("/") |> html_response(200) =~ ~s(<html lang="it")
  end

  test "la página de captura existe y no se indexa", %{conn: conn} do
    html = conn |> get("/yo") |> html_response(200)
    assert html =~ ~s(phx-hook="PulsoCaptura")
    assert html =~ ~s(content="noindex")
  end

  test "la voz se ofrece en español y los clips existen", %{conn: conn} do
    html = conn |> get("/?lang=es") |> html_response(200)

    for clip <- ~w(saludo cuidamos como sin-miedo hablemos) do
      assert html =~ ~s(data-voz="#{clip}")
      audio = get(conn, "/audio/#{clip}.mp3")
      assert audio.status == 200
      assert audio |> get_resp_header("content-type") |> hd() =~ "audio/mpeg"
    end

    # En otro idioma suena la grabación de ese idioma si la hay (voz/elevenlabs.py las deja en
    # priv/static/audio/<idioma>/); si no, el navegador lee el texto.
    carpeta = Application.app_dir(:beijaflor, "priv/static/audio/de")
    html = conn |> get("/?lang=de") |> html_response(200)

    for clip <- ~w(cuidamos como sin-miedo hablemos) do
      if File.exists?(Path.join(carpeta, clip <> ".mp3")),
        do: assert(html =~ ~s(data-voz="de/#{clip}")),
        else: refute(html =~ ~s(data-voz="de/#{clip}"))
    end

    refute html =~ ~s(data-voz="saludo")
  end

  test "un clip grabado en otro idioma suena en vez de la voz del aparato, y se dice de quién es" do
    alias BeijaflorWeb.InicioLive
    t = Beijaflor.I18n.textos("de")
    carpeta = Application.app_dir(:beijaflor, "priv/static/audio/de")
    clip = Path.join(carpeta, "prueba-de-test.mp3")
    habia? = File.dir?(carpeta)
    File.mkdir_p!(carpeta)
    File.write!(clip, "x")
    marca = Path.join(carpeta, "elevenlabs.txt")

    on_exit(fn ->
      File.rm(clip)
      File.rm(marca)
      unless habia?, do: File.rmdir(carpeta)
    end)

    boton = &render_component(fn a -> InicioLive.voz(a) end, &1)
    html = boton.(%{clip: "prueba-de-test", lang: "de", t: t, leer: "#como"})
    assert html =~ ~s(data-voz="de/prueba-de-test")
    refute html =~ "data-leer"
    assert html =~ t["vozOir"]

    # Sin la señal de ElevenLabs es una voz libre grabada aquí; con ella, hay que decir de quién es.
    assert InicioLive.voz_libre?("de")
    refute InicioLive.voz_prestada?("de")
    File.write!(marca, "x")
    assert InicioLive.voz_prestada?("de")
    refute InicioLive.voz_libre?("de")

    # Lo que no está grabado lo sigue leyendo el navegador.
    html = boton.(%{clip: "no-grabado", lang: "de", t: t, leer: "#como"})
    assert html =~ ~s(data-leer="#como")
    refute html =~ "data-voz"
    refute InicioLive.voz_prestada?("es")
  end

  describe "los colibrís de las demás personas" do
    alias BeijaflorWeb.{InicioLive, Presencia}

    # Otra persona mirando la página: un proceso que entra y nos reenvía lo que le llega.
    defp otra_persona do
      yo = self()

      pid =
        spawn(fn ->
          send(yo, {:dentro, self(), Presencia.entrar()})

          reenviar = fn seguir ->
            receive do
              :fuera -> :ok
              algo -> send(yo, {:le_llega, self(), algo}) && seguir.(seguir)
            end
          end

          reenviar.(reenviar)
        end)

      assert_receive {:dentro, ^pid, {id, color}}
      {pid, id, color}
    end

    defp avisos(socket), do: socket.private.live_temp[:push_events] || []

    test "cada persona tiene su color, y al irse deja de contar" do
      {a, id_a, color_a} = otra_persona()
      {b, id_b, color_b} = otra_persona()
      assert id_a != id_b
      assert color_a != color_b
      assert Presencia.presentes()[id_a] == color_a
      assert Presencia.presentes()[id_b] == color_b

      # A la que se queda le llega que la otra se ha ido.
      send(a, :fuera)

      assert_receive {:le_llega, ^b, %Phoenix.Socket.Broadcast{payload: %{leaves: idos}}}
                     when is_map_key(idos, id_a),
                     1000

      refute Map.has_key?(Presencia.presentes(), id_a)
      send(b, :fuera)
    end

    test "por dónde vuela uno les llega a los demás, y a uno mismo no" do
      {a, id_a, color_a} = otra_persona()
      {b, _id_b, _color_b} = otra_persona()
      vista = Phoenix.Component.assign(%Phoenix.LiveView.Socket{}, colibri: id_a)

      # Desde el proceso de A no podemos llamar; lo cuenta este, que no está suscrito.
      sitio = %{"a" => "como", "fx" => 0.25, "fy" => 2, "px" => 0.5, "py" => 0.1, "rtl" => false}
      assert {:noreply, _} = InicioLive.handle_event("vuelo", sitio, vista)

      assert_receive {:le_llega, ^b, {:vuelo, colibri}}, 1000

      assert colibri == %{
               id: id_a,
               c: color_a,
               a: "como",
               fx: 0.25,
               fy: 1.0,
               px: 0.5,
               py: 0.1,
               rtl: false
             }

      # Demasiado seguido no se reenvía; y lo que no es una posición, tampoco.
      assert {:noreply, _} = InicioLive.handle_event("vuelo", sitio, vista)
      Process.delete(:vuelo)
      assert {:noreply, _} = InicioLive.handle_event("vuelo", %{"px" => "x", "py" => 1}, vista)
      refute_receive {:le_llega, ^b, {:vuelo, _}}, 150

      # Un nombre de parte raro se quita y queda la posición en la página.
      Process.delete(:vuelo)
      raro = %{sitio | "a" => "<script>"}
      assert {:noreply, _} = InicioLive.handle_event("vuelo", raro, vista)
      assert_receive {:le_llega, ^b, {:vuelo, sin_parte}}, 1000
      refute Map.has_key?(sin_parte, :a)

      Enum.each([a, b], &send(&1, :fuera))
    end

    test "la página pinta al que llega, despide al que se va y saluda al nuevo" do
      vista = Phoenix.Component.assign(%Phoenix.LiveView.Socket{}, colibri: "yo")

      {:noreply, s} =
        InicioLive.handle_info({:vuelo, %{id: "otra", c: 3, px: 0.5, py: 0.5}}, vista)

      assert [["colibri", %{id: "otra", c: 3}]] = avisos(s)

      cambio = fn entran, salen ->
        %Phoenix.Socket.Broadcast{
          topic: "colibries",
          event: "presence_diff",
          payload: %{joins: Map.new(entran, &{&1, %{}}), leaves: Map.new(salen, &{&1, %{}})}
        }
      end

      {:noreply, s} = InicioLive.handle_info(cambio.([], ["otra"]), vista)
      assert [["colibri-fuera", %{id: "otra"}]] = avisos(s)

      {:noreply, s} = InicioLive.handle_info(cambio.(["nueva"], []), vista)
      assert [["colibri-nuevo", %{}]] = avisos(s)

      # Mi propia entrada no me hace saludarme.
      {:noreply, s} = InicioLive.handle_info(cambio.(["yo"], []), vista)
      assert avisos(s) == []
    end

    test "el colibrí de la página se puede pintar de colores y lleva su gancho", %{conn: conn} do
      html = conn |> get("/") |> html_response(200)
      assert html =~ ~s(id="companero")
      assert html =~ ~s(phx-hook="Bandada")
      for parte <- ~w(c-cuerpo c-cabeza c-ala c-pecho c-cola), do: assert(html =~ parte)

      js = File.read!(Application.app_dir(:beijaflor, "priv/static/js/colibries.js"))
      css = File.read!(Application.app_dir(:beijaflor, "priv/static/css/app.css"))
      for parte <- ~w(cuerpo cabeza ala pecho cola), do: assert(css =~ "var(--c-#{parte},")

      for aviso <- ~w(colibri-yo colibri colibri-fuera colibri-nuevo),
          do: assert(js =~ ~s("#{aviso}"))

      assert File.read!(Application.app_dir(:beijaflor, "priv/static/js/app.js")) =~ "Bandada"
    end
  end

  test "subir exige token", %{conn: conn} do
    cuerpo = %{muestras: [%{t: System.system_time(:millisecond) - 7_200_000, hr: 61}]}
    assert conn |> post("/api/pulso", cuerpo) |> json_response(401)
    assert conn |> con_token("otro") |> post("/api/pulso", cuerpo) |> json_response(401)

    assert %{"ok" => true, "nuevas" => 1} =
             conn |> con_token() |> post("/api/pulso", cuerpo) |> json_response(200)

    assert %{"nuevas" => 0} =
             conn |> con_token() |> post("/api/pulso", cuerpo) |> json_response(200)

    assert conn
           |> con_token()
           |> post("/api/pulso", %{muestras: [%{t: 1, hr: 61}]})
           |> json_response(400)

    assert conn |> get("/api/pulso/yo") |> json_response(401)
    assert %{"total" => 1} = conn |> con_token() |> get("/api/pulso/yo") |> json_response(200)
  end

  test "lo público respeta retraso y pausa", %{conn: conn} do
    ahora = System.system_time(:millisecond)
    cuerpo = %{muestras: [%{t: ahora - 7_200_000, hr: 61}, %{t: ahora - 600_000, hr: 99}]}
    conn |> con_token() |> post("/api/pulso", cuerpo) |> json_response(200)

    assert %{"puntos" => [[_, 61]], "retraso_min" => 60, "pausado" => false} =
             conn |> get("/api/pulso") |> json_response(200)

    assert conn |> post("/api/pulso/pausa", %{pausado: true}) |> json_response(401)

    assert %{"pausado" => true} =
             conn
             |> con_token()
             |> post("/api/pulso/pausa", %{pausado: true})
             |> json_response(200)

    assert %{"puntos" => [], "pausado" => true} = conn |> get("/api/pulso") |> json_response(200)
  end

  test "el canal que se nombra en «El mundo pequeño» lleva enlace en todos los idiomas" do
    canal = "https://www.youtube.com/@SoftWhiteUnderbelly"

    for {codigo, _nombre} <- Beijaflor.I18n.idiomas() do
      texto = Beijaflor.I18n.textos(codigo)["qPequeno4"]
      [antes, despues] = String.split(texto, "Soft White Underbelly")

      html =
        render_component(&BeijaflorWeb.InicioLive.con_enlace/1,
          texto: texto,
          nombre: "Soft White Underbelly",
          href: canal
        )

      assert html =~ ~s(<a href="#{canal}" target="_blank" rel="noopener noreferrer" lang="en">),
             "falta el enlace en #{codigo}"

      # El texto de alrededor queda pegado al enlace, sin espacios de más (importa en japonés o chino).
      assert html =~ Plug.HTML.html_escape(antes) <> "<a ",
             "se ha movido el texto de antes en #{codigo}"

      assert html =~ "Soft White Underbelly</a>" <> Plug.HTML.html_escape(despues),
             "se ha movido el texto de después en #{codigo}"
    end

    # Si en un idioma no saliera el nombre, el texto se queda como está.
    suelto =
      render_component(&BeijaflorWeb.InicioLive.con_enlace/1,
        texto: "sin nombre",
        nombre: "Soft White Underbelly",
        href: canal
      )

    assert suelto =~ "sin nombre"
    refute suelto =~ "<a"
  end

  test "los corazones de la portada laten al ritmo del pulso que se puede ver", %{conn: conn} do
    alias BeijaflorWeb.InicioLive

    # La página, antes de conectarse: el torito ya lleva su corazón, que late tranquilo.
    html = conn |> get("/?lang=es") |> html_response(200)
    assert html =~ ~s(class="torito-corazon")
    refute html =~ "--latido"

    # Llega pulso de hace dos horas (ya fuera del retraso), a 100 latidos por minuto: la página
    # se entera por el aviso de siempre y cambia el ritmo.
    vista =
      Phoenix.Component.assign(%Phoenix.LiveView.Socket{},
        panel: nil,
        latido: nil,
        vivo: nil,
        sensor: nil
      )

    ahora = System.system_time(:millisecond)
    cuerpo = %{muestras: [%{t: ahora - 7_200_000, hr: 100}]}
    conn |> con_token() |> post("/api/pulso", cuerpo) |> json_response(200)
    assert {:noreply, %{assigns: %{latido: 100}}} = InicioLive.handle_info(:pulso_cambio, vista)
    assert {:noreply, %{assigns: %{latido: 100}}} = InicioLive.handle_info(:tic, vista)

    # En pausa no se enseña nada: vuelven a latir tranquilos.
    conn |> con_token() |> post("/api/pulso/pausa", %{pausado: true}) |> json_response(200)
    assert {:noreply, %{assigns: %{latido: nil}}} = InicioLive.handle_info(:pulso_cambio, vista)

    # Con ese ritmo, los dos corazones (el del torito y el de la firma) llevan la misma duración.
    pintada =
      %{
        __changed__: nil,
        lang: "es",
        t: Beijaflor.I18n.textos("es"),
        idiomas: Beijaflor.I18n.idiomas(),
        tema: "moebius",
        temas: Beijaflor.Temas.ofrecidos(),
        portada: nil,
        vivo: nil,
        sensor: nil,
        panel: nil,
        largo: 1,
        quien: true,
        pulso: nil,
        latido: 100
      }
      |> InicioLive.render()
      |> Phoenix.LiveViewTest.rendered_to_string()

    assert pintada =~ ~s(class="torito-corazon" style="--latido: 0.6s")
    assert pintada =~ ~r/class="corazon"[^>]*style="--latido: 0\.6s"/s
  end

  test "«Una frase» es una sola frase en todos los idiomas, y lo demás viene después" do
    for {codigo, _nombre} <- Beijaflor.I18n.idiomas() do
      textos = Beijaflor.I18n.textos(codigo)
      # Un solo punto final (o su equivalente en japonés, chino, hindi, urdu o amárico),
      # y al final.
      assert [[_]] = Regex.scan(~r/[.!?。।۔።]/u, textos["q1"]), "#{codigo}: #{textos["q1"]}"
      assert String.match?(textos["q1"], ~r/[.。।۔።]$/u)
      assert String.length(textos["q1b"]) > 40, "falta el resto del párrafo en #{codigo}"
    end

    # El segundo botón de largo lo enseña a continuación; la primera, no.
    base = %{
      __changed__: nil,
      lang: "es",
      t: Beijaflor.I18n.textos("es"),
      idiomas: Beijaflor.I18n.idiomas(),
      tema: "moebius",
      temas: Beijaflor.Temas.ofrecidos(),
      portada: nil,
      vivo: nil,
      sensor: nil,
      panel: nil,
      quien: true,
      pulso: nil,
      latido: nil
    }

    pintar = fn largo ->
      base
      |> Map.put(:largo, largo)
      |> BeijaflorWeb.InicioLive.render()
      |> Phoenix.LiveViewTest.rendered_to_string()
    end

    assert pintar.(1) =~ "Soy Adrián y soy bipolar"
    refute pintar.(1) =~ "Tengo un torito bueno"
    assert pintar.(2) =~ "Tengo un torito bueno"
    assert pintar.(2) =~ "No es mi primer rodeo"
  end

  test "«La batería» está en todos los idiomas y se abre con su botón" do
    for {codigo, _nombre} <- Beijaflor.I18n.idiomas() do
      textos = Beijaflor.I18n.textos(codigo)

      for clave <- ~w(qBBateria qBateriaH qBateria1 qBateria2 qBateria3 qBateria4) do
        assert String.length(textos[clave] || "") > 1, "falta #{clave} en #{codigo}"
      end
    end

    refute Beijaflor.I18n.textos("en")["qBateria1"] == Beijaflor.I18n.textos("es")["qBateria1"]

    base = %{
      __changed__: nil,
      lang: "es",
      t: Beijaflor.I18n.textos("es"),
      idiomas: Beijaflor.I18n.idiomas(),
      tema: "moebius",
      temas: Beijaflor.Temas.ofrecidos(),
      portada: nil,
      vivo: nil,
      sensor: nil,
      largo: 1,
      quien: true,
      pulso: nil,
      latido: nil
    }

    pintar = fn panel ->
      base
      |> Map.put(:panel, panel)
      |> BeijaflorWeb.InicioLive.render()
      |> Phoenix.LiveViewTest.rendered_to_string()
    end

    # El botón está siempre; el texto, solo con el panel abierto.
    assert pintar.(nil) =~ ~s(phx-value-id="bateria")
    refute pintar.(nil) =~ ~s(id="panel-bateria")
    assert pintar.("bateria") =~ ~s(id="panel-bateria")
    assert pintar.("bateria") =~ "Tengo una batería social"

    # Y el botón lo abre de verdad.
    vista =
      Phoenix.Component.assign(%Phoenix.LiveView.Socket{},
        panel: nil,
        latido: nil,
        vivo: nil,
        sensor: nil
      )

    assert {:noreply, abierta} =
             BeijaflorWeb.InicioLive.handle_event("panel", %{"id" => "bateria"}, vista)

    assert abierta.assigns.panel == "bateria"
  end

  test "«Hipersexualidad» se abre con su enlace, estudios de verdad y el aviso del precio" do
    claves = ~w(qHiper1 qHiperLink qHiperQ qHiperCiencia qHiperPuerta qHiperPrecio qHiperCoopera)

    for {codigo, _nombre} <- Beijaflor.I18n.idiomas() do
      textos = Beijaflor.I18n.textos(codigo)
      assert String.length(textos["qBHiper"] || "") > 1, "falta qBHiper en #{codigo}"
      # O está entera en ese idioma, o no está (y entonces la pestaña solo se asoma).
      escritas = Enum.count(claves, &Beijaflor.I18n.escrito?(codigo, &1))
      assert escritas in [0, length(claves)], "a medias en #{codigo}"
    end

    pintar = fn lang, panel ->
      %{
        __changed__: nil,
        lang: lang,
        t: Beijaflor.I18n.textos(lang),
        idiomas: Beijaflor.I18n.idiomas(),
        tema: "moebius",
        temas: Beijaflor.Temas.ofrecidos(),
        portada: nil,
        vivo: nil,
        sensor: nil,
        largo: 1,
        quien: true,
        pulso: nil,
        latido: nil,
        panel: panel
      }
      |> BeijaflorWeb.InicioLive.render()
      |> Phoenix.LiveViewTest.rendered_to_string()
    end

    cerrada = pintar.("es", nil)
    assert cerrada =~ ~s(phx-value-id="hipersexualidad")
    refute cerrada =~ ~s(id="panel-hipersexualidad")

    abierta = pintar.("es", "hipersexualidad")
    assert abierta =~ ~s(id="panel-hipersexualidad")

    assert abierta =~
             "https://letmegooglethat.com/?q=bipolaridad+hipersexualidad+altruista+misterioso"

    assert abierta =~ "demasiado dinero"
    assert abierta =~ "Si veo una razón para cooperar, se coopera."
    # No se nombra a nadie, y no se pide ni se cobra nada todavía.
    refute abierta =~ "Musk"
    refute abierta =~ ~s(type="password")

    estudios = BeijaflorWeb.InicioLive.estudios_hiper()
    assert length(estudios) >= 3

    for {titulo, _revista, doi} <- estudios do
      assert abierta =~ "https://doi.org/" <> doi
      assert abierta =~ titulo
      assert String.starts_with?(doi, "10.")
    end

    # En un idioma que aún no la tiene escrita, solo se asoma y no se abre.
    asomada = pintar.("dv", "hipersexualidad")
    assert asomada =~ ~s(aria-disabled="true")
    refute asomada =~ ~s(id="panel-hipersexualidad")

    vista =
      Phoenix.Component.assign(%Phoenix.LiveView.Socket{},
        panel: nil,
        latido: nil,
        vivo: nil,
        sensor: nil
      )

    assert {:noreply, s} =
             BeijaflorWeb.InicioLive.handle_event("panel", %{"id" => "hipersexualidad"}, vista)

    assert s.assigns.panel == "hipersexualidad"
  end

  test "el corazón tiene nombre para quien no lo ve y late al ritmo que se le dé" do
    tranquilo = render_component(&BeijaflorWeb.InicioLive.corazon/1, etiqueta: "Un corazón")
    assert tranquilo =~ ~s(role="img")
    assert tranquilo =~ ~s(aria-label="Un corazón")
    refute tranquilo =~ "--latido", "sin pulso manda la hoja de estilos"

    for clase <- ~w(cz-auriculas cz-ventriculos cz-arterias) do
      assert tranquilo =~ clase
    end

    # 120 latidos por minuto: medio segundo cada uno.
    assert render_component(&BeijaflorWeb.InicioLive.corazon/1, etiqueta: "x", pulso: 120) =~
             "--latido: 0.5s"

    # Un pulso imposible no rompe nada: late tranquilo.
    refute render_component(&BeijaflorWeb.InicioLive.corazon/1, etiqueta: "x", pulso: 0) =~
             "--latido"

    for {codigo, _nombre} <- Beijaflor.I18n.idiomas() do
      assert Beijaflor.I18n.textos(codigo)["qCorazon"] not in [nil, ""]
    end
  end

  test "los resúmenes por minuto y por día son solo para quien tiene el token", %{conn: conn} do
    ahora = System.system_time(:millisecond)

    muestras =
      for i <- 0..29 do
        %{
          t: ahora - 600_000 + i * 1000,
          hr: 60 + rem(i, 3),
          rr: [if(rem(i, 2) == 0, do: 1000, else: 1030)]
        }
      end

    conn |> con_token() |> post("/api/pulso", %{muestras: muestras}) |> json_response(200)

    assert conn |> get("/api/pulso/yo/minutos") |> json_response(401)
    assert conn |> get("/api/pulso/yo/dias") |> json_response(401)

    # Sin retraso: lo de hace diez minutos ya está, aunque en público aún no se vea.
    assert %{"puntos" => puntos} =
             conn |> con_token() |> get("/api/pulso/yo/minutos?horas=2") |> json_response(200)

    assert [[minuto, pulso, _vfc] | _] = puntos
    assert rem(minuto, 60_000) == 0
    assert pulso in 60..62
    assert %{"puntos" => []} = conn |> get("/api/pulso") |> json_response(200)

    assert %{"dias" => dias} =
             conn
             |> con_token()
             |> get("/api/pulso/yo/dias?dias=2&desfase_min=60")
             |> json_response(200)

    assert Enum.sum(Enum.map(dias, & &1["minutos"])) == length(puntos)

    assert %{"dia" => <<_::binary-size(10)>>, "media" => _, "min" => 60, "max" => 62} =
             List.last(dias)

    assert %{"total" => 30} = conn |> con_token() |> get("/api/pulso/yo") |> json_response(200)
  end

  test "el cuarto valor, la libertad de elegir, está en todos los idiomas", %{conn: conn} do
    textos = "priv/i18n/textos.json" |> File.read!() |> Jason.decode!()
    assert map_size(textos) == 30

    for {idioma, t} <- textos, clave <- ~w(v1 v2 v3 v4 v1p v2p v3p v4p) do
      assert is_binary(t[clave]) and t[clave] != "", "falta #{clave} en #{idioma}"
    end

    html = conn |> get("/?lang=es") |> html_response(200)
    assert html =~ "Cuatro cosas que cuidar"
    assert html =~ "Libertad de elegir"
    assert html =~ "la falta de libertad para elegir"
  end

  describe "en directo" do
    alias Beijaflor.Vivo
    alias BeijaflorWeb.{InicioLive, YoLive}

    setup do
      antes = Application.get_env(:beijaflor, :pulso)
      on_exit(fn -> Application.put_env(:beijaflor, :pulso, antes) end)
      Application.put_env(:beijaflor, :pulso, Keyword.put(antes, :retraso_min, 0))
      Vivo.suscribir_privado()
      Vivo.suscribir_publico()
      :ok
    end

    @medida %{
      "t" => 0,
      "hr" => 72,
      "imu" => %{"a" => [0.1, 9.8, 0.2], "o" => [10, 20, 30], "mov" => 1.4},
      "lugar" => %{"lat" => 41.38, "lon" => 2.17, "prec" => 12},
      "guardar" => true
    }

    test "en privado llega todo; en público, el pulso y si hay movimiento, nunca el lugar" do
      Vivo.publicar(@medida)

      assert_receive {:vivo,
                      %{hr: 72, imu: %{mov: 1.4, a: [0.1, 9.8, 0.2]}, lugar: %{lat: 41.38}}}

      assert_receive {:vivo_publico, publico}
      assert %{hr: 72, moviendose: true} = publico
      refute Map.has_key?(publico, :lugar)
      refute inspect(publico) =~ "41.38"

      assert [%{"lat" => 41.38, "lon" => 2.17}] = Vivo.recientes("lugar")
      assert [%{"mov" => 1.4}] = Vivo.recientes("imu")
    end

    test "en pausa o con retraso no sale nada en público, y lo raro se descarta" do
      Beijaflor.Pulso.pausar(true)
      Vivo.publicar(@medida)
      assert_receive {:vivo, _}
      refute_receive {:vivo_publico, _}, 50
      Beijaflor.Pulso.pausar(false)

      Application.put_env(:beijaflor, :pulso, retraso_min: 60, token: "secreto-test")
      Vivo.publicar(@medida)
      assert_receive {:vivo, _}
      refute_receive {:vivo_publico, _}, 50

      Vivo.publicar(%{"hr" => 999, "lugar" => %{"lat" => 500, "lon" => 2}, "imu" => "x"})
      refute_receive {:vivo, _}, 50

      # Sin «guardar» se reparte pero no se guarda.
      guardadas = length(Vivo.recientes("lugar"))
      Vivo.publicar(Map.delete(@medida, "guardar"))
      assert_receive {:vivo, _}
      assert length(Vivo.recientes("lugar")) == guardadas
    end

    test "la página de captura solo manda en directo después de dar el token bueno" do
      pagina = Phoenix.Component.assign(%Phoenix.LiveView.Socket{}, dentro: false)

      assert {:noreply, _} = YoLive.handle_event("vivo", @medida, pagina)
      refute_receive {:vivo, _}, 50

      assert {:reply, %{ok: false}, _} =
               YoLive.handle_event("entrar", %{"token" => "malo"}, pagina)

      assert {:reply, %{ok: true}, dentro} =
               YoLive.handle_event("entrar", %{"token" => "secreto-test"}, pagina)

      assert {:noreply, _} = YoLive.handle_event("vivo", @medida, dentro)
      assert_receive {:vivo, %{hr: 72}}
    end

    test "el estado del sensor se dice a las claras y los corazones se apagan sin directo" do
      ahora = System.system_time(:millisecond)
      assert Vivo.estado_publico(ahora) == "offline"

      Vivo.decir_estado("connecting", ahora)
      assert_receive {:estado_sensor, "connecting"}
      Vivo.decir_estado("connecting", ahora + 10_000)
      refute_receive {:estado_sensor, _}, 50
      Vivo.decir_estado("streaming", ahora + 20_000)
      assert_receive {:estado_sensor, "streaming"}

      # Si la página de captura deja de dar señales, se dice; en pausa, también.
      assert Vivo.estado_publico(ahora + 40_000) == "streaming"
      assert Vivo.estado_publico(ahora + 120_000) == "lost"
      Beijaflor.Pulso.pausar(true)
      assert Vivo.estado_publico(ahora + 21_000) == "paused"
      Beijaflor.Pulso.pausar(false)

      # Con retraso no se dice qué pasa ahora mismo.
      Application.put_env(:beijaflor, :pulso, retraso_min: 60, token: "secreto-test")
      assert Vivo.estado_publico(ahora + 21_000) == nil
      Application.put_env(:beijaflor, :pulso, retraso_min: 0, token: "secreto-test")

      # La página de captura solo puede decirlo con el token, y solo estados que existen.
      pagina = Phoenix.Component.assign(%Phoenix.LiveView.Socket{}, dentro: true)
      YoLive.handle_event("estado", %{"estado" => "buffering"}, pagina)
      assert_receive {:estado_sensor, "buffering"}
      YoLive.handle_event("estado", %{"estado" => "paused"}, pagina)
      YoLive.handle_event("estado", %{"estado" => "inventado"}, pagina)
      fuera = Phoenix.Component.assign(%Phoenix.LiveView.Socket{}, dentro: false)
      YoLive.handle_event("estado", %{"estado" => "streaming"}, fuera)
      refute_receive {:estado_sensor, _}, 50

      # En la portada: gris y con su letrero salvo en directo; sin estado, como siempre.
      assert InicioLive.apagado?("offline") and InicioLive.apagado?("buffering")
      refute InicioLive.apagado?("streaming") or InicioLive.apagado?(nil)

      gris = render_component(&InicioLive.corazon/1, etiqueta: "c", apagado: true)
      assert gris =~ "cz-apagado"
      assert gris =~ "cz-ventriculos"

      for {codigo, _} <- Beijaflor.I18n.idiomas(), estado <- Vivo.estados() do
        t = Beijaflor.I18n.textos(codigo)
        html = render_component(&InicioLive.estado_sensor/1, estado: estado, todos: true, t: t)

        assert html =~
                 t["s_" <> estado] |> Phoenix.HTML.html_escape() |> Phoenix.HTML.safe_to_string()

        assert html =~ ~s(data-estado="#{estado}")

        if codigo != "es",
          do: refute(t["s_no_contact"] == Beijaflor.I18n.textos("es")["s_no_contact"])
      end

      assert render_component(&InicioLive.estado_sensor/1, estado: nil, t: %{}) |> String.trim() ==
               ""
    end

    test "la portada enseña el pulso de ahora y los corazones lo siguen sin dar saltos" do
      portada =
        Phoenix.Component.assign(%Phoenix.LiveView.Socket{},
          panel: nil,
          latido: nil,
          vivo: nil,
          sensor: nil
        )

      ahora = System.system_time(:millisecond)

      llega = fn s, hr, mov ->
        InicioLive.handle_info({:vivo_publico, %{t: ahora, hr: hr, moviendose: mov}}, s)
      end

      assert {:noreply, s} = llega.(portada, 72, nil)
      assert %{latido: 72, vivo: %{hr: 72, moviendose: nil}} = s.assigns
      assert {:noreply, s} = llega.(s, 73, nil)
      assert s.assigns.latido == 72
      assert {:noreply, s} = llega.(s, nil, true)
      assert %{vivo: %{hr: 73, moviendose: true}} = s.assigns
      assert {:noreply, s} = llega.(s, 80, nil)
      assert s.assigns.latido == 80

      html =
        render_component(&InicioLive.panel_pulso/1,
          pulso: Beijaflor.Pulso.publico(6),
          vivo: s.assigns.vivo,
          t: Beijaflor.I18n.textos("es")
        )

      assert html =~ "Ahora:"
      assert html =~ "80 "
      assert html =~ "en movimiento"
    end
  end

  test "las imágenes elegidas del torito y del perro están en sus paneles y en el disco" do
    textos = "priv/i18n/textos.json" |> File.read!() |> Jason.decode!()

    for {idioma, t} <- textos, clave <- ~w(qToritoAlt qPequenoAlt) do
      assert is_binary(t[clave]) and t[clave] != "", "falta #{clave} en #{idioma}"
    end

    plantilla = File.read!("lib/beijaflor_web/live/inicio_live.html.heex")
    assert plantilla =~ ~S(src={"/images/quien/torito-#{n}.jpg"})
    assert plantilla =~ ~S(src={"/images/quien/perro-#{n}.jpg"})

    for nombre <-
          ~w(torito-moebius-fuego torito-van-gogh-fuego perro-moebius-noche perro-van-gogh-farol) ++
            ~w(torito-moebius-4 torito-moebius-6 torito-van-gogh-2 torito-van-gogh-3) ++
            ~w(perro-moebius-7 perro-van-gogh-4 perro-van-gogh-6) do
      assert plantilla =~ String.replace(nombre, ~r/^(torito|perro)-/, "")
      assert File.exists?("priv/static/images/quien/#{nombre}.jpg"), "falta #{nombre}.jpg"
    end
  end

  test "las grabaciones dicen, palabra por palabra, el texto que se ve en español" do
    guiones = "voz/guiones.json" |> File.read!() |> Jason.decode!()
    es = Beijaflor.I18n.textos("es")
    en_pantalla = es |> Map.values() |> MapSet.new()

    # «saludo» es el saludo hablado de Beija Flor: no tiene texto en pantalla.
    for {clip, parrafos} <- guiones, clip != "saludo", parrafo <- parrafos do
      assert parrafo =~ ~r/^\d$/ or MapSet.member?(en_pantalla, parrafo),
             "#{clip} dice algo que no está en pantalla: #{parrafo}"
    end

    assert List.last(guiones["hablemos"]) == es["waP"]
    assert es["v4p"] in guiones["cuidamos"]

    for pestana <- ~w(Chispa Pequeno Torito Bateria Dinero),
        n <- 1..6,
        texto = es["q#{pestana}#{n}"] do
      assert texto in guiones["pestanas"], "falta q#{pestana}#{n} en «pestanas»"
      assert texto in guiones["pestana-" <> String.downcase(pestana)]
    end
  end

  test "el navegador dice qué idiomas quiere, y se le hace caso por orden" do
    alias Beijaflor.I18n
    assert I18n.del_navegador(nil) == []
    assert I18n.del_navegador("de-CH,de;q=0.9,en;q=0.8") == ~w(de en)
    assert I18n.del_navegador("fi;q=1, ti-ER;q=0.9, am;q=0.95") == ~w(am ti)
    assert I18n.del_navegador("gsw, pt-BR;q=0.7, xx") == ~w(gsw pt)
    assert I18n.del_navegador("en;q=0.2, zh-Hant-TW") == ~w(zh en)

    ir = fn cabecera ->
      build_conn() |> put_req_header("accept-language", cabecera) |> get("/")
    end

    assert ir.("ti-ER,en;q=0.5") |> html_response(200) =~ ~s(<html lang="ti")
    assert ir.("fi,sv;q=0.8") |> html_response(200) =~ ~s(<html lang="es")
    assert get_session(ir.("de-CH,fr;q=0.8,en;q=0.5"), :sugeridos) == ~w(de fr en)
  end

  test "el selector de idioma dice cuántos hay y los ordena en su árbol de lenguas", %{conn: conn} do
    alias Beijaflor.I18n
    codigos = Enum.map(I18n.idiomas(), &elem(&1, 0))

    # Cada idioma de la página está una vez, y solo una, en el árbol.
    en_arbol =
      for {_familia, ramas} <- I18n.arbol("es"),
          {_rama, lenguas} <- ramas,
          {c, _} <- lenguas,
          do: c

    assert Enum.sort(en_arbol) == Enum.sort(codigos)
    assert [{"Indoeuropea", [{"Románicas", [{"es", "Español"} | _]} | _]} | _] = I18n.arbol("es")
    assert [{"Indo-European", _} | _] = I18n.arbol("ja")
    assert [{"Indogermanisch", _} | _] = I18n.arbol("gsw")

    html = conn |> get("/?lang=de") |> html_response(200)
    assert html =~ ~s(<details id="lenguas")

    assert html =~
             ~s(<span class="lenguas-cuenta" title="Idiomas · Languages">#{length(codigos)}</span>)

    assert html =~ ~s(id="lenguas-busca")
    for c <- codigos, do: assert(html =~ ~s(href="/?lang=#{c}"))
    assert html =~ "Germanisch"
    assert html =~ "schweizerdeutsch"
    refute html =~ ~s(id="idioma-elegir")
  end

  test "el ruso y el ucraniano van uno al lado del otro en la lista de idiomas" do
    codigos = Enum.map(Beijaflor.I18n.idiomas(), &elem(&1, 0))
    ru = Enum.find_index(codigos, &(&1 == "ru"))
    assert Enum.at(codigos, ru + 1) == "uk"
  end

  test "cada idioma tiene su sitio en el globo y sus países" do
    for {codigo, _} <- Beijaflor.I18n.idiomas() do
      assert Beijaflor.I18n.lugar(codigo) =~ ~r/^-?\d+(\.\d+)?,-?\d+(\.\d+)?(;|$)/, codigo
      assert Beijaflor.I18n.pais(codigo, "de") != "", codigo
      assert Beijaflor.I18n.pais(codigo, "ta") == Beijaflor.I18n.pais(codigo, "en"), codigo
    end
  end

end
