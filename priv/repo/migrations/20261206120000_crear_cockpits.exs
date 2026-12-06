defmodule Beijaflor.Repo.Migrations.CrearCockpits do
  use Ecto.Migration

  # Quién entra (personas), los cockpits de Adrián, quién es copiloto de cuál y quién ha pedido
  # serlo. De cada persona se guarda lo mínimo para reconocerla y poder contestarle.
  def change do
    create table(:personas) do
      add :correo, :string, null: false
      add :nombre, :string
      add :google, :string
      add :creado, :bigint, null: false
    end

    create unique_index(:personas, [:correo])

    create table(:cockpits) do
      add :nombre, :string, null: false
      add :creado, :bigint, null: false
    end

    create table(:copilotos) do
      add :cockpit_id, references(:cockpits, on_delete: :delete_all), null: false
      add :persona_id, references(:personas, on_delete: :delete_all), null: false
      add :desde, :bigint, null: false
    end

    create unique_index(:copilotos, [:cockpit_id, :persona_id])

    create table(:solicitudes) do
      add :persona_id, references(:personas, on_delete: :delete_all), null: false
      add :tema, :string, null: false
      add :texto, :text
      add :estado, :string, null: false, default: "pendiente"
      add :cockpit_id, references(:cockpits, on_delete: :nilify_all)
      add :creado, :bigint, null: false
    end

    create index(:solicitudes, [:estado, :creado])
  end
end
