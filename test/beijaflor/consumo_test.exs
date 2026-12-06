defmodule Beijaflor.ConsumoTest do
  use BeijaflorWeb.ConnCase
  alias Beijaflor.{Consumo, Huella, Modelos}

  @servidor [eur_mes: 254.66, vatios: 150.0, pue: 1.13, g_co2_kwh: 30.0]

  defp con_servidor(datos) do
    antes = Application.get_env(:beijaflor, :consumo, [])
    Application.put_env(:beijaflor, :consumo, datos)
    on_exit(fn -> Application.put_env(:beijaflor, :consumo, antes) end)
  end

  test "la huella de una hora de servidor sale de tres cuentas sencillas" do
    h = Huella.calcular(3_600_000, @servidor)
    # 254,66 € al mes ÷ 720 horas.
    assert_in_delta h.eur, 0.35369, 0.00001
    # 150 W × 1,13 durante una hora.
    assert_in_delta h.kwh, 0.1695, 0.00001
    assert_in_delta h.g_co2, 5.085, 0.0001
    assert Huella.calcular(0, @servidor) == %{eur: 0.0, kwh: 0.0, g_co2: 0.0}
  end

  test "lo que no se sabe no se inventa" do
    assert %{eur: nil, kwh: nil, g_co2: nil} = Huella.calcular(60_000, [])
    sin_vatios = Huella.calcular(60_000, eur_mes: 100.0, pue: 1.13, g_co2_kwh: 30.0)
    assert sin_vatios.eur > 0
    assert sin_vatios.kwh == nil
    assert sin_vatios.g_co2 == nil
    assert %{kwh: kwh, g_co2: nil} = Huella.calcular(60_000, vatios: 100.0, pue: 1.0)
    assert kwh > 0
  end

  test "cada uso se apunta y el resumen lo suma con su huella" do
    con_servidor(@servidor)
    assert %{veces: 0, ms: 0, eur: eur} = Consumo.resumen()
    assert eur == 0.0
    Consumo.suscribir()

    assert {:ok, _} =
             Consumo.apuntar(%{modelo: "m", tokens_entrada: 10, tokens_salida: 5, ms: 1_800_000})

    assert_receive :consumo_cambio

    assert {:ok, _} =
             Consumo.apuntar(%{modelo: "m", tokens_entrada: nil, tokens_salida: 7, ms: 1_800_000})

    r = Consumo.resumen()
    assert %{veces: 2, tokens_entrada: 10, tokens_salida: 12, ms: 3_600_000} = r
    assert_in_delta r.kwh, 0.1695, 0.00001
    # Lo de después de ahora no cuenta nada.
    assert %{veces: 0} = Consumo.resumen(System.system_time(:millisecond) + 60_000)
  end

  test "el modelo propio se llama como la API de OpenAI y su uso queda apuntado" do
    yo = self()

    http = fn url, cabeceras, cuerpo ->
      send(yo, {:pedido, url, cabeceras, Jason.decode!(cuerpo)})

      {:ok, 200,
       Jason.encode!(%{
         choices: [%{message: %{role: "assistant", content: "Hola, Adrián."}}],
         usage: %{prompt_tokens: 12, completion_tokens: 4}
       })}
    end

    config = [url: "https://gpu.ejemplo/v1/", nombre: "deepseek", clave: "secreta", http: http]
    assert {:ok, "Hola, Adrián."} = Modelos.preguntar("¿Qué tal estás?", config)

    assert_receive {:pedido, "https://gpu.ejemplo/v1/chat/completions",
                    [{"authorization", "Bearer secreta"}],
                    %{
                      "model" => "deepseek",
                      "messages" => [%{"role" => "user", "content" => "¿Qué tal estás?"}]
                    }}

    assert %{veces: 1, tokens_entrada: 12, tokens_salida: 4} = Consumo.resumen()

    # Sin clave no se manda cabecera; los fallos se dicen y no se apunta nada.
    sin_clave = fn _, cabeceras, _ -> send(yo, {:cab, cabeceras}) && {:ok, 503, "no"} end
    assert {:error, {:estado, 503}} = Modelos.preguntar("x", url: "http://a/v1", http: sin_clave)
    assert_receive {:cab, []}
    raro = fn _, _, _ -> {:ok, 200, "<html>"} end
    assert {:error, :respuesta_rara} = Modelos.preguntar("x", url: "http://a/v1", http: raro)
    caido = fn _, _, _ -> {:error, :econnrefused} end
    assert {:error, :econnrefused} = Modelos.preguntar("x", url: "http://a/v1", http: caido)
    assert {:error, :sin_modelo} = Modelos.preguntar("x", [])
    assert {:error, :sin_modelo} = Modelos.preguntar("x", url: "")
    assert %{veces: 1} = Consumo.resumen()
  end

  test "la página de lo que cuesta dice lo que hay y lo que falta", %{conn: conn} do
    con_servidor(pue: 1.13)
    html = conn |> get("/consumo") |> html_response(200)
    assert html =~ "Lo que cuesta"
    assert html =~ "Todavía no se ha usado ni una vez."
    assert html =~ "sin dato todavía"
    assert html =~ "sin refrigeración por agua"
    assert html =~ "1,13"

    con_servidor(@servidor ++ [nombre: "GEX45", lugar: "Helsinki"])
    {:ok, _} = Consumo.apuntar(%{modelo: "m", tokens_entrada: 1, tokens_salida: 2, ms: 3_600_000})
    html = conn |> get("/consumo") |> html_response(200)
    assert html =~ "GEX45"
    assert html =~ "en Helsinki"
    refute html =~ "Todavía no hay servidor."
    assert html =~ "<b>0,3537</b>"
    assert html =~ "<b>0,1695</b>"
    assert html =~ ~r{<b>5,0[89]</b>}
    assert html =~ "1,0 horas"
    refute html =~ "Todavía no se ha usado ni una vez."
    assert BeijaflorWeb.ConsumoLive.num(254.66, 2) == "254,66"
    assert BeijaflorWeb.ConsumoLive.num(150.0, 0) == "150"
  end

  test "en la trastienda se puede probar el modelo, solo con la clave" do
    alias BeijaflorWeb.AdminLive
    antes = Application.get_env(:beijaflor, :modelos, [])
    on_exit(fn -> Application.put_env(:beijaflor, :modelos, antes) end)
    pintar = &(&1.assigns |> AdminLive.render() |> Phoenix.LiveViewTest.rendered_to_string())

    http = fn _, _, _ ->
      {:ok, 200, Jason.encode!(%{choices: [%{message: %{content: "Aquí estoy."}}]})}
    end

    Application.put_env(:beijaflor, :modelos, url: "http://gpu/v1", nombre: "m", http: http)

    # Sin sello no se pregunta nada.
    {:ok, fuera} = AdminLive.mount(%{}, %{}, %Phoenix.LiveView.Socket{})
    {:noreply, _} = AdminLive.handle_event("preguntar", %{"texto" => "hola"}, fuera)
    assert %{veces: 0} = Consumo.resumen()

    {:ok, dentro} =
      AdminLive.mount(%{}, %{"admin" => AdminLive.sello()}, %Phoenix.LiveView.Socket{})

    {:noreply, pestana} = AdminLive.handle_event("pestana", %{"id" => "modelo"}, dentro)
    assert pintar.(pestana) =~ "Probar el modelo propio"
    refute pintar.(pestana) =~ "Todavía no hay nada."

    {:noreply, vacio} = AdminLive.handle_event("preguntar", %{"texto" => "  "}, pestana)
    assert vacio.assigns.respuesta == nil
    {:noreply, dicho} = AdminLive.handle_event("preguntar", %{"texto" => "hola"}, pestana)
    assert pintar.(dicho) =~ "Aquí estoy."
    assert %{veces: 1} = Consumo.resumen()

    Application.put_env(:beijaflor, :modelos, [])
    {:noreply, sin} = AdminLive.handle_event("preguntar", %{"texto" => "hola"}, pestana)
    assert pintar.(sin) =~ "falta MODELO_URL"
  end
end
