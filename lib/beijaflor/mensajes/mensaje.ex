defmodule Beijaflor.Mensajes.Mensaje do
  @moduledoc "Un mensaje dejado en la página (escrito, de voz o los dos) o un idioma que alguien echa en falta."
  use Ecto.Schema

  schema "mensajes" do
    field :tipo, :string
    field :texto, :string
    field :contacto, :string
    field :lang, :string
    field :audio, :binary
    field :audio_tipo, :string
    # Lo dicho en la grabación, pasado a texto en el navegador de quien la dejó (puede fallar).
    field :transcripcion, :string
    field :visto, :boolean, default: false
    field :creado, :integer
  end
end
