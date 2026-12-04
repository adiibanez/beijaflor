defmodule Beijaflor.PulsoTest do
  use BeijaflorWeb.ConnCase
  import Ecto.Query
  alias Beijaflor.Pulso
  alias Beijaflor.Pulso.{Minuto, Variabilidad}
  alias Beijaflor.Repo

  @ahora 1_794_700_000_000
  @h 3_600_000

  test "guarda un lote y repetirlo no duplica" do
    lote = [
      %{"t" => @ahora - 2 * @h, "hr" => 62, "rr" => [980, 975]},
      %{"t" => @ahora - 2 * @h + 1000, "hr" => 64}
    ]

    assert {:ok, %{recibidas: 2, nuevas: 2}} = Pulso.guardar_lote(lote, @ahora)
    assert {:ok, %{recibidas: 2, nuevas: 0}} = Pulso.guardar_lote(lote, @ahora)
    assert %{total: 2} = Pulso.resumen()
  end

  test "un lote con una medida mala no guarda nada" do
    lote = [%{"t" => @ahora - @h, "hr" => 70}, %{"t" => @ahora - @h, "hr" => 999}]
    assert {:error, _} = Pulso.guardar_lote(lote, @ahora)
    assert {:error, _} = Pulso.guardar_lote([%{"t" => @ahora + 2 * @h, "hr" => 70}], @ahora)
    assert {:error, _} = Pulso.guardar_lote([], @ahora)
    assert {:error, _} = Pulso.guardar_lote("no", @ahora)
    assert %{total: 0} = Pulso.resumen()
  end

  test "lo público sale por minutos, con retraso, y nada en pausa" do
    lote = [
      %{"t" => @ahora - 2 * @h, "hr" => 60},
      %{"t" => @ahora - 2 * @h + 10_000, "hr" => 64},
      %{"t" => @ahora - 10 * 60_000, "hr" => 90}
    ]

    {:ok, _} = Pulso.guardar_lote(lote, @ahora)
    assert %{pausado: false, retraso_min: 60, puntos: [{_, 62}]} = Pulso.publico(6, @ahora)

    :ok = Pulso.pausar(true)
    assert %{pausado: true, puntos: []} = Pulso.publico(6, @ahora)
    :ok = Pulso.pausar(false)
    assert %{puntos: [_]} = Pulso.publico(6, @ahora)
  end

  test "avisa por PubSub cuando llegan datos nuevos" do
    Pulso.suscribir()
    {:ok, _} = Pulso.guardar_lote([%{"t" => @ahora - @h, "hr" => 70}], @ahora)
    assert_receive :pulso_cambio
  end

  describe "el pulso que se ve desde fuera" do
    test "es la media del último minuto entero ya publicado" do
      lote = [
        %{"t" => @ahora - 2 * @h, "hr" => 60},
        %{"t" => @ahora - 2 * @h + 10_000, "hr" => 64},
        # Esto es de hace diez minutos: con una hora de retraso todavía no se ve.
        %{"t" => @ahora - 10 * 60_000, "hr" => 90}
      ]

      {:ok, _} = Pulso.guardar_lote(lote, @ahora)
      assert Pulso.pulso_visible(6, @ahora) == 62
      # Pasada la hora de retraso, ya manda lo de hace diez minutos.
      assert Pulso.pulso_visible(6, @ahora + 55 * 60_000) == 90
    end

    test "no hay ninguno en pausa, sin datos o si son de hace demasiado" do
      assert Pulso.pulso_visible(6, @ahora) == nil

      {:ok, _} = Pulso.guardar_lote([%{"t" => @ahora - 2 * @h, "hr" => 60}], @ahora)
      assert Pulso.pulso_visible(6, @ahora) == 60
      assert Pulso.pulso_visible(6, @ahora + 6 * @h) == nil

      :ok = Pulso.pausar(true)
      assert Pulso.pulso_visible(6, @ahora) == nil
      :ok = Pulso.pausar(false)
      assert Pulso.pulso_visible(6, @ahora) == 60
    end

    test "el minuto que aún no ha salido entero del retraso no cuenta" do
      # Una medida de hace 60 minutos y 20 segundos: su minuto todavía no está entero fuera del retraso.
      {:ok, _} = Pulso.guardar_lote([%{"t" => @ahora - 60 * 60_000 - 20_000, "hr" => 75}], @ahora)
      assert Pulso.pulso_visible(6, @ahora) == nil
      assert Pulso.pulso_visible(6, @ahora + 2 * 60_000) == 75
    end
  end

  describe "variabilidad" do
    test "RMSSD de intervalos que alternan" do
      rr = Enum.map(1..31, &if(rem(&1, 2) == 0, do: 1040, else: 1000))
      assert {30, cuadrados} = Variabilidad.pares(rr)
      assert_in_delta Variabilidad.rmssd(30, cuadrados), 40.0, 0.001
    end

    test "los latidos perdidos o imposibles no cuentan" do
      # 2500 no es un intervalo posible; de 1000 a 1300 hay un salto de más del 20 %.
      assert {1, 100.0} = Variabilidad.pares([1000, 1010, 2500, 1010, 1300])
      assert {0, _} = Variabilidad.pares([])
      assert {0, _} = Variabilidad.pares([1000])
    end

    test "con pocos latidos no se da ningún número" do
      assert Variabilidad.rmssd(19, 1000.0) == nil
      assert Variabilidad.rmssd(20, 2000.0) == 10.0
    end
  end

  describe "resúmenes" do
    @minuto div(1_794_700_000_000 - 2 * 3_600_000, 60_000) * 60_000

    test "cada minuto se resume al llegar las medidas, y repetirlas no cambia nada" do
      lote = [
        %{"t" => @minuto + 1_000, "hr" => 60},
        %{"t" => @minuto + 2_000, "hr" => 62},
        %{"t" => @minuto + 3_000, "hr" => 64},
        %{"t" => @minuto + 61_000, "hr" => 70}
      ]

      {:ok, _} = Pulso.guardar_lote(lote, @ahora)
      {:ok, %{nuevas: 0}} = Pulso.guardar_lote(lote, @ahora)

      assert [
               %Minuto{minuto: @minuto, n: 3, hr_suma: 186, hr_min: 60, hr_max: 64, rr_pares: 0},
               %Minuto{n: 1, hr_suma: 70}
             ] = Repo.all(from m in Minuto, order_by: m.minuto)

      assert [{@minuto, 62, nil}, {_, 70, nil}] = Pulso.minutos(24, @ahora)
      assert [] = Pulso.minutos(1, @ahora)
      ultimo = @minuto + 61_000
      assert %{total: 4, ultimo: ^ultimo} = Pulso.resumen()
    end

    test "un minuto que se completa más tarde se resume entero" do
      {:ok, _} = Pulso.guardar_lote([%{"t" => @minuto + 1_000, "hr" => 60}], @ahora)
      {:ok, _} = Pulso.guardar_lote([%{"t" => @minuto + 30_000, "hr" => 80}], @ahora)
      assert [%Minuto{n: 2, hr_suma: 140, hr_min: 60, hr_max: 80}] = Repo.all(Minuto)
    end

    test "la variabilidad de un minuto sale de sus intervalos RR, en orden" do
      lote =
        for i <- 0..39 do
          %{
            "t" => @minuto + i * 1_000,
            "hr" => 60,
            "rr" => [if(rem(i, 2) == 0, do: 1000, else: 1040)]
          }
        end

      {:ok, _} = Pulso.guardar_lote(Enum.shuffle(lote), @ahora)
      assert [%Minuto{rr_pares: 39}] = Repo.all(Minuto)
      assert [{@minuto, 60, 40}] = Pulso.minutos(24, @ahora)
    end

    test "se pueden rehacer todos desde las medidas" do
      lote = for i <- 0..5, do: %{"t" => @minuto + i * 25_000, "hr" => 60 + i, "rr" => [900 + i]}
      {:ok, _} = Pulso.guardar_lote(lote, @ahora)
      antes = Repo.all(from m in Minuto, order_by: m.minuto)
      assert length(antes) == 3

      Repo.delete_all(Minuto)

      Repo.insert!(%Minuto{
        minuto: 60_000,
        n: 9,
        hr_suma: 9,
        hr_min: 1,
        hr_max: 1,
        rr_pares: 0,
        rr_cuadrados: 0.0
      })

      Pulso.rehacer_todo()
      assert Repo.all(from m in Minuto, order_by: m.minuto) == antes
    end

    test "los días van de medianoche a medianoche de quien pregunta" do
      medianoche = div(@ahora, 86_400_000) * 86_400_000
      ahora = medianoche + 2 * @h

      lote = [
        %{"t" => medianoche - 30 * 60_000, "hr" => 60},
        %{"t" => medianoche + 30 * 60_000, "hr" => 80}
      ]

      {:ok, _} = Pulso.guardar_lote(lote, ahora)
      hoy = ~D[1970-01-01] |> Date.add(div(medianoche, 86_400_000)) |> Date.to_iso8601()
      ayer = ~D[1970-01-01] |> Date.add(div(medianoche, 86_400_000) - 1) |> Date.to_iso8601()

      assert [
               %{dia: ^ayer, minutos: 1, media: 60, min: 60, max: 60, reposo: nil, vfc: nil},
               %{dia: ^hoy, minutos: 1, media: 80}
             ] = Pulso.dias(14, 0, ahora)

      # Una hora al este de UTC, las 23:30 de ayer ya son las 00:30 de hoy.
      assert [%{dia: ^hoy, minutos: 2, media: 70, min: 60, max: 80}] = Pulso.dias(14, 60, ahora)
      # Solo el día de hoy.
      assert [%{dia: ^hoy, minutos: 1}] = Pulso.dias(1, 0, ahora)
    end

    test "el pulso en reposo es el de los minutos más tranquilos, y hace falta media hora" do
      medianoche = div(@ahora, 86_400_000) * 86_400_000
      ahora = medianoche + 5 * @h

      lote = for i <- 0..39, do: %{"t" => medianoche + i * 60_000, "hr" => 50 + i}
      {:ok, _} = Pulso.guardar_lote(lote, ahora)
      assert [%{minutos: 40, min: 50, max: 89, media: 70, reposo: 51}] = Pulso.dias(1, 0, ahora)

      Repo.delete_all(from m in Minuto, where: m.minuto >= ^(medianoche + 25 * 60_000))
      assert [%{minutos: 25, reposo: nil}] = Pulso.dias(1, 0, ahora)
    end
  end
end
