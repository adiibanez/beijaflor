defmodule Beijaflor.Repo.Migrations.CrearConsumos do
  use Ecto.Migration

  def change do
    # Cada vez que se usa un modelo propio se apunta cuánto: sin el texto y sin quién.
    create table(:consumos) do
      add :modelo, :string, null: false
      add :tokens_entrada, :integer, null: false, default: 0
      add :tokens_salida, :integer, null: false, default: 0
      # Cuánto tiempo tuvo ocupado el servidor, en milisegundos.
      add :ms, :integer, null: false, default: 0
      # Milisegundos desde 1970.
      add :creado, :bigint, null: false
    end

    create index(:consumos, [:creado])
  end
end
