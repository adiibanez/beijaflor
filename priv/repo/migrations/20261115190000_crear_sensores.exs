defmodule Beijaflor.Repo.Migrations.CrearSensores do
  use Ecto.Migration

  def change do
    # Lo que llega en directo además del pulso: movimiento (`imu`) y lugar (`lugar`).
    # Una fila por medida guardada; `datos` es JSON.
    create table(:sensores, primary_key: false) do
      # Milisegundos desde 1970.
      add :t, :bigint, primary_key: true
      add :tipo, :string, primary_key: true
      add :datos, :text, null: false
    end

    create index(:sensores, [:tipo, :t])
  end
end
