defmodule Beijaflor.Repo.Migrations.CrearPulso do
  use Ecto.Migration

  def change do
    create table(:pulso, primary_key: false) do
      # Momento de la medida: milisegundos desde 1970, reloj del dispositivo.
      add :t, :bigint, primary_key: true
      add :hr, :integer, null: false
      # Intervalos RR en ms, como JSON, si el sensor los da.
      add :rr, :text
      add :recibido, :bigint, null: false
    end

    create table(:estado, primary_key: false) do
      add :k, :string, primary_key: true
      add :v, :string, null: false
    end
  end
end
