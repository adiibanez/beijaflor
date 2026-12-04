defmodule Beijaflor.Repo.Migrations.CrearPulsoMinutos do
  use Ecto.Migration

  def up do
    # Un resumen por minuto de lo que hay en `pulso`. Se rehace cada vez que llegan medidas
    # de ese minuto, así que siempre se puede reconstruir entero a partir de `pulso`.
    create table(:pulso_minutos, primary_key: false) do
      # Inicio del minuto: milisegundos desde 1970.
      add :minuto, :bigint, primary_key: true
      add :n, :integer, null: false
      add :hr_suma, :integer, null: false
      add :hr_min, :integer, null: false
      add :hr_max, :integer, null: false
      # Variabilidad: pares de intervalos RR seguidos que cuentan, y la suma de los
      # cuadrados de sus diferencias (ms²). RMSSD = raíz(rr_cuadrados / rr_pares).
      add :rr_pares, :integer, null: false, default: 0
      add :rr_cuadrados, :float, null: false, default: 0.0
    end

    flush()

    # Lo que ya hubiera guardado en `pulso` se resume ahora.
    Beijaflor.Pulso.rehacer_todo()
  end

  def down do
    drop table(:pulso_minutos)
  end
end
