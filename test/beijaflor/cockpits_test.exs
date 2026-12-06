defmodule Beijaflor.CockpitsTest do
  use BeijaflorWeb.ConnCase
  alias Beijaflor.{Cockpits, Google}
  alias BeijaflorWeb.{AdminLive, CockpitLive}

  defp ip(conn), do: put_req_header(conn, "fly-client-ip", "k-#{System.unique_integer()}")

  defp pintar(vista, s),
    do: s.assigns |> vista.render() |> Phoenix.LiveViewTest.rendered_to_string()

  test "se entra con un enlace mágico; sin servicio de correo, el enlace queda en la trastienda",
       %{conn: conn} do
    html = conn |> get("/cockpit?lang=es") |> html_response(200)
    assert html =~ "Mándame un enlace para entrar"
    refute html =~ "Entrar con Google"
    assert html =~ ~s(<meta name="robots" content="noindex")

    assert conn |> ip() |> post("/entrar", %{"correo" => "no es correo"}) |> redirected_to() ==
             "/cockpit?aviso=correo"

    pedido = conn |> ip() |> post("/entrar", %{"correo" => " Luis@Ejemplo.org "})
    assert redirected_to(pedido) == "/cockpit?aviso=apuntado"
    assert [{"luis@ejemplo.org", enlace, _}] = Cockpits.pendientes()
    assert %URI{path: "/entrar/" <> ficha} = URI.parse(enlace)

    dentro = conn |> get("/entrar/#{ficha}")
    assert redirected_to(dentro) == "/cockpit"
    persona = Cockpits.buscar(get_session(dentro, :persona))
    assert persona.correo == "luis@ejemplo.org"
    assert Cockpits.pendientes() == []

    # La cookie le recuerda; salir la olvida.
    assert dentro |> recycle() |> get("/cockpit") |> html_response(200) =~ "luis@ejemplo.org"
    fuera = dentro |> recycle() |> post("/salir")
    assert fuera |> recycle() |> get("/cockpit") |> html_response(200) =~ ~s(type="email")

    # Una ficha inventada o de otra cosa no abre nada.
    assert conn |> get("/entrar/inventada") |> redirected_to() == "/cockpit?aviso=caducado"
    otra = Phoenix.Token.sign(BeijaflorWeb.Endpoint, "otra cosa", "luis@ejemplo.org")
    assert Cockpits.entrar_con_ficha(otra) == :error

    # Volver a entrar no crea otra persona.
    {:ok, misma} = Cockpits.entrar_con_ficha(Cockpits.ficha("luis@ejemplo.org"))
    assert misma.id == persona.id

    pesado = put_req_header(conn, "fly-client-ip", "kp-#{System.unique_integer()}")
    for _ <- 1..6, do: post(pesado, "/entrar", %{"correo" => "a@b.org"})

    assert pesado |> post("/entrar", %{"correo" => "a@b.org"}) |> redirected_to() ==
             "/cockpit?aviso=espera"
  end

  test "alguien pide ser copiloto y Adrián decide en la trastienda" do
    {:ok, ana} = Cockpits.entrar_con_ficha(Cockpits.ficha("ana@ejemplo.org"))
    {:ok, luis} = Cockpits.entrar_con_ficha(Cockpits.ficha("luis@ejemplo.org"))

    {:ok, vista} =
      CockpitLive.mount(%{}, %{"persona" => ana.id, "lang" => "de"}, %Phoenix.LiveView.Socket{})

    assert pintar(CockpitLive, vista) =~ "Ich wäre gern Copilot"

    {:noreply, vista} =
      CockpitLive.handle_event(
        "pedir",
        %{"tema" => " Dinero ", "texto" => "Soy contable."},
        vista
      )

    assert [%{tema: "Dinero", estado: "pendiente"}] = vista.assigns.mio.solicitudes
    assert {:error, :vacio} = Cockpits.solicitar(ana, "  ", nil)
    {:ok, _} = Cockpits.solicitar(luis, "Orden", nil)
    {:ok, otra} = Cockpits.solicitar(luis, "Dinero", "también")

    # Sin entrar no se puede pedir.
    {:ok, nadie} = CockpitLive.mount(%{}, %{}, %Phoenix.LiveView.Socket{})
    {:noreply, _} = CockpitLive.handle_event("pedir", %{"tema" => "x"}, nadie)
    assert Cockpits.cuantas_pendientes() == 3

    # La trastienda: sin clave no se ve ni se toca nada.
    {:ok, fuera} = AdminLive.mount(%{}, %{}, %Phoenix.LiveView.Socket{})
    {:noreply, fuera} = AdminLive.handle_event("pestana", %{"id" => "cockpit"}, fuera)
    assert fuera.assigns.solicitudes == []

    {:ok, admin} =
      AdminLive.mount(%{}, %{"admin" => AdminLive.sello()}, %Phoenix.LiveView.Socket{})

    assert admin.assigns.sin_ver["cockpit"] == 3
    {:noreply, admin} = AdminLive.handle_event("pestana", %{"id" => "cockpit"}, admin)
    html = pintar(AdminLive, admin)
    assert html =~ "ana@ejemplo.org"
    assert html =~ "Soy contable."
    assert html =~ "Crear el cockpit «Dinero»"

    de = fn tema ->
      Enum.find(admin.assigns.solicitudes, &(&1.tema == tema and &1.correo =~ "ana"))
    end

    {:noreply, admin} =
      AdminLive.handle_event(
        "aceptar",
        %{"solicitud" => to_string(de.("Dinero").id), "cockpit" => "nuevo"},
        admin
      )

    assert [%{nombre: "Dinero", copilotos: [%{correo: "ana@ejemplo.org"}], id: dinero}] =
             admin.assigns.cockpits

    # A Luis se le sienta en el mismo cockpit; su otra petición, esta vez no.
    {:noreply, admin} =
      AdminLive.handle_event(
        "aceptar",
        %{"solicitud" => to_string(otra.id), "cockpit" => to_string(dinero)},
        admin
      )

    orden = Enum.find(admin.assigns.solicitudes, &(&1.tema == "Orden"))
    {:noreply, admin} = AdminLive.handle_event("rechazar", %{"id" => to_string(orden.id)}, admin)
    assert admin.assigns.solicitudes == []
    assert [%{copilotos: [_, _]}] = admin.assigns.cockpits

    # Cada persona ve solo lo suyo.
    assert %{cockpits: ["Dinero"], solicitudes: [%{estado: "aceptada"}]} =
             Cockpits.de_persona(ana)

    assert %{cockpits: ["Dinero"]} = Cockpits.de_persona(luis)

    assert Enum.map(Cockpits.de_persona(luis).solicitudes, & &1.estado) |> Enum.sort() ==
             ~w(aceptada rechazada)

    # Un copiloto puede salir; y aceptar dos veces no hace nada.
    assert Cockpits.aceptar(otra.id, dinero) == :error
    [%{copilotos: [uno | _]}] = admin.assigns.cockpits
    {:noreply, admin} = AdminLive.handle_event("sacar", %{"id" => to_string(uno.id)}, admin)
    assert [%{copilotos: [_]}] = admin.assigns.cockpits
    {:noreply, admin} = AdminLive.handle_event("crear-cockpit", %{"nombre" => "Orden"}, admin)
    assert Enum.map(admin.assigns.cockpits, & &1.nombre) == ~w(Dinero Orden)
  end

  test "el correo sale por SMTP2GO con los parámetros de Sensocto" do
    alias Beijaflor.Correo
    refute Correo.configurado?()
    assert Correo.enviar("a@b.org", "x", "y") == {:error, :sin_servicio}
    assert Correo.remitente() == "Beija Flor <hello@adrianibanez.info>"

    System.put_env("SMTP2GO_APIKEY", "api-de-prueba")
    System.put_env("MAILER_FROM_NAME", "Colibrí")
    System.put_env("MAILER_FROM_EMAIL", "hola@ejemplo.org")

    on_exit(fn ->
      for v <- ~w(SMTP2GO_APIKEY MAILER_FROM_NAME MAILER_FROM_EMAIL), do: System.delete_env(v)
    end)

    assert Correo.configurado?()

    assert Correo.cuerpo("luis@ejemplo.org", "Asunto", "Texto") == %{
             sender: "Colibrí <hola@ejemplo.org>",
             to: ["luis@ejemplo.org"],
             subject: "Asunto",
             text_body: "Texto"
           }

    assert Beijaflor.I18n.textos("de")["kCorreoAsunto"] =~ "Beija Flor"
  end

  test "Google: sin credenciales no se ofrece; la ficha se lee y se comprueba", %{conn: conn} do
    refute Google.configurado?()
    assert conn |> get("/entrar/google") |> redirected_to() == "/cockpit"

    assert conn |> get("/entrar/google/vuelta?code=x&state=y") |> redirected_to() ==
             "/cockpit?aviso=google"

    System.put_env("GOOGLE_CLIENT_ID", "nosotros")
    System.put_env("GOOGLE_CLIENT_SECRET", "secreto")

    on_exit(fn ->
      System.delete_env("GOOGLE_CLIENT_ID")
      System.delete_env("GOOGLE_CLIENT_SECRET")
    end)

    ficha = fn datos ->
      "x." <> Base.url_encode64(Jason.encode!(datos), padding: false) <> ".y"
    end

    buena = %{
      "aud" => "nosotros",
      "sub" => "123",
      "email" => "Eva@Ejemplo.org",
      "email_verified" => true,
      "name" => "Eva"
    }

    assert {:ok, %{sub: "123", correo: "Eva@Ejemplo.org", nombre: "Eva"} = eva} =
             Google.leer(ficha.(buena))

    assert Google.leer(ficha.(%{buena | "aud" => "otros"})) == :error
    assert Google.leer(ficha.(%{buena | "email_verified" => false})) == :error
    assert Google.leer("basura") == :error

    assert {:ok, %{correo: "eva@ejemplo.org", nombre: "Eva", google: "123"}} =
             Cockpits.entrar_con_google(eva)

    # Con credenciales, el botón sale y manda a Google con un estado que se guarda.
    assert conn |> get("/cockpit?lang=en") |> html_response(200) =~ "Sign in with Google"
    ida = get(conn, "/entrar/google")
    assert redirected_to(ida) =~ "accounts.google.com"
    assert redirected_to(ida) =~ get_session(ida, :google_estado)
    # Volver con un estado que no es el nuestro no entra.
    assert ida |> recycle() |> get("/entrar/google/vuelta?code=x&state=falso") |> redirected_to() ==
             "/cockpit?aviso=google"
  end
end
