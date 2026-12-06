defmodule Beijaflor.MensajesTest do
  use BeijaflorWeb.ConnCase
  alias Beijaflor.Mensajes

  test "guarda mensajes escritos, de voz y sugerencias de idioma, y descarta lo que no vale" do
    assert {:ok, m} =
             Mensajes.guardar(%{
               tipo: "mensaje",
               texto: "  Hola, soy Luis  ",
               contacto: "biblioteca, martes",
               lang: "es"
             })

    assert m.texto == "Hola, soy Luis"
    assert m.creado > 1_700_000_000_000

    voz = %{tipo: "mensaje", audio: <<1, 2, 3>>, audio_tipo: "audio/webm;codecs=opus", lang: "ti"}
    assert {:ok, %{audio_tipo: "audio/webm", texto: nil}} = Mensajes.guardar(voz)
    assert {:ok, _} = Mensajes.guardar(%{tipo: "idioma", texto: "Quechua", lang: "es"})
    assert {:ok, _} = Mensajes.guardar(%{tipo: "idioma", texto: "quechua", lang: "en"})
    assert {:ok, _} = Mensajes.guardar(%{tipo: "idioma", texto: "Wolof"})

    assert {:error, :vacio} = Mensajes.guardar(%{tipo: "mensaje", texto: "   "})
    assert {:error, :vacio} = Mensajes.guardar(%{tipo: "idioma", texto: ""})
    assert {:error, :tipo} = Mensajes.guardar(%{tipo: "otro", texto: "x"})
    assert {:error, :audio_tipo} = Mensajes.guardar(%{voz | audio_tipo: "application/zip"})

    grande = :binary.copy(<<0>>, Mensajes.max_audio() + 1)
    assert {:error, :audio_grande} = Mensajes.guardar(%{voz | audio: grande})

    # Un mensaje largo se guarda entero: lo escrito no se recorta.
    assert {:ok, largo} = Mensajes.guardar(%{tipo: "mensaje", texto: String.duplicate("a", 5000)})
    assert String.length(largo.texto) == 5000

    assert [
             %{texto: "aaaa" <> _},
             %{con_audio: true, con_video: false},
             %{texto: "Hola, soy Luis"}
           ] =
             Mensajes.listar("mensaje")

    assert Mensajes.idiomas_pedidos() == [{"quechua", 2}, {"wolof", 1}]
    assert Mensajes.sin_ver() == %{"mensaje" => 3, "idioma" => 3}

    [_, %{id: id}, _] = Mensajes.listar("mensaje")
    assert Mensajes.audio(id) == "data:audio/webm;base64," <> Base.encode64(<<1, 2, 3>>)
    assert Mensajes.audio(m.id) == nil

    Mensajes.marcar_visto(m.id)
    assert Mensajes.sin_ver()["mensaje"] == 2
    Mensajes.borrar(m.id)
    assert length(Mensajes.listar("mensaje")) == 2
  end

  test "lo escrito no se recorta: entra entero o se rechaza entero", %{conn: conn} do
    # Una carta de más de 2.000 letras con lo importante al final: antes ese final se perdía.
    final = "Y si quieres hablar conmigo, estoy en la biblioteca los martes."
    carta = String.duplicate("Una línea de una carta larga.\r\n", 200) <> final
    assert String.length(carta) > 2000
    ip = put_req_header(conn, "fly-client-ip", "largo-#{System.unique_integer()}")
    escrito = %{"tipo" => "mensaje", "texto" => carta, "contacto" => "Ana"}
    assert %{"ok" => true} = ip |> post("/mensajes", escrito) |> json_response(200)
    assert [%{id: id, texto: ^carta, contacto: "Ana"}] = Mensajes.listar("mensaje")
    assert Mensajes.texto(id) == carta

    # Un millón de letras cabe. Una más, no: y entonces no se guarda nada, ni un trozo.
    millon = String.duplicate("a", Mensajes.max_texto())
    assert Mensajes.max_texto() == 1_000_000
    assert {:ok, m} = Mensajes.guardar(%{tipo: "mensaje", texto: millon})
    assert Mensajes.texto(m.id) == millon
    assert {:error, :largo} = Mensajes.guardar(%{tipo: "mensaje", texto: millon <> "b"})
    pasado = %{"tipo" => "mensaje", "texto" => millon <> "b"}
    assert %{"error" => "largo"} = ip |> post("/mensajes", pasado) |> json_response(422)
    assert length(Mensajes.listar("mensaje")) == 2

    # El contacto tampoco se recorta: es lo que permite responder.
    senas = String.duplicate("c", 300)
    assert {:ok, %{contacto: ^senas}} = Mensajes.guardar(%{tipo: "mensaje", contacto: senas, texto: "x"})
    sobra = String.duplicate("c", Mensajes.max_contacto() + 1)
    assert {:error, :largo} = Mensajes.guardar(%{tipo: "mensaje", contacto: sobra, texto: "x"})
    # El nombre de un idioma sí es corto.
    assert {:ok, idioma} = Mensajes.guardar(%{tipo: "idioma", texto: String.duplicate("i", 500)})
    assert String.length(idioma.texto) == 120

    # La lista de la trastienda trae el principio de un escrito muy largo y cuántas letras tiene;
    # entero se pide aparte, y solo lo ve quien tiene la clave.
    grande = Enum.find(Mensajes.listar("mensaje"), &(&1.id == m.id))
    assert grande.letras == 1_000_000
    assert String.length(grande.texto) == Mensajes.vista()
    assert conn |> get("/admin/texto/#{m.id}") |> response(404)
    dentro = ip |> post("/admin/entrar", %{"clave" => "secreto-test"}) |> recycle()
    entero = get(dentro, "/admin/texto/#{m.id}")
    assert response(entero, 200) == millon
    assert get_resp_header(entero, "content-type") == ["text/plain; charset=utf-8"]
    assert dentro |> get("/admin/texto/999999") |> response(404)
    assert dentro |> get("/admin/texto/x") |> response(404)

    {:ok, vista} =
      BeijaflorWeb.AdminLive.mount(
        %{},
        %{"admin" => BeijaflorWeb.AdminLive.sello()},
        %Phoenix.LiveView.Socket{}
      )

    html =
      vista.assigns
      |> BeijaflorWeb.AdminLive.render()
      |> Phoenix.LiveViewTest.rendered_to_string()

    assert html =~ ~s(href="/admin/texto/#{m.id}")
    assert html =~ "1000000 letras"
    refute html =~ ~s(href="/admin/texto/#{id}")
  end

  test "un vídeo corto se guarda y solo lo ve quien tiene la clave", %{conn: conn} do
    # Lo que para la voz ya es demasiado, para un vídeo cabe; y también tiene su tope.
    bytes = :binary.copy(<<7>>, Mensajes.max_audio() + 10)
    video = %{tipo: "mensaje", audio: bytes, audio_tipo: "video/webm;codecs=vp8,opus"}
    assert {:ok, m} = Mensajes.guardar(video)
    assert {:error, :audio_grande} = Mensajes.guardar(%{video | audio_tipo: "audio/webm"})
    enorme = :binary.copy(<<7>>, Mensajes.max_video() + 1)
    assert {:error, :audio_grande} = Mensajes.guardar(%{video | audio: enorme})
    assert [%{con_video: true, con_audio: true}] = Mensajes.listar("mensaje")
    assert Mensajes.medio(m.id) == {"video/webm", bytes}

    assert conn |> get("/admin/medio/#{m.id}") |> response(404)
    ip = put_req_header(conn, "fly-client-ip", "v-#{System.unique_integer()}")
    dentro = ip |> post("/admin/entrar", %{"clave" => "secreto-test"}) |> recycle()
    visto = get(dentro, "/admin/medio/#{m.id}")
    assert response(visto, 200) == bytes
    assert get_resp_header(visto, "content-type") == ["video/webm"]
    # El reproductor puede pedir un trozo.
    parte = dentro |> put_req_header("range", "bytes=2-5") |> get("/admin/medio/#{m.id}")
    assert response(parte, 206) == binary_part(bytes, 2, 4)
    assert get_resp_header(parte, "content-range") == ["bytes 2-5/#{byte_size(bytes)}"]
    cola = dentro |> put_req_header("range", "bytes=-3") |> get("/admin/medio/#{m.id}")
    assert byte_size(response(cola, 206)) == 3
    assert dentro |> get("/admin/medio/999999") |> response(404)
    assert dentro |> get("/admin/medio/x") |> response(404)

    assert conn |> get("/?lang=es") |> html_response(200) =~ "Grabar vídeo"
  end

  test "la transcripción viaja con la grabación y se ve en la trastienda", %{conn: conn} do
    ruta = Path.join(System.tmp_dir!(), "voz-#{System.unique_integer([:positive])}.webm")
    File.write!(ruta, "voz")
    on_exit(fn -> File.rm(ruta) end)
    subida = %Plug.Upload{path: ruta, filename: "voz", content_type: "audio/webm"}
    ip = put_req_header(conn, "fly-client-ip", "tr-#{System.unique_integer()}")
    dicho = "  Hola, me llamo Luis y busco a mi hermana.  "
    con = %{"tipo" => "mensaje", "audio" => subida, "transcripcion" => dicho}
    assert ip |> post("/mensajes", con) |> json_response(200)

    assert [%{transcripcion: "Hola, me llamo Luis y busco a mi hermana."}] =
             Mensajes.listar("mensaje")

    # Sin grabación no hay nada que transcribir: no se guarda texto suelto por ahí.
    solo = %{"tipo" => "mensaje", "texto" => "escrito", "transcripcion" => "inventado"}
    assert ip |> post("/mensajes", solo) |> json_response(200)
    assert [%{transcripcion: nil, texto: "escrito"}, _] = Mensajes.listar("mensaje")

    {:ok, dentro} =
      BeijaflorWeb.AdminLive.mount(
        %{},
        %{"admin" => BeijaflorWeb.AdminLive.sello()},
        %Phoenix.LiveView.Socket{}
      )

    html =
      dentro.assigns
      |> BeijaflorWeb.AdminLive.render()
      |> Phoenix.LiveViewTest.rendered_to_string()

    assert html =~ "busco a mi hermana"
    assert html =~ "puede tener errores"

    # Se ofrece en la página, con su aviso, en los idiomas que Whisper sabe.
    for {codigo, _} <- Beijaflor.I18n.idiomas(),
        codigo not in ~w(dv ti),
        clave <- ~w(dTrans dTransNota) do
      assert Beijaflor.I18n.escrito?(codigo, clave), "falta #{clave} en #{codigo}"
    end

    pagina = conn |> get("/?lang=de") |> html_response(200)
    assert pagina =~ "Mitschreiben, was ich sage"
    assert pagina =~ ~s(name="transcripcion")
    obrero = File.read!(Application.app_dir(:beijaflor, "priv/static/js/transcribir-worker.js"))
    assert obrero =~ "whisper"
  end

  test "el freno deja pasar seis envíos por dirección cada diez minutos" do
    quien = "prueba-#{System.unique_integer()}"
    ahora = 1_000_000_000
    for n <- 1..6, do: assert(Mensajes.deja_pasar?(quien, ahora + n))
    refute Mensajes.deja_pasar?(quien, ahora + 7)
    assert Mensajes.deja_pasar?("otra-" <> quien, ahora + 7)
    assert Mensajes.deja_pasar?(quien, ahora + 600_010)
  end

  test "la página manda mensajes y sugerencias a /mensajes", %{conn: conn} do
    ip = fn conn -> put_req_header(conn, "fly-client-ip", "t-#{System.unique_integer()}") end

    assert %{"ok" => true} =
             conn
             |> ip.()
             |> post("/mensajes", %{"tipo" => "idioma", "texto" => "Guaraní", "lang" => "es"})
             |> json_response(200)

    ruta = Path.join(System.tmp_dir!(), "voz-#{System.unique_integer([:positive])}.webm")
    File.write!(ruta, "voz de prueba")
    on_exit(fn -> File.rm(ruta) end)
    subida = %Plug.Upload{path: ruta, filename: "voz", content_type: "audio/webm"}

    assert %{"ok" => true} =
             conn
             |> ip.()
             |> post("/mensajes", %{"tipo" => "mensaje", "audio" => subida, "contacto" => "Ana"})
             |> json_response(200)

    assert [%{con_audio: true, contacto: "Ana"}] = Mensajes.listar("mensaje")
    assert [%{texto: "Guaraní", lang: "es"}] = Mensajes.listar("idioma")

    assert conn |> ip.() |> post("/mensajes", %{"tipo" => "mensaje"}) |> json_response(422)

    # Los robots rellenan el campo escondido: se les dice que sí y no se guarda nada.
    trampa = %{"tipo" => "mensaje", "texto" => "compra ya", "web" => "http://x"}
    assert %{"ok" => true} = conn |> ip.() |> post("/mensajes", trampa) |> json_response(200)
    assert length(Mensajes.listar("mensaje")) == 1

    # Demasiados envíos seguidos desde la misma dirección.
    misma = put_req_header(conn, "fly-client-ip", "pesado-#{System.unique_integer()}")
    idioma = %{"tipo" => "idioma", "texto" => "x1"}
    for _ <- 1..6, do: assert(misma |> post("/mensajes", idioma) |> json_response(200))
    assert misma |> post("/mensajes", idioma) |> json_response(429)
  end

  test "la portada trae el buzón y el idioma que falta, en cada idioma", %{conn: conn} do
    claves = ~w(lFalta dEnviar dGracias dH dP dTexto dContacto dGrabar dVideo dParar cCon cSin)

    for {codigo, _} <- Beijaflor.I18n.idiomas(), codigo != "dv", clave <- claves do
      assert Beijaflor.I18n.escrito?(codigo, clave), "falta #{clave} en #{codigo}"
    end

    html = conn |> get("/?lang=de") |> html_response(200)
    assert html =~ ~s(id="dejar")
    assert html =~ "Kein Telefon, oder du willst WhatsApp"
    # «Por una app» y «aquí mismo» van en dos pestañas de la misma caja.
    assert html =~ ~s(id="contacto")
    assert html =~ "Per App"
    assert html =~ "Gleich hier"
    assert html =~ ~s(aria-controls="dejar")
    assert html =~ "Fehlt deine Sprache?"
    assert html =~ ~s(name="tipo" value="idioma")
    assert html =~ ~s(name="tipo" value="mensaje")
    # El texto y el contacto no llevan maxlength (el navegador cortaría en silencio lo que se
    # pega): llevan cuánto cabe, y el texto, su contador a la vista.
    refute html =~ ~s(maxlength="2000")
    refute html =~ ~s(maxlength="200")
    assert html =~ ~s(data-max="1000000")
    assert html =~ ~s(data-max="2000")
    assert html =~ ~s(id="dejar-cuenta")
    js = File.read!(Application.app_dir(:beijaflor, "priv/static/js/app.js"))
    assert js =~ "/mensajes"
    assert js =~ "data-max"
  end

  test "la clave de la trastienda se mete una vez y el navegador se queda dentro", %{conn: conn} do
    ip = fn conn -> put_req_header(conn, "fly-client-ip", "a-#{System.unique_integer()}") end
    {:ok, _} = Mensajes.guardar(%{tipo: "mensaje", texto: "solo para quien tiene la clave"})

    mal = conn |> ip.() |> post("/admin/entrar", %{"clave" => "no"})
    assert redirected_to(mal) == "/admin?fallo=clave"
    assert get_session(mal, :admin) == nil
    refute conn |> get("/admin?fallo=clave") |> html_response(200) =~ "solo para quien"

    bien = conn |> ip.() |> post("/admin/entrar", %{"clave" => " secreto-test\n"})
    assert redirected_to(bien) == "/admin"
    assert BeijaflorWeb.AdminLive.sello_bueno?(get_session(bien, :admin))

    # Las visitas siguientes, con la misma cookie, entran sin clave.
    dentro = bien |> recycle() |> get("/admin") |> html_response(200)
    assert dentro =~ "solo para quien tiene la clave"
    refute dentro =~ ~s(type="password")

    fuera = bien |> recycle() |> post("/admin/salir")
    assert fuera |> recycle() |> get("/admin") |> html_response(200) =~ ~s(type="password")

    # Un sello inventado, o el de una clave vieja, no abre nada.
    refute BeijaflorWeb.AdminLive.sello_bueno?("abc")
    refute BeijaflorWeb.AdminLive.sello_bueno?(nil)

    pesado = put_req_header(conn, "fly-client-ip", "p-#{System.unique_integer()}")
    for _ <- 1..6, do: post(pesado, "/admin/entrar", %{"clave" => "x"})
    lleno = post(pesado, "/admin/entrar", %{"clave" => "secreto-test"})
    assert redirected_to(lleno) == "/admin?fallo=espera"
  end

  test "la trastienda pide la clave y solo con ella enseña y deja tocar", %{conn: conn} do
    alias BeijaflorWeb.AdminLive
    html = conn |> get("/admin") |> html_response(200)
    assert html =~ "Trastienda"
    assert html =~ ~s(type="password")
    assert html =~ ~s(<meta name="robots" content="noindex")

    {:ok, m} = Mensajes.guardar(%{tipo: "mensaje", texto: "secreto de alguien", contacto: "Ana"})
    {:ok, fuera} = AdminLive.mount(%{}, %{}, %Phoenix.LiveView.Socket{})
    pintar = &(&1.assigns |> AdminLive.render() |> Phoenix.LiveViewTest.rendered_to_string())
    refute pintar.(fuera) =~ "secreto de alguien"

    # Sin sello no se entra, y sin entrar no se puede borrar.
    {:ok, mal} = AdminLive.mount(%{}, %{"admin" => "inventado"}, %Phoenix.LiveView.Socket{})
    refute mal.assigns.dentro
    {:noreply, _} = AdminLive.handle_event("borrar", %{"id" => to_string(m.id)}, mal)
    assert [_] = Mensajes.listar("mensaje")

    sesion = %{"admin" => AdminLive.sello()}
    {:ok, dentro} = AdminLive.mount(%{}, sesion, %Phoenix.LiveView.Socket{})
    assert dentro.assigns.dentro
    assert pintar.(dentro) =~ "secreto de alguien"
    assert pintar.(dentro) =~ "responder a: <b>Ana</b>"

    {:noreply, visto} =
      AdminLive.handle_event("visto", %{"id" => to_string(m.id), "visto" => "true"}, dentro)

    assert [%{visto: true}] = visto.assigns.mensajes
    {:noreply, vacio} = AdminLive.handle_event("borrar", %{"id" => to_string(m.id)}, visto)
    assert vacio.assigns.mensajes == []
  end
end
