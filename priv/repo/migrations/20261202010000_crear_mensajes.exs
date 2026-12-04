defmodule Beijaflor.Repo.Migrations.CrearMensajes do
  use Ecto.Migration

  def change do
    # Lo que la gente deja en la página: un mensaje escrito o de voz, o el idioma que le falta.
    # El audio va dentro de la propia base de datos (son clips cortos): un solo fichero que guardar.
    create table(:mensajes) do
      # "mensaje" o "idioma"
      add :tipo, :string, null: false
      add :texto, :text
      add :contacto, :string
      # En qué idioma estaba la página.
      add :lang, :string
      add :audio, :binary
      add :audio_tipo, :string
      add :visto, :boolean, null: false, default: false
      # Milisegundos desde 1970.
      add :creado, :bigint, null: false
    end

    create index(:mensajes, [:tipo, :creado])
  end
end
