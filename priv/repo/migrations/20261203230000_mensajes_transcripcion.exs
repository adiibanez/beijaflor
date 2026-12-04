defmodule Beijaflor.Repo.Migrations.MensajesTranscripcion do
  use Ecto.Migration

  # Lo que se dijo en la grabación, pasado a texto en el navegador de quien la dejó.
  def change do
    alter table(:mensajes) do
      add :transcripcion, :text
    end
  end
end
